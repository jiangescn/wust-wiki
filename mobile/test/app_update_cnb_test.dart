import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/app_update.dart';
import 'package:wust_wiki/update_transport.dart';

const _package = 'com.wustacm.wiki';
const _abi = 'arm64-v8a';
const _version = '0.6.35';
const _cert =
    '1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a';
const _asset = 'https://asset.cnb.cool/assets/t/example_123?temporary=1';
final _apk = utf8.encode('wiki-release-file-bytes');
final _original = officialUpdateManifest.resolve(
  '$_version/WUST-Wiki-$_version-$_abi.apk',
);
final _mirror = Uri.parse(
  'https://cnb.cool/wust-wiki/android/-/releases/download/android-v$_version/WUST-Wiki-$_version-$_abi.apk',
);
final _manifest = {
  'schemaVersion': 1,
  'packageName': _package,
  'versionName': _version,
  'notes': '发行说明',
  'signerSha256': _cert,
  'artifacts': {
    _abi: {
      'versionCode': 2063,
      'minSdk': 24,
      'size': _apk.length,
      'url': _original.toString(),
      'sha256': sha256.convert(_apk).toString(),
    },
  },
};

class _HttpFixture extends HttpOverrides {}

// Leave policy, downloader, Range headers and response parsing intact.
// Only substitute the connection destination with the loopback fixture.
class _LocalClient implements HttpClient {
  _LocalClient(this.port, this.urls);
  final int port;
  final List<Uri> urls;
  final _client = _HttpFixture().createHttpClient(null);
  @override
  set connectionTimeout(Duration? value) => _client.connectionTimeout = value;
  @override
  Future<HttpClientRequest> getUrl(Uri url) {
    urls.add(url);
    final path = url == officialUpdateManifest
        ? 'manifest'
        : url == _mirror
        ? 'cnb'
        : url == _original
        ? 'r2'
        : url.toString() == _asset
        ? 'asset'
        : 'unexpected';
    return _client.getUrl(Uri.parse('http://127.0.0.1:$port/$path'));
  }

  @override
  void close({bool force = false}) => _client.close(force: force);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

enum _Mode {
  normal,
  unavailable,
  unsafe,
  repeated,
  cutoff,
  dirty,
  corrupt,
  bothCorrupt,
  pause,
  range416,
  manifestRedirect,
  originalRedirect,
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('仅为两种正式架构的同版同名 R2 安装包构造 CNB 地址', () {
    Uri? mirror({
      Uri? manifest,
      String package = _package,
      Uri? url,
      String version = _version,
      String abi = _abi,
    }) => cnbApkUri(
      manifest ?? officialUpdateManifest,
      package,
      url ?? _original,
      version,
      abi,
    );
    expect(mirror(), _mirror);
    expect(
      mirror(
        abi: 'x86_64',
        url: Uri.parse(_original.toString().replaceAll(_abi, 'x86_64')),
      )?.path,
      _mirror.path.replaceAll(_abi, 'x86_64'),
    );
    expect(mirror(abi: 'x86_64'), isNull);
    expect(mirror(package: '$_package.preview'), isNull);
    expect(
      mirror(manifest: officialUpdateManifest.replace(host: 'other.invalid')),
      isNull,
    );
    expect(
      mirror(manifest: officialUpdateManifest.replace(scheme: 'http')),
      isNull,
    );
    expect(mirror(version: '1.2.3'), isNull);
    expect(mirror(version: '1.2.3/../'), isNull);
    expect(mirror(url: _original.replace(query: 'cache=invalid')), isNull);
    expect(mirror(url: _mirror), isNull);
    expect(mirror(abi: 'other'), isNull);
  });

  for (final (mode, location) in [
    for (final mode in _Mode.values.where((m) => m != _Mode.unsafe))
      (mode, _asset),
    for (final unsafe in [
      'https://asset.cnb.cool.invalid/assets/t/demo',
      'https://user@asset.cnb.cool/assets/t/demo',
      'https://asset.cnb.cool:9000/assets/t/demo',
      'https://asset.cnb.cool/not-an-asset',
      'http://asset.cnb.cool/assets/t/demo',
      '//asset.cnb.cool/assets/t/demo',
      'https://asset.cnb.cool/assets/t/demo#fragment',
    ])
      (_Mode.unsafe, unsafe),
  ]) {
    test('CNB ${mode.name} ${mode == _Mode.unsafe ? location : ''}', () async {
      final dir = await Directory.systemTemp.createTemp('wiki-cnb-test-');
      addTearDown(() => dir.delete(recursive: true));
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final urls = <Uri>[];
      final requests = <(String, String?)>[];
      final waiting = Completer<void>(), resume = Completer<void>();
      final legacy = mode == _Mode.originalRedirect;
      server.listen((request) async {
        final path = request.uri.path;
        final response = request.response;
        final range = request.headers.value('range');
        requests.add((path, range));
        expect(request.headers.value('accept-encoding'), 'identity');
        expect(request.headers.value('authorization'), isNull);
        expect(request.headers.value('cookie'), isNull);
        expect(request.headers.value('referer'), isNull);
        void redirect(String uri) {
          response.statusCode = HttpStatus.found;
          response.headers.set(HttpHeaders.locationHeader, uri);
        }

        if (path == '/manifest') {
          if (mode == _Mode.manifestRedirect) {
            redirect(_asset);
          } else {
            response.write(jsonEncode(_manifest));
          }
        } else if (path == '/cnb') {
          if (mode == _Mode.unavailable || legacy) {
            response.statusCode = 404;
          } else {
            redirect(location);
          }
        } else if (path == '/r2' && legacy) {
          redirect(_asset);
        } else if (path == '/asset' && mode == _Mode.repeated) {
          redirect(_asset);
        } else if (path == '/asset' &&
            (mode == _Mode.cutoff || mode == _Mode.dirty)) {
          final socket = await response.detachSocket(writeHeaders: false);
          socket.write(
            'HTTP/1.1 200 OK\r\nContent-Length: ${_apk.length}\r\nConnection: close\r\n\r\n',
          );
          socket.add(
            mode == _Mode.dirty ? [1, 2, 3, 4, 5] : _apk.sublist(0, 5),
          );
          await socket.flush();
          await socket.close();
          return;
        } else if (path == '/asset' && mode == _Mode.pause) {
          waiting.complete();
          await resume.future;
          response.statusCode = 503;
        } else if (path == '/asset' &&
            mode == _Mode.range416 &&
            range != null) {
          response.statusCode = 416;
        } else {
          final payload = [..._apk];
          if ((mode == _Mode.corrupt && path == '/asset') ||
              mode == _Mode.bothCorrupt) {
            payload[0] ^= 1;
          }
          if (range != null) {
            expect(range, 'bytes=5-');
            response.statusCode = 206;
            response.headers.set(
              'content-range',
              'bytes 5-${_apk.length - 1}/${_apk.length}',
            );
          }
          final bytes = range == null ? payload : payload.sublist(5);
          response.contentLength = bytes.length;
          response.add(bytes);
        }
        await response.close();
      });

      const channel = MethodChannel('wiki/native');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'recordWikiUpdateCheck') return null;
        expect(call.method, 'wikiUpdateInfo');
        return {
          'versionName': '0.6.34',
          'versionCode': 2062,
          'sdk': 36,
          'packageName': _package,
          'signerSha256': _cert,
          'abis': [_abi],
          'cacheDirectory': dir.path,
        };
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final updater = WikiUpdater(
        client: () => _LocalClient(server.port, urls),
      );
      addTearDown(updater.dispose);
      final part = File('${dir.path}/wiki-update-${sha256.convert(_apk)}.part');
      final target = File('${dir.path}/wiki-update.apk');
      final resumeAtFive =
          mode == _Mode.normal ||
          mode == _Mode.range416 ||
          mode == _Mode.unavailable;
      if (resumeAtFive) await part.writeAsBytes(_apk.sublist(0, 5));

      final available = await updater.check();
      if (mode == _Mode.manifestRedirect) {
        expect(available, isFalse);
        expect(updater.phase, UpdatePhase.checkFailed);
        expect(urls, [officialUpdateManifest]);
        return;
      }
      expect(available, isTrue, reason: updater.phase.name);
      expect(updater.release!.uri, _original);
      expect(updater.release!.cnbUri, _mirror);
      final download = updater.download();
      if (mode == _Mode.pause) {
        await waiting.future.timeout(const Duration(seconds: 4));
        updater.cancel();
        resume.complete();
      }
      await download;
      final cnb = ('/cnb', resumeAtFive ? 'bytes=5-' : null);
      final asset = ('/asset', cnb.$2);
      expect(
        urls.every(
          (u) => [
            officialUpdateManifest,
            _mirror,
            Uri.parse(_asset),
            _original,
          ].contains(u),
        ),
        isTrue,
      );
      expect(requests, [
        ('/manifest', null),
        cnb,
        if (!legacy && mode != _Mode.unsafe && mode != _Mode.unavailable) asset,
        if (mode == _Mode.range416) ...[('/cnb', null), ('/asset', null)],
        if (mode == _Mode.cutoff ||
            mode == _Mode.dirty ||
            mode == _Mode.unavailable)
          ('/r2', 'bytes=5-'),
        if ([
          _Mode.repeated,
          _Mode.unsafe,
          _Mode.corrupt,
          _Mode.bothCorrupt,
          _Mode.dirty,
          _Mode.originalRedirect,
        ].contains(mode))
          ('/r2', null),
      ]);
      final expected = switch (mode) {
        _Mode.pause => UpdatePhase.available,
        _Mode.bothCorrupt => UpdatePhase.invalidPackage,
        _Mode.originalRedirect => UpdatePhase.downloadFailed,
        _ => UpdatePhase.ready,
      };
      expect(updater.phase, expected);
      expect(await target.exists(), expected == UpdatePhase.ready);
      if (expected == UpdatePhase.ready) {
        expect(await target.readAsBytes(), _apk);
        expect(
          updater.usingCnb,
          mode == _Mode.normal || mode == _Mode.range416,
        );
      }
      expect(await part.exists(), isFalse);
    });
  }
}
