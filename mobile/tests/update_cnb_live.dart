// Explicit opt-in network check. Uses the production downloader, never installs.
// flutter test --no-pub tests/update_cnb_live.dart
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/app_update.dart';

class _LiveNetwork extends HttpOverrides {}

class _Trace implements HttpClient {
  _Trace(this.hosts, this.offlineMirror);
  final bool offlineMirror;
  final List<String> hosts;
  final _http = _LiveNetwork().createHttpClient(null);
  @override
  set connectionTimeout(Duration? value) => _http.connectionTimeout = value;
  @override
  Future<HttpClientRequest> getUrl(Uri url) {
    // Asset query strings are ephemeral and must stay out of logs.
    hosts.add(url.host);
    if (offlineMirror && url.host == 'cnb.cool') {
      throw const HttpException('Test mirror offline');
    }
    return _http.getUrl(url);
  }

  @override
  void close({bool force = false}) => _http.close(force: force);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('wiki/native');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const signer =
      '48ce6ec693dd0e9a6911b4041724bc273bb6cc65908a5633931f7fe5cd2cdbfa';
  for (final abi in ['arm64-v8a', 'x86_64']) {
    test('公开更新清单经 CNB 下载并校验 $abi', () async {
      final dir = await Directory.systemTemp.createTemp('wiki-cnb-check-');
      addTearDown(() => dir.delete(recursive: true));
      var installed = 1;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'recordWikiUpdateCheck') return null;
        expect(call.method, 'wikiUpdateInfo');
        return {
          'packageName': 'com.wustacm.wiki',
          'versionName': '0.0.0',
          'versionCode': installed,
          'signerSha256': signer,
          'autoCheckDue': true,
          'sdk': 36,
          'abis': [abi],
          'cacheDirectory': dir.path,
        };
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final hosts = <String>[];
      WikiUpdater open({bool offlineMirror = false}) {
        final updater = WikiUpdater(client: () => _Trace(hosts, offlineMirror));
        addTearDown(updater.dispose);
        return updater;
      }

      var updater = open();
      expect(
        await updater.checkAutomatically(),
        isTrue,
        reason: updater.phase.name,
      );
      final release = updater.release!;
      expect(release.cnbUri?.host, 'cnb.cool');
      var saved = 0;
      if (abi == 'x86_64') {
        void pause() {
          if (updater.received >= 512 * 1024 &&
              updater.phase == UpdatePhase.downloading) {
            updater.cancel();
          }
        }

        updater.addListener(pause);
        await updater.download();
        updater.removeListener(pause);
        expect(updater.phase, UpdatePhase.available);
        saved = updater.received;
        expect(saved, inInclusiveRange(512 * 1024, release.size - 1));
        expect(hosts, [
          'download.wust.club',
          'cnb.cool',
          ...List.filled(4, 'asset.cnb.cool'),
        ]);
        hosts.clear();
        updater = open();
        expect(await updater.check(), isTrue);
        expect(updater.received, saved);
      }
      var minReceived = saved;
      updater.addListener(() {
        if (updater.received < minReceived) minReceived = updater.received;
      });
      final elapsed = Stopwatch()..start();
      await updater.download();
      elapsed.stop();
      expect(hosts, [
        'download.wust.club',
        'cnb.cool',
        ...List.filled(4, 'asset.cnb.cool'),
      ]);
      expect(updater.phase, UpdatePhase.ready);
      expect(minReceived, saved);
      final apk = File('${dir.path}/wiki-update.apk');
      expect(await apk.length(), release.size);
      expect(
        (await sha256.bind(apk.openRead()).first).toString(),
        release.sha256,
      );
      expect(await dir.list().where((f) => f.path.endsWith('.part')).length, 0);
      // Start with bytes fetched from CNB. Simulate an unavailable release
      // endpoint, then obtain the final 256 KiB from the public R2 URL.
      final keep = release.size - 256 * 1024;
      final partial = await apk.rename(
        '${dir.path}/wiki-update-${release.sha256}.part',
      );
      final writer = await partial.open(mode: FileMode.append);
      try {
        await writer.truncate(keep);
      } finally {
        await writer.close();
      }
      hosts.clear();
      final fallback = open(offlineMirror: true);
      expect(await fallback.check(), isTrue);
      expect(fallback.received, keep);
      var minimum = keep;
      fallback.addListener(() {
        if (fallback.received < minimum) minimum = fallback.received;
      });
      await fallback.download();
      expect(hosts, [
        'download.wust.club',
        ...List.filled(3, 'cnb.cool'),
        'download.wust.club',
      ]);
      expect(fallback.phase, UpdatePhase.ready);
      expect(minimum, keep);
      expect(
        (await sha256.bind(apk.openRead()).first).toString(),
        release.sha256,
      );
      print('$abi fallback R2 verified from $keep bytes');

      installed = release.versionCode;
      final current = open();
      expect(await current.check(), isFalse);
      expect(current.phase, UpdatePhase.current);
      print(
        '$abi ${release.name} ($installed), resumed=$saved, verified=${release.size} via CNB, elapsed=${elapsed.elapsedMilliseconds}ms',
      );
    }, timeout: const Timeout(Duration(minutes: 6)));
  }
}
