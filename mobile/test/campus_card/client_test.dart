import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/campus_card/client.dart';
import 'package:wust_wiki/campus_card/models.dart';

class MemoryPlatform implements CardPlatform {
  final saved = <String, String>{};
  final reads = <String>[];
  final forms = <CardJson>[];
  Future<String> Function()? recognizing;
  @override
  Future<String> recognize(Uint8List image) async =>
      recognizing == null ? 'ab23' : await recognizing!();
  @override
  Future<String> seal(String json, String publicKey) async {
    forms.add(jsonDecode(json));
    return 'sealed-test-value';
  }

  @override
  Future<String> unwrap(String data) async => data;
  @override
  Future<String?> load(String key) async {
    reads.add(key);
    return saved[key];
  }

  @override
  Future<void> save(String key, String value) async {
    saved[key] = value;
  }

  @override
  Future<void> clear(String key) async {
    saved.remove(key);
  }
}

class FakeWire implements CardWire {
  FakeWire(this.handler);
  final Future<Object?> Function(String, CardJson?, String?) handler;
  final paths = <String>[];
  bool closed = false;
  @override
  Future<CardWireResponse> send(
    String path, {
    CardJson? body,
    String? token,
  }) async {
    paths.add(path);
    if (path.startsWith('home/imgCode?'))
      return (status: 200, bytes: Uint8List.fromList([1, 2, 3]));
    final raw = await handler(path, body, token);
    return (
      status: 200,
      bytes: Uint8List.fromList(utf8.encode(jsonEncode(raw))),
    );
  }

  @override
  void close() {
    closed = true;
  }
}

Object ok(Object? data) => {'success': true, 'resultData': data};
Object expired() => {'success': false, 'code': 401};
Object basic(String path) => path == 'auth/getEncrypt'
    ? ok({'id': 'context', 'publicKey': 'public-test-key'})
    : ok({'accessToken': 'access', 'refreshToken': 'refresh'});
Matcher failure(String code) =>
    isA<CardFailure>().having((e) => e.code, 'code', code);

void main() {
  test(
    'a renewed token rejected again clears session without a refresh loop',
    () async {
      final platform = MemoryPlatform()
        ..saved['campus-card:session:test-student'] = jsonEncode({
          'accessToken': 'old',
          'refreshToken': 'old-refresh',
        });
      final wire = FakeWire(
        (path, _, _) async => path == 'auth/updateToken'
            ? ok({'accessToken': 'new', 'refreshToken': 'new-refresh'})
            : expired(),
      );
      final client = CampusCardClient(
        account: 'test-student',
        platform: platform,
        wire: wire,
      );
      await client.restore();
      await expectLater(client.balance(), throwsA(failure('login_required')));
      expect(client.authenticated, isFalse);
      expect(
        platform.saved.containsKey('campus-card:session:test-student'),
        isFalse,
      );
      expect(wire.paths, ['user/info', 'auth/updateToken', 'user/info']);
      await expectLater(client.balance(), throwsA(failure('login_required')));
      expect(wire.paths.length, 3);
    },
  );
  test('automatic identity and challenge are sealed and direct calls without a remember flag do not persist PINs', () async {
    final platform = MemoryPlatform();
    final wire = FakeWire((path, body, token) async {
      if (path == 'auth/host/pcauth') {
        expect(body, {'id': 'context', 'params': 'sealed-test-value'});
        expect(token, isNull);
      }
      return basic(path);
    });
    final client = CampusCardClient(
      account: 'test-student',
      platform: platform,
      wire: wire,
    );
    await client.login('01924x');
    final form = platform.forms.single;
    expect(form['userCode'], 'test-student');
    expect(form['password'], '019240');
    expect(form['code'], 'ab23');
    expect(form['codeId'], Uri.parse(wire.paths.first).queryParameters['id']);
    expect(platform.saved.keys, ['campus-card:session:test-student']);
    expect(client.authenticated, isTrue);
  });
  test(
    'explicit rejection blocks same password across restart until changed',
    () async {
      final platform = MemoryPlatform();
      platform.saved['campus-card:password:test-student'] = 'old';
      final wire = FakeWire(
        (path, _, _) async => path == 'auth/host/pcauth'
            ? {'success': false, 'message': '密码错误'}
            : basic(path),
      );
      final client = CampusCardClient(
        account: 'test-student',
        platform: platform,
        wire: wire,
      );
      await expectLater(
        client.login('872150'),
        throwsA(failure('credentials_rejected')),
      );
      expect(
        platform.saved.containsKey('campus-card:password:test-student'),
        isFalse,
      );
      final before = wire.paths.length;
      await expectLater(
        client.login('872150'),
        throwsA(failure('retry_stopped')),
      );
      expect(wire.paths.length, before);
      await client.logout();
      final nextWire = FakeWire((path, _, _) async => basic(path));
      final next = CampusCardClient(
        account: 'test-student',
        platform: platform,
        wire: nextWire,
      );
      await next.restore();
      await expectLater(
        next.login('872150'),
        throwsA(failure('retry_stopped')),
      );
      expect(nextWire.paths, isEmpty);
      await next.login('874011');
      expect(next.authenticated, isTrue);
    },
  );
  test('unknown login rejection is never automatically retried', () async {
    final wire = FakeWire(
      (path, _, _) async => path == 'auth/host/pcauth'
          ? {'success': false, 'message': '登录失败'}
          : basic(path),
    );
    final client = CampusCardClient(
      account: 'test-student',
      platform: MemoryPlatform(),
      wire: wire,
    );
    await expectLater(client.login('035741'), throwsA(failure('rejected')));
    expect(wire.paths.where((p) => p == 'auth/host/pcauth').length, 1);
  });
  test('cumulative failure budget survives clicks and restart', () async {
    final platform = MemoryPlatform();
    final wire = FakeWire(
      (path, _, _) async => path == 'auth/host/pcauth'
          ? {'success': false, 'message': '请求未完成'}
          : basic(path),
    );
    final client = CampusCardClient(
      account: 'test-student',
      platform: platform,
      wire: wire,
    );
    for (var i = 0; i < 5; i++) {
      await expectLater(client.login('035741'), throwsA(failure('rejected')));
    }
    await expectLater(
      client.login('035741'),
      throwsA(failure('retry_stopped')),
    );
    expect(wire.paths.where((p) => p == 'auth/host/pcauth').length, 5);
    final next = CampusCardClient(
      account: 'test-student',
      platform: platform,
      wire: wire,
    );
    await expectLater(next.login('035741'), throwsA(failure('retry_stopped')));
  });
  test('concurrent expiration exchanges a refresh token once', () async {
    final platform = MemoryPlatform()
      ..saved['campus-card:session:test-student'] = jsonEncode({
        'accessToken': 'old',
        'refreshToken': 'old-refresh',
      });
    final refresh = Completer<Object?>();
    var renewals = 0;
    final wire = FakeWire((path, body, token) async {
      if (path == 'auth/updateToken') {
        renewals++;
        return refresh.future;
      }
      expect(path, 'user/info');
      return token == 'old'
          ? expired()
          : ok({
              'user': {'balance': '0.00'},
            });
    });
    final client = CampusCardClient(
      account: 'test-student',
      platform: platform,
      wire: wire,
    );
    await client.restore();
    final first = client.balance(), second = client.balance();
    await Future<void>.delayed(Duration.zero);
    expect(renewals, 1);
    refresh.complete(ok({'accessToken': 'new', 'refreshToken': 'new-refresh'}));
    expect(await Future.wait([first, second]), ['0.00', '0.00']);
    expect(
      jsonDecode(
        platform.saved['campus-card:session:test-student']!,
      )['refreshToken'],
      'new-refresh',
    );
  });
  test('invalid refresh stops without tokenless replay', () async {
    final platform = MemoryPlatform()
      ..saved['campus-card:session:test-student'] = jsonEncode({
        'accessToken': 'old',
        'refreshToken': 'refresh',
      });
    final wire = FakeWire((path, _, token) async {
      if (path == 'user/info') expect(token, 'old');
      return expired();
    });
    final client = CampusCardClient(
      account: 'test-student',
      platform: platform,
      wire: wire,
    );
    await client.restore();
    await expectLater(client.balance(), throwsA(failure('login_required')));
    expect(wire.paths, ['user/info', 'auth/updateToken']);
    expect(client.authenticated, isFalse);
  });
  test(
    'logout cancels OCR completion and prevents credential resurrection',
    () async {
      final recognized = Completer<String>();
      final platform = MemoryPlatform()
        ..recognizing = (() => recognized.future);
      final wire = FakeWire((path, _, _) async => basic(path));
      final client = CampusCardClient(
        account: 'test-student',
        platform: platform,
        wire: wire,
      );
      final login = expectLater(
        client.login('035741', remember: true),
        throwsA(failure('cancelled')),
      );
      await Future<void>.delayed(Duration.zero);
      final logout = client.logout();
      recognized.complete('ab23');
      await Future.wait([login, logout]);
      expect(platform.saved, isEmpty);
      expect(wire.paths.where((p) => p == 'auth/host/pcauth'), isEmpty);
      expect(wire.closed, isTrue);
    },
  );
  test(
    'balances stay independent of dormitory binding and preserve null',
    () async {
      final platform = MemoryPlatform()
        ..saved['campus-card:session:test-student'] = jsonEncode({
          'accessToken': 'access',
          'refreshToken': 'refresh',
        });
      final wire = FakeWire(
        (path, _, _) async => path == 'user/info'
            ? ok({
                'user': {'balance': null},
              })
            : ok({'location': null}),
      );
      final client = CampusCardClient(
        account: 'test-student',
        platform: platform,
        wire: wire,
      );
      await client.restore();
      expect(await client.balance(), isNull);
      expect(await client.defaultLocation(), isNull);
      expect(wire.paths, ['user/info', 'utilities/config']);
    },
  );
  test('location identifiers preserve leading zeros and skip empty levels', () {
    final root = CardLocation({}, '');
    final area = CardLocation.choices(root, {
      'locationType': 'area',
      'nextLocationType': 'building',
      'end': false,
      'locationList': [
        {'id': '0001', 'name': '校区'},
      ],
    }).single;
    expect(area.fields['area'], '0001');
    expect(area.body['bigArea'], '');
    expect(area.next, 'building');
    expect(
      () => CardLocation.choices(area, {
        'locationType': 'area',
        'end': true,
        'locationList': [],
      }),
      throwsA(failure('invalid_response')),
    );
  });
  test('electricity ignores card wallet and calculates decimal estimate', () {
    final room = CardLocation({'room': '0003'}, '测试表', end: true, next: null);
    final reading = CardReading.parse(room, {
      'balance': '999.99',
      'templateList': [
        {'code': 'quantity', 'value': '62.07', 'unit': '度'},
        {'code': 'price', 'value': '0.57', 'unit': '元/度'},
        {'code': 'balance', 'value': null, 'unit': '元'},
        {'code': 'ykt_balance', 'value': '999.99', 'unit': '元'},
      ],
    });
    expect(reading.balance, isNull);
    expect(reading.estimate, '35.38');
    expect(estimateFee('-0.01', '0.50'), '-0.01');
    expect(
      () => CardReading.parse(room, {'room': '3', 'templateList': []}),
      throwsA(failure('room_mismatch')),
    );
  });
}
