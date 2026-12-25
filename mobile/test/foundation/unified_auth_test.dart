import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/foundation/auth.dart';
import 'package:wust_wiki/foundation/client.dart';
import 'package:wust_wiki/foundation/auth_response.dart';
import 'package:wust_wiki/foundation/transport.dart';

import 'auth_test.dart' show MemoryPlatform;
import 'academic_fixtures.dart';

final _big = base64Encode(List.filled(20, 7));
final _small = base64Encode([
  ...List.filled(20, 9),
  ...ascii.encode('1234567890ABCDEF'),
]);

class _Store extends MemoryPlatform {
  _Store() {
    final random = Random(91);
    background = Uint8List(280 * 160 * 4);
    piece = Uint8List(56 * 160 * 4);
    for (var i = 0; i < 280 * 160; i++) {
      final value = 30 + random.nextInt(200);
      for (var c = 0; c < 3; c++) {
        background[i * 4 + c] = value;
      }
      background[i * 4 + 3] = 255;
    }
    for (var y = 48; y < 104; y++) {
      for (var x = 4; x < 52; x++) {
        final src = (y * 280 + 110 + x) * 4, dst = (y * 56 + x) * 4;
        for (var c = 0; c < 3; c++) {
          piece[dst + c] = background[src + c];
          background[src + c] = (background[src + c] * .55).round();
        }
        piece[dst + 3] = 255;
      }
    }
  }
  late Uint8List background, piece;
  int signatures = 0;
  String? rejectSave;

  @override
  Future<void> save(String key, String value) async {
    if (rejectSave != null && key.startsWith(rejectSave!)) {
      throw const FoundationException(
        'platform_failed',
        'synthetic write failure',
      );
    }
    await super.save(key, value);
  }

  void enableKey() {
    values['school-key:synthetic-account'] = jsonEncode({
      'userId': 'synthetic-user',
      'deviceId': 'synthetic-device',
      'credentialId': 'synthetic-credential',
      'label': 'Synthetic key',
      'enabled': true,
    });
  }

  void identity() {
    values['active-account'] = 'synthetic-account';
    values['password:synthetic-account'] = 'synthetic-password';
    values['union-session:synthetic-account'] = base64Encode(
      utf8.encode(
        jsonEncode({
          'version': 1,
          'cookies': [
            {
              'name': 'CASTGC',
              'value': 'synthetic-sso',
              'domain': 'auth.wust.edu.cn',
              'path': '/authserver',
              'secure': true,
            },
          ],
        }),
      ),
    );
  }

  @override
  Future<Map<String, dynamic>> invoke(
    String operation, [
    Map<String, dynamic> args = const {},
  ]) async {
    if (operation == 'passkeySign') {
      signatures++;
      return {
        'credential': {
          'id': 'synthetic-credential',
          'type': 'public-key',
          'response': {'signature': 'synthetic-signature'},
        },
      };
    }
    if (operation == 'aes') return {'data': 'synthetic-encrypted-only'};
    if (operation == 'raster')
      return {
        'width': args['data'] == _big ? 280 : 56,
        'height': 160,
        'pixels': base64Encode(args['data'] == _big ? background : piece),
      };
    return super.invoke(operation, args);
  }
}

class _Server {
  bool mfa = false, otpComplete = false, rejectOtp = false;
  int otpSubmissions = 0;
  bool wrongPassword = false, identityExpired = false, offline = false;
  int posts = 0, identityGets = 0, businessGets = 0;
  int keyPosts = 0;
  int expiredGradeResponses = 0;
  bool keySupported = false, businessExpired = false;
  final services = <String>[];
  final calls = <String>[];
  Future<SchoolResponse> respond(
    _Http http,
    Uri uri,
    String method,
    Map<String, String>? form,
  ) async {
    calls.add('${uri.host}${uri.path}');
    if (offline)
      throw const FoundationException('network_error', 'synthetic offline');
    Object body = '';
    var status = 200;
    final headers = <String, String>{};
    if (uri.host == 'auth.wust.edu.cn') {
      expect(uri.path.startsWith('/authserver/'), true);
      if (uri.path.endsWith('startAssertion')) {
        body = {
          'result': {
            'request': {
              'requestId': 'synthetic-request',
              'publicKeyCredentialRequestOptions': {
                'challenge': 'c3ludGhldGlj',
                'rpId': 'auth.wust.edu.cn',
              },
            },
          },
        };
      } else if (uri.path.endsWith('openSliderCaptcha.htl')) {
        body = {
          'bigImage': _big,
          'smallImage': _small,
          'tagWidth': 56,
          'yHeight': 48,
        };
      } else if (uri.path.endsWith('verifySliderCaptcha.htl')) {
        body = {'errorCode': 1};
      } else if (uri.path.endsWith('reAuthLoginView.do')) {
        body = 'var reAuthParams = {"isMultifactor":"true", "service":null\n};';
      } else if (uri.path.endsWith('changeReAuthType.do')) {
        body = {
          'code': '1',
          'data': {'otpIsBind': true, 'systemTime': '2026-12-03 13:00:05'},
        };
      } else if (uri.path.endsWith('systemTime')) {
        body = {'systemTime': '2026-12-03 13:00:05'};
      } else if (uri.path.endsWith('reAuthSubmit.do')) {
        otpSubmissions++;
        otpComplete = !rejectOtp;
        body = {'code': rejectOtp ? 'reAuth_failed' : 'reAuth_success'};
      } else if (uri.path == '/authserver/login') {
        identityGets++;
        final signedIn =
            http.cookies.header(uri).contains('synthetic-sso') &&
            !identityExpired;
        if (method == 'POST' && form?['cllt'] == 'fidoLogin') {
          keyPosts++;
          expect(form?['username'], 'synthetic-user');
          expect(form?.containsKey('password'), false);
          identityExpired = false;
          http.cookies.remember(uri, [
            'CASTGC=synthetic-sso; Path=/authserver; Secure; HttpOnly',
          ]);
          status = 302;
          headers['location'] =
              '${uri.queryParameters['service']}?ticket=ST-synthetic';
        } else if (method == 'POST') {
          posts++;
          expect(form?['password'], 'synthetic-encrypted-only');
          expect(form?.containsKey('passwordText'), false);
          if (wrongPassword) {
            body = '<form id="pwdFromId"></form><span id="showErrorTip">用户名或密码错误</span>';
          } else {
            identityExpired = false;
            http.cookies.remember(uri, [
              'CASTGC=synthetic-sso; Path=/authserver; Secure; HttpOnly',
            ]);
            status = 302;
            headers['location'] =
                '${uri.queryParameters['service']}?ticket=ST-synthetic';
          }
        } else if (signedIn) {
          services.add(uri.queryParameters['service']!);
          status = 302;
          headers['location'] =
              '${uri.queryParameters['service']}?ticket=ST-synthetic';
        } else {
          body =
              '<form id="pwdFromId" method="post" action="/authserver/login">'
              '<input type="hidden" name="execution" value="synthetic-execution">'
              '<input type="hidden" name="_eventId" value="submit">'
              '<input id="pwdEncryptSalt" value="1234567890ABCDEF"></form>'
              '${keySupported ? '<div id="fidoLoginDiv"><form method="post" action="/authserver/login"><input type="hidden" name="cllt" value="fidoLogin"><input type="hidden" name="execution" value="synthetic-key-execution"><input type="hidden" name="_eventId" value="submit"></form></div>' : ''}';
        }
      }
      if (mfa &&
          !otpComplete &&
          uri.path == '/authserver/login' &&
          status == 302) {
        headers['location'] = '/authserver/reAuthCheck/reAuthLoginView.do';
      }
    } else if (uri.host == 'bkjx.wust.edu.cn') {
      businessGets++;
      if (uri.path == '/jsxsd/kscj/cjcx_query' && expiredGradeResponses > 0) {
        expiredGradeResponses--;
        return SchoolResponse(
          status: 200,
          uri: uri,
          bytes: Uint8List.fromList(utf8.encode(academicExpiredScriptFixture)),
        );
      }
      if (businessExpired && !uri.queryParameters.containsKey('ticket')) {
        return SchoolResponse(
          status: 200,
          uri: Uri.https('auth.wust.edu.cn', '/authserver/login'),
          bytes: Uint8List.fromList(
            utf8.encode('<form id="pwdFromId"></form>'),
          ),
        );
      }
      expect(
        http.cookies.header(
          Uri.parse('https://auth.wust.edu.cn/authserver/login'),
        ),
        isEmpty,
        reason: 'Business transport must never contain identity cookies',
      );
      if (uri.queryParameters.containsKey('ticket')) {
        businessExpired = false;
        http.cookies.remember(uri, [
          'bzb_jsxsd=synthetic-business; Path=/jsxsd; Secure',
        ]);
      }
      if (uri.path == '/jsxsd/kscj/cjcx_query')
        body = academicGradeFormFixture();
      if (uri.path == '/jsxsd/kscj/cjcx_list') body = academicGradesFixture();
      if (uri.path == '/jsxsd/grxx/xsxx') body = '<table id="xjkpTable"><tbody><tr><td></td></tr><tr><td></td></tr><tr><td>合成</td><td>合成</td><td></td><td></td><td>学号：synthetic-account</td></tr></tbody></table>';
    }
    return SchoolResponse(
      status: status,
      uri: uri,
      bytes: Uint8List.fromList(
        utf8.encode(body is String ? body : jsonEncode(body)),
      ),
      headers: headers,
    );
  }
}

class _Http extends SchoolTransport {
  _Http(this.server);
  final _Server server;
  @override
  Future<SchoolResponse> send(
    Uri uri, {
    String method = 'GET',
    Map<String, String>? form,
    List<MapEntry<String, String>>? formFields,
    Object? jsonBody,
    Map<String, String> headers = const {},
    bool followRedirects = true,
  }) => server.respond(this, uri, method, form);
}

void main() {
  test('冷启动复用恢复时的学校验证，再检查时仍向学校取票', () async {
    final store = _Store()..identity();
    final server = _Server();
    final auth = SchoolAuthentication(
      store,
      transportFactory: () => _Http(server),
    );
    final client = DartFoundationClient(store, authentication: auth);
    addTearDown(client.cancel);
    for (var i = 1; i <= 2; i++) {
      final result = await client.request({'action': 'inspect'});
      expect(result['unifiedVerified'], true);
      expect(result['academicVerified'], false);
      expect(server.identityGets, i);
      expect(server.services, List.filled(i, schoolServices['academic']));
    }
    expect(server.posts, 0);
    expect(server.businessGets, 0);
    expect(store.loads.where((k) => k.startsWith('password:')), isEmpty);
  });

  test('已通过通行密钥登录时可打开校园服务，不解除错误密码的自动提交限制', () async {
    final store = _Store()
      ..identity()
      ..enableKey();
    store.values['auth-blocked:synthetic-account'] = 'credentials_rejected';
    store.values.remove('password:synthetic-account');
    final server = _Server()
      ..identityExpired = true
      ..keySupported = true;
    final auth = SchoolAuthentication(
      store,
      transportFactory: () => _Http(server),
    );
    addTearDown(auth.cancel);
    await auth.ensureIdentity();
    expect(server.keyPosts, 1);
    for (final key in ['shuttle', 'library', 'second-class']) {
      final business = await auth.businessSession(key);
      expect(business.closed, isFalse);
      expect(business.cookies.export(), isEmpty);
    }
    expect(
      store.values['auth-blocked:synthetic-account'],
      'credentials_rejected',
    );
    expect(store.loads.where((k) => k.startsWith('password:')), isEmpty);
    expect(server.posts, 0);
  });

  test('密码已被拒绝且没有可用密钥时，校园服务不重试', () async {
    final store = _Store()..identity();
    store.values['auth-blocked:synthetic-account'] = 'credentials_rejected';
    final server = _Server();
    final auth = SchoolAuthentication(
      store,
      transportFactory: () => _Http(server),
    );
    addTearDown(auth.cancel);
    await expectLater(
      auth.businessSession('library'),
      throwsA(
        isA<FoundationException>().having(
          (e) => e.code,
          'code',
          'credentials_rejected',
        ),
      ),
    );
    expect(server.calls, isEmpty);
    expect(store.loads.where((k) => k.startsWith('password:')), isEmpty);
  });

  for (final mode in ['密码', '统一认证缓存', '通行密钥', '教务缓存', '新教务会话']) {
    test('$mode 验证后写入失败会释放连接，不再提交密码或删除有效快照', () async {
      final store = _Store()..identity();
      final server = _Server();
      if (mode == '教务缓存') store.seed();
      if (mode == '通行密钥') {
        store.enableKey();
        server.keySupported = true;
        store.values.remove('union-session:synthetic-account');
      }
      final transports = <_Http>[];
      final auth = SchoolAuthentication(
        store,
        transportFactory: () {
          final transport = _Http(server);
          transports.add(transport);
          return transport;
        },
      );
      addTearDown(auth.cancel);
      final academic = mode.contains('教务');
      store.rejectSave = academic ? 'dart-session:' : 'union-session:';
      final pending = mode == '密码'
          ? auth.login('synthetic-account', 'synthetic-correct')
          : academic
          ? auth.ensureSession()
          : auth.ensureIdentity();
      await expectLater(
        pending,
        throwsA(
          isA<FoundationException>().having(
            (e) => e.code,
            'code',
            'session_save_failed',
          ),
        ),
      );
      expect(transports.first.closed, isTrue);
      expect(server.posts, mode == '密码' ? 1 : 0);
      expect(server.keyPosts, mode == '通行密钥' ? 1 : 0);
      expect(store.loads.where((k) => k.startsWith('password:')), isEmpty);
      if (mode == '统一认证缓存') {
        expect(store.values['union-session:synthetic-account'], isNotNull);
      }
      if (mode == '教务缓存') {
        expect(store.values['session:synthetic-account'], isNotNull);
      }
      expect(auth.academicVerified, false);
      if (!academic) expect(auth.identityVerified, false);
    });
  }

  test('HTTP 200 脚本登录页只刷新教务会话，保留有效 SSO', () async {
    final store = _Store()..identity();
    final server = _Server();
    final auth = SchoolAuthentication(
      store,
      transportFactory: () => _Http(server),
    );
    final client = DartFoundationClient(store, authentication: auth);
    addTearDown(client.cancel);
    await auth.ensureSession();
    final tickets = server.services.length;
    server.expiredGradeResponses = 1;
    final result = await client.request({
      'action': 'query',
      'resource': 'grades',
    });
    expect((result['result'] as Map)['courses'], hasLength(2));
    expect(server.services.length, tickets + 1);
    expect(server.posts, 0);
    expect(server.keyPosts, 0);
    expect(store.loads.where((key) => key.startsWith('password:')), isEmpty);
    expect(
      server.calls.where((call) => call.endsWith('/kscj/cjcx_query')),
      hasLength(2),
    );
  });

  test('HTTP 200 脚本登录页遇到 SSO 同时过期时使用已有密钥恢复', () async {
    final store = _Store()
      ..identity()
      ..enableKey();
    final server = _Server()..keySupported = true;
    final auth = SchoolAuthentication(
      store,
      transportFactory: () => _Http(server),
    );
    final client = DartFoundationClient(store, authentication: auth);
    addTearDown(client.cancel);
    await auth.ensureSession();
    server.identityExpired = true;
    server.expiredGradeResponses = 1;
    final result = await client.request({
      'action': 'query',
      'resource': 'grades',
    });
    expect((result['result'] as Map)['courses'], hasLength(2));
    expect(server.keyPosts, 1);
    expect(store.signatures, 1);
    expect(server.posts, 0);
    expect(store.loads.where((key) => key.startsWith('password:')), isEmpty);
  });

  test('恢复后仍返回脚本登录页时停止，不循环取票或反复登录', () async {
    final store = _Store()..identity();
    final server = _Server();
    final auth = SchoolAuthentication(
      store,
      transportFactory: () => _Http(server),
    );
    final client = DartFoundationClient(store, authentication: auth);
    addTearDown(client.cancel);
    await auth.ensureSession();
    final tickets = server.services.length;
    server.expiredGradeResponses = 2;
    await expectLater(
      client.request({'action': 'query', 'resource': 'grades'}),
      throwsA(
        isA<FoundationException>().having(
          (error) => error.code,
          'code',
          'authentication_required',
        ),
      ),
    );
    expect(server.services.length, tickets + 1);
    expect(server.posts, 0);
    expect(
      server.calls.where((call) => call.endsWith('/kscj/cjcx_query')),
      hasLength(2),
    );
  });

  test('后台返回时检查登录必须向学校复核，过期后等待密钥恢复', () async {
    final store = _Store()
      ..identity()
      ..enableKey();
    final server = _Server()..keySupported = true;
    final auth = SchoolAuthentication(
      store,
      transportFactory: () => _Http(server),
    );
    final client = DartFoundationClient(store, authentication: auth);
    addTearDown(client.cancel);
    await client.request({'action': 'inspect'});
    server.identityExpired = true;
    final result = await client.request({'action': 'inspect'});
    expect(result['unifiedVerified'], true);
    expect(server.keyPosts, 1);
    expect(store.signatures, 1);
    expect(server.posts, 0);
  });

  test('后台恢复后统一认证和教务均过期，查询成绩先以已启用密钥恢复', () async {
    final store = _Store()
      ..identity()
      ..enableKey();
    final server = _Server()..keySupported = true;
    final auth = SchoolAuthentication(
      store,
      transportFactory: () => _Http(server),
    );
    final client = DartFoundationClient(store, authentication: auth);
    addTearDown(client.cancel);
    await auth.ensureSession();
    server.identityExpired = true;
    server.businessExpired = true;
    final result = await client.request({
      'action': 'query',
      'resource': 'grades',
    });
    expect(result['state'], 'complete');
    expect((result['result'] as Map)['courses'], hasLength(2));
    expect(server.keyPosts, 1);
    expect(store.signatures, 1);
    expect(server.posts, 0);
    expect(store.loads.where((key) => key.startsWith('password:')), isEmpty);
    expect(
      jsonDecode(store.values['school-key:synthetic-account']!)['enabled'],
      true,
    );
  });

  test('后台恢复后的并发取票共用一次密钥登录', () async {
    final store = _Store()
      ..identity()
      ..enableKey();
    final server = _Server()..keySupported = true;
    final auth = SchoolAuthentication(
      store,
      transportFactory: () => _Http(server),
    );
    addTearDown(auth.cancel);
    await auth.ensureIdentity();
    server.identityExpired = true;
    final tickets = await Future.wait(
      List.generate(12, (_) => auth.serviceTicket(schoolServices['academic']!)),
    );
    expect(tickets.toSet(), {'ST-synthetic'});
    expect(server.keyPosts, 1);
    expect(store.signatures, 1);
    expect(server.posts, 0);
  });

  test('登录与 OTP 续接按真实请求更新可见阶段', () async {
    final store = _Store(), server = _Server()..mfa = true;
    final auth = SchoolAuthentication(
      store,
      transportFactory: () => _Http(server),
    );
    final client = DartFoundationClient(store, authentication: auth);
    final messages = <String>[];
    final subscription = client.progress.listen((p) {
      if (p != null) messages.add(p.message);
    });
    await expectLater(
      client.request({
        'action': 'login',
        'username': 'synthetic-account',
        'password': 'synthetic-password',
      }),
      throwsA(isA<FoundationException>()),
    );
    expect(
      messages,
      containsAllInOrder([
        '正在连接统一认证中心',
        '正在获取安全验证',
        '正在处理安全验证',
        '正在完成滑块验证',
        '正在提交安全验证',
        '正在验证账号密码',
        '正在获取校外验证方式',
      ]),
    );
    await client.request({'action': 'mfa-complete', 'code': '123456'});
    expect(messages, containsAllInOrder(['正在验证校外登录', '验证已通过，正在完成登录']));
    expect(client.currentProgress, isNull);
    await subscription.cancel();
    client.cancel();
  });
  test('密码和滑块仅提交一次，OTP 更正后续接 SSO 与教务', () async {
    final store = _Store(), server = _Server()..mfa = true;
    final auth = SchoolAuthentication(
      store,
      transportFactory: () => _Http(server),
    );
    await expectLater(
      auth.login('synthetic-account', 'synthetic-password'),
      throwsA(
        isA<FoundationException>().having(
          (e) => e.code,
          'code',
          'mfa_required',
        ),
      ),
    );
    expect(server.posts, 1);
    expect(auth.identityVerified, false);
    await expectLater(
      auth.ensureIdentity(),
      throwsA(
        isA<FoundationException>().having(
          (e) => e.code,
          'code',
          'mfa_required',
        ),
      ),
    );
    server.rejectOtp = true;
    await expectLater(
      auth.completeOtp(code: '123456'),
      throwsA(
        isA<FoundationException>().having(
          (e) => e.code,
          'code',
          'mfa_rejected',
        ),
      ),
    );
    server.rejectOtp = false;
    await auth.completeOtp(code: '654321');
    await auth.ensureIdentity();
    await auth.ensureSession();
    expect(server.posts, 1);
    expect(server.otpSubmissions, 2);
    expect(
      server.calls.where((p) => p.endsWith('verifySliderCaptcha.htl')).length,
      1,
    );
    expect(auth.academicVerified, true);
    auth.cancel();
  });
  test('保存令牌自动完成二次验证，后续查询不残留等待状态', () async {
    final store = _Store()..identity(), server = _Server()..mfa = true;
    store.values['school-otp:synthetic-account'] =
        'otpauth://totp/test?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ';
    final auth = SchoolAuthentication(
      store,
      transportFactory: () => _Http(server),
    );
    await auth.ensureIdentity();
    await auth.ensureIdentity();
    expect(auth.identityVerified, true);
    expect(server.posts, 0);
    expect(server.otpSubmissions, 1);
    auth.cancel();
  });
  test('取消待验证会话后不能继续提交 OTP', () async {
    final store = _Store()..identity(), server = _Server()..mfa = true;
    final auth = SchoolAuthentication(
      store,
      transportFactory: () => _Http(server),
    );
    await expectLater(
      auth.ensureIdentity(),
      throwsA(isA<FoundationException>()),
    );
    auth.cancel();
    expect(
      () => auth.completeOtp(code: '123456'),
      throwsA(
        isA<FoundationException>().having(
          (e) => e.code,
          'code',
          'mfa_session_expired',
        ),
      ),
    );
    expect(server.otpSubmissions, 0);
  });
  test('SSO supplies per-service tickets and restores academic without reading a password', () async {
    final store = _Store()..identity(), server = _Server();
    final auth = SchoolAuthentication(
      store,
      transportFactory: () => _Http(server),
    );
    await auth.ensureIdentity();
    expect(auth.identityVerified, true);
    expect(auth.academicVerified, false);
    expect(
      server.businessGets,
      0,
      reason: 'Identity login does not depend on academic availability',
    );
    for (final value in schoolServices.values) {
      expect(await auth.serviceTicket(value), 'ST-synthetic');
    }
    await auth.ensureSession();
    expect(auth.academicVerified, true);
    expect(server.posts, 0);
    expect(store.loads.where((k) => k.startsWith('password:')), isEmpty);
    expect(server.services.toSet(), containsAll(schoolServices.values));
    auth.cancel();
  });
  test(
    'Business expiry refreshes only business while valid SSO is reused',
    () async {
      final store = _Store()..identity(), server = _Server();
      final auth = SchoolAuthentication(
        store,
        transportFactory: () => _Http(server),
      );
      var tries = 0;
      final value = await auth.withSession((_) async {
        if (++tries == 1)
          throw const FoundationException(
            'authentication_required',
            'synthetic business expired',
          );
        return 7;
      });
      expect(value, 7);
      expect(tries, 2);
      expect(server.posts, 0);
      expect(store.loads.where((k) => k.startsWith('password:')), isEmpty);
      auth.cancel();
    },
  );
  test('Server password rejection stops after one POST and blocks future automatic attempts', () async {
    final store = _Store(), server = _Server()..wrongPassword = true;
    final auth = SchoolAuthentication(
      store,
      transportFactory: () => _Http(server),
    );
    final rejected = throwsA(
      isA<FoundationException>().having(
        (e) => e.code,
        'code',
        'credentials_rejected',
      ),
    );
    await expectLater(
      auth.login('synthetic-account', 'synthetic-wrong'),
      rejected,
    );
    expect(server.posts, 1);
    expect(store.values['password:synthetic-account'], isNull);
    await expectLater(auth.ensureIdentity(), rejected);
    await expectLater(auth.ensureSession(), rejected);
    auth.cancel();
    final restarted = SchoolAuthentication(
      store,
      transportFactory: () => _Http(server),
    );
    await expectLater(restarted.ensureIdentity(), rejected);
    expect(server.posts, 1);
    server.wrongPassword = false;
    await restarted.login('synthetic-account', 'synthetic-corrected');
    expect(server.posts, 2);
    expect(store.values['auth-blocked:synthetic-account'], isNull);
    expect(restarted.identityVerified, true);
    expect(restarted.academicVerified, false);
    restarted.cancel();
  });
  test('Concurrent identity restores share one password submission', () async {
    final store = _Store()..identity(),
        server = _Server()..identityExpired = true;
    final auth = SchoolAuthentication(
      store,
      transportFactory: () => _Http(server),
    );
    await Future.wait(List.generate(12, (_) => auth.ensureIdentity()));
    expect(server.posts, 1);
    expect(auth.restoredWithPassword, true);
    auth.cancel();
  });
  test(
    'Business sessions finish loading, remain isolated and survive restart',
    () async {
      final store = _Store()..identity(), server = _Server();
      final auth = SchoolAuthentication(
        store,
        transportFactory: () => _Http(server),
      );
      final library = await auth
          .businessSession('library')
          .timeout(const Duration(seconds: 1));
      final portal = await auth
          .businessSession('shuttle')
          .timeout(const Duration(seconds: 1));
      expect(identical(library, portal), false);
      library.cookies.remember(Uri.parse(schoolServices['library']!), [
        'LIB=synthetic-library; Path=/; Secure',
      ]);
      await auth.saveBusinessSession('library', library);
      auth.cancel();
      final restored = await auth
          .businessSession('library')
          .timeout(const Duration(seconds: 1));
      expect(
        restored.cookies.header(Uri.parse(schoolServices['library']!)),
        contains('LIB=synthetic-library'),
      );
      expect(
        restored.cookies.header(
          Uri.parse('https://auth.wust.edu.cn/authserver/login'),
        ),
        isEmpty,
      );
      auth.cancel();
    },
  );
  test(
    'Concurrent expiry after verified SSO shares one password recovery',
    () async {
      final store = _Store()..identity(), server = _Server();
      final auth = SchoolAuthentication(
        store,
        transportFactory: () => _Http(server),
      );
      await auth.ensureIdentity();
      server.identityExpired = true;
      final tickets = await Future.wait(
        List.generate(
          12,
          (_) => auth.serviceTicket(schoolServices['shuttle']!),
        ),
      );
      expect(tickets.toSet(), {'ST-synthetic'});
      expect(server.posts, 1);
      auth.cancel();
    },
  );
  test('Only supported services and matching one-time ticket callbacks are accepted', () {
    expect(
      () => checkedSchoolService('https://evil.example/'),
      throwsA(isA<FoundationException>()),
    );
    final service = Uri.parse(schoolServices['academic']!);
    expect(
      () => checkedServiceTicket(
        Uri.parse('https://evil.example/?ticket=ST-secret'),
        service,
      ),
      throwsA(isA<FoundationException>()),
    );
    expect(
      () => checkedServiceTicket(
        service.replace(query: 'ticket=ST-one&ticket=ST-two'),
        service,
      ),
      throwsA(isA<FoundationException>()),
    );
  });
  test('Password messages come only from explicit server error containers', () {
    expect(
      authenticationRejection(
        '<script>var msg="密码错误";</script><span id="showErrorTip"></span>',
      ),
      isNull,
    );
    expect(
      authenticationRejection('<span id="showErrorTip">密码错误</span>')?.code,
      'credentials_rejected',
    );
    expect(
      authenticationRejection('<span id="showErrorTip">验证码错误</span>')?.code,
      'captcha_rejected',
    );
    expect(
      authenticationRejection('<span id="showErrorTip">密码已过期</span>')?.code,
      'password_expired',
    );
    expect(
      authenticationRejection('<span id="showErrorTip">账号已锁定</span>')?.code,
      'account_locked',
    );
  });
  test(
    'Logout clears central, business, compatibility and blocked credentials',
    () async {
      final store = _Store()..identity();
      for (final key in [
        'auth-blocked:',
        'school-otp:',
        'business-session:library:',
        'business-session:shuttle:',
        'business-session:second-class:',
      ]) {
        store.values['${key}synthetic-account'] = 'synthetic';
      }
      final auth = SchoolAuthentication(
        store,
        transportFactory: () => _Http(_Server()),
      );
      await auth.logout();
      expect(store.values, isEmpty);
    },
  );
}
