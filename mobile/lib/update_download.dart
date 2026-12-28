import 'dart:io';

import 'update_transport.dart';

/// Main file is also the legacy sequential prefix. Extra pieces always start
/// at fixed offsets, so resuming only needs the file lengths, not a bitmap.
class ApkDownload {
  ApkDownload(Directory directory, String hash, this.size)
    : files = [
        for (var i = 0; i < _count; i++)
          File.fromUri(
            directory.uri.resolve(
              'wiki-update-$hash${i == 0 ? "" : ".$i"}.part',
            ),
          ),
      ];

  static const _count = 4;
  static const _minParallelSize = 4 * 1024 * 1024;
  static final _partialName = RegExp(
    r'[/\\]wiki-update(?:-[a-f0-9]{64}(?:\.[1-3])?)?\.part$',
  );
  final List<File> files;
  final int size;
  File get partial => files.first;
  int _start(int i) => size * i ~/ _count;

  Future<void> prepare({required bool restart}) async {
    final keep = restart ? <String>{} : files.map((f) => f.path).toSet();
    final directory = partial.parent;
    await directory.create(recursive: true);
    await for (final entry in directory.list(followLinks: false)) {
      if (entry is File &&
          _partialName.hasMatch(entry.path) &&
          !keep.contains(entry.path)) {
        await entry.delete();
      }
    }
  }

  Future<void> discard() async {
    for (final file in files) {
      if (await file.exists()) await file.delete();
    }
  }

  Future<List<int>> _lengths() async {
    final lengths = <int>[];
    for (var i = 0; i < _count; i++) {
      final stat = await files[i].stat();
      final max = i == 0 ? size : _start(i + 1) - _start(i);
      lengths.add(
        stat.type == FileSystemEntityType.file && stat.size <= max
            ? stat.size
            : 0,
      );
    }
    return lengths;
  }

  static int _sum(List<int> lengths) => lengths.fold(0, (a, b) => a + b);

  Future<int> savedLength() async {
    final lengths = await _lengths();
    // A long prefix is an old sequential download or an interrupted join.
    return lengths.first > _start(1) ? lengths.first : _sum(lengths);
  }

  Future<void> transfer(
    HttpClient client,
    Uri uri, {
    required bool parallel,
    required bool Function() stopped,
    required void Function(int) progress,
  }) async {
    final lengths = await _lengths();
    if (stopped()) return;
    final hasExtra = lengths.skip(1).any((n) => n > 0);
    final segmented =
        size >= _minParallelSize &&
        lengths.first <= _start(1) &&
        (parallel || hasExtra);
    if (!segmented) {
      await _single(client, uri, lengths.first, stopped, progress);
      return;
    }
    final pending = [
      for (var i = 0; i < _count; i++)
        if (lengths[i] < _start(i + 1) - _start(i)) i,
    ];
    if (pending.isNotEmpty) {
      final source = await resolveApkBatch(client, uri);
      if (stopped()) return;
      Future<void> fetch(int i) async {
        final start = _start(i) + lengths[i];
        final end = _start(i + 1) - 1;
        final response = await openApkRange(
          client,
          source,
          start: start,
          end: end,
          size: size,
        );
        void record(int length) {
          lengths[i] = length;
          progress(_sum(lengths));
        }

        await _write(
          files[i],
          response,
          lengths[i],
          end - start + 1,
          stopped,
          record,
        );
      }

      if (parallel) {
        // Abort siblings promptly, but await their file closes before retrying.
        var aborted = false;
        await Future.wait(
          pending.map((i) async {
            try {
              await fetch(i);
            } catch (_) {
              if (aborted) return;
              aborted = true;
              client.close(force: true);
              rethrow;
            }
          }),
        );
      } else {
        for (final i in pending) {
          if (stopped()) return;
          try {
            await fetch(i);
          } on RangeNotSupported {
            if (!stopped()) {
              await _single(client, source, lengths.first, stopped, progress);
            }
            return;
          }
        }
      }
    }
    if (stopped()) return;
    final output = await partial.open(mode: FileMode.append);
    try {
      for (final piece in files.skip(1)) {
        await for (final data in piece.openRead()) {
          await output.writeFrom(data);
        }
        await piece.delete();
      }
    } finally {
      await output.close();
    }
  }

  Future<void> _removePieces() async {
    for (final extra in files.skip(1)) {
      if (await extra.exists()) await extra.delete();
    }
  }

  Future<void> _single(
    HttpClient client,
    Uri uri,
    int offset,
    bool Function() stopped,
    void Function(int) progress,
  ) async {
    if (offset == size) {
      await _removePieces();
      progress(size);
      return;
    }
    final (:response, :start) = await openApkResponse(
      client,
      uri,
      offset: offset,
      size: size,
    );
    if (stopped()) return;
    await _removePieces();
    progress(start);
    await _write(partial, response, start, size - start, stopped, progress);
  }

  Future<void> _write(
    File file,
    HttpClientResponse response,
    int offset,
    int expected,
    bool Function() stopped,
    void Function(int) progress,
  ) async {
    if (stopped()) return;
    final output = await file.open(
      mode: offset == 0 ? FileMode.write : FileMode.append,
    );
    var written = 0;
    try {
      await for (final chunk in response.timeout(updateNetworkTimeout)) {
        if (stopped()) return;
        if (written + chunk.length > expected) {
          throw const FormatException('APK response exceeds requested range');
        }
        await output.writeFrom(chunk);
        written += chunk.length;
        progress(offset + written);
      }
      if (written != expected && !stopped()) {
        throw const HttpException('APK download interrupted');
      }
    } finally {
      await output.close();
    }
  }
}
