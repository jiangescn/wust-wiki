import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/foundation/auth.dart';
import 'package:wust_wiki/foundation/auth_response.dart';
import 'package:wust_wiki/foundation/school_passkey.dart';
import 'package:wust_wiki/foundation/transport.dart';
import 'auth_test.dart' show MemoryPlatform;

final _id = base64UrlEncode(List.filled(32, 7)).replaceAll('=', '');
final _binding = {
  'userId': 'opaque-user',
  'deviceId': 'school-device',
  'credentialId': _id,
  'label': 'Wiki test',
  'enabled': true,
};

class _Platform extends MemoryPlatform {
  int created = 0, deleted = 0, signatures = 0;
  @override
  Future<Map<String, dynamic>> invoke(
    String operation, [
    Map<String, dynamic> args = const {},
  ]) async {
    if (operation == 'passkeyExists') return {'exists': true};
    if (operation == 'passkeyCreate') {
      created++;
      return {
        'credential': {
          'id': _id,
          'type': 'public-key',
          'response': {'attestationObject': 'synthetic'},
        },
      };
    }
    if (operation == 'passkeyDelete') {
      deleted++;
      return {};
    }
    if (operation == 'passkeySign') {
      signatures++;
      return {
        'credential': {
          'id': _id,
          'type': 'public-key',
          'response': {'signature': 'synthetic'},
        },
      };
    }
    return super.invoke(operation, args);
  }
}

class _School extends SchoolTransport {
  final calls = <String>[];
  bool rejected = false,
      timeout = false,
      uncertain = false,
      verified = false,
      codeRejected = false;
  Map<String, dynamic>? finishFields;
  bool existingDevice = false;
  @override
  Future<SchoolResponse> send(
    Uri uri, {
    String method = 'GET',
    Map<String, String>? form,
    List<MapEntry<String, String>>? formFields,
    Object? jsonBody,
    Map<String, String> headers = const {},
    bool followRedirects = true,
  }) async {
    calls.add('$method ${uri.path}');
    if (uri.path == '/authserver/login') {
      if (method == 'POST') {
        expect(form!['cllt'], 'fidoLogin');
        expect(form['username'], 'opaque-user');
        expect(form.containsKey('password'), false);
        final signed = jsonDecode(form['responseJson']!) as Map;
        expect(signed['requestId'], 'request-id');
        expect(signed['credential']['id'], _id);
        cookies.remember(uri, [
          'CASTGC=synthetic; Path=/authserver; Secure; HttpOnly',
        ]);
        return SchoolResponse(
          status: 302,
          uri: uri,
          bytes: Uint8List(0),
          headers: {
            'location': '${schoolServices['academic']}?ticket=ST-synthetic',
          },
        );
      }
      return text(
        uri,
        '<div id="fidoLoginDiv"><form method="post" action="/authserver/login"><input type="hidden" name="cllt" value="fidoLogin"><input type="hidden" name="execution" value="e1s1"><input type="hidden" name="_eventId" value="submit"></form></div>',
      );
    }
    if (uri.path == '/authserver/startAssertion') {
      if (timeout) throw const FoundationException('network_timeout', '网络超时');
      expect(jsonBody, {'userId': 'opaque-user', 'id': 'school-device'});
      return json(
        uri,
        rejected
            ? {'success': false}
            : {
                'result': {
                  'request': {
                    'requestId': 'request-id',
                    'sessionToken': null,
                    'publicKeyCredentialRequestOptions': {
                      'challenge': _id,
                      'rpId': 'auth.wust.edu.cn',
                    },
                  },
                },
              },
      );
    }
    if (uri.path == '/personalInfo/personCenter/index.html')
      return text(uri, 'personal center');
    if (uri.path == '/authserver/bfp/info') {
      cookies.remember(uri, [
        'MULTIFACTOR_BROWSER_FINGERPRINT=synthetic; Path=/; Secure',
      ]);
      return text(uri, '');
    }
    final path = uri.path.replaceFirst('/personalInfo', '');
    final fields = jsonBody as Map? ?? {};
    switch (path) {
      case '/common/getUserConf':
        cookies.remember(uri, [
          'REFERERCE_TOKEN=synthetic; Path=/personalInfo; Secure',
          'XSRF-TOKEN=synthetic; Path=/personalInfo; Secure',
        ]);
        return json(uri, {'code': '0'});
      case '/common/isUserRecheckNecessary':
        return json(uri, {'code': verified ? '0' : '2106010002'});
      case '/common/recheckApproach':
        return json(uri, {
          'code': '0',
          'datas': {'approachName': 'phone,email'},
        });
      case '/common/getSign':
        expect(fields['type'], '1');
        expect(headers['refererToken'], 'synthetic');
        return json(uri, {'code': '0', 'datas': 'synthetic-sign'});
      case '/common/sendReAuthPhoneDynamicCode':
        return json(uri, {'code': '0', 'datas': '60'});
      case '/common/recheckUserInfo':
        if (codeRejected) return json(uri, {'code': '1'});
        expect(fields['reauthType'], 'phone');
        expect(fields['captcha'], '123456');
        verified = true;
        return json(uri, {'code': '0'});
      case '/accountSecurity/startRegister':
        return json(uri, {
          'code': '0',
          'datas': {
            'request': {
              'requestId': 'register-id',
              'sessionToken': null,
              'publicKeyCredentialCreationOptions': {
                'challenge': _id,
                'rp': {'id': 'auth.wust.edu.cn'},
              },
            },
          },
        });
      case '/accountSecurity/finishRegister':
        finishFields = Map<String, dynamic>.from(fields);
        if (uncertain) throw const FoundationException('network_timeout', '超时');
        existingDevice = !rejected;
        return json(
          uri,
          rejected
              ? {'code': '1'}
              : {
                  'code': '0',
                  'datas': {
                    'result': 'opaque-user',
                    'anonbiometricsd': 'school-device',
                  },
                },
        );
      case '/accountSecurity/queryAllDevices':
        return json(uri, {
          'code': '0',
          'datas': [
            if (existingDevice)
              {
                'id': 'school-device',
                'userId': 'school-owner',
                'deviceName': 'Wiki test',
              },
          ],
        });
      case '/accountSecurity/deleteDevice':
        expect(fields['id'], 'school-device');
        expect(fields['response'], 'school-owner');
        return json(uri, {'code': '0'});
    }
    throw StateError('Unexpected school endpoint $method ${uri.path}');
  }

  SchoolResponse text(Uri uri, String data) => SchoolResponse(
    status: 200,
    uri: uri,
    bytes: Uint8List.fromList(utf8.encode(data)),
  );
  SchoolResponse json(Uri uri, Object data) => text(uri, jsonEncode(data));
}

void main() {
  test(
    'registration keeps the device fingerprint from the completed school login',
    () async {
      final platform = _Platform(), school = _School();
      final url = Uri.https('auth.wust.edu.cn', '/authserver/bfp/info');
      school.cookies.remember(url, [
        'MULTIFACTOR_BROWSER_FINGERPRINT=verified-device; Path=/; Secure',
      ]);
      final flow = SchoolKeyEnrollment(
        SchoolPasskey(platform, 'synthetic'),
        school,
        () {},
      );
      final result = await flow.run('register');
      expect(school.calls.where((call) => call.contains('/bfp/info')), isEmpty);
      expect(
        school.cookies.header(url),
        contains('MULTIFACTOR_BROWSER_FINGERPRINT=verified-device'),
      );
      expect(result['state'], 'verification');
    },
  );
  test(
    'an existing personal-center verification proceeds without sending another code',
    () async {
      final platform = _Platform(), school = _School()..verified = true;
      school.cookies.remember(
        Uri.https('auth.wust.edu.cn', '/authserver/bfp/info'),
        ['MULTIFACTOR_BROWSER_FINGERPRINT=verified-device; Path=/; Secure'],
      );
      final flow = SchoolKeyEnrollment(
        SchoolPasskey(platform, 'synthetic'),
        school,
        () {},
      );
      expect((await flow.run('register'))['state'], 'registered');
      expect(
        school.calls.any(
          (call) => call.contains('sendReAuth') || call.contains('getSign'),
        ),
        false,
      );
    },
  );
  test(
    'removal uses the exact school device owner and clears the local key only after school confirmation',
    () async {
      final platform = _Platform();
      platform.values['school-key:synthetic'] = jsonEncode(_binding);
      final school = _School()
        ..verified = true
        ..existingDevice = true;
      final key = SchoolPasskey(platform, 'synthetic');
      final flow = SchoolKeyEnrollment(key, school, () {});
      expect((await flow.run('remove'))['state'], 'removed');
      expect(school.calls.where((c) => c.contains('deleteDevice')).length, 1);
      expect(platform.deleted, 1);
      expect(await key.binding(), isNull);
    },
  );
  test(
    'expired school session restores with the registered key without password or slider requests',
    () async {
      final platform = _Platform();
      platform.values['active-account'] = 'synthetic';
      platform.values['school-key:synthetic'] = jsonEncode(_binding);
      final school = _School();
      final auth = SchoolAuthentication(
        platform,
        transportFactory: () => school,
      );
      await auth.ensureIdentity();
      expect(auth.identityVerified, true);
      expect(auth.restoredWithPassword, false);
      expect(platform.signatures, 1);
      expect(school.calls, [
        'GET /authserver/login',
        'POST /authserver/startAssertion',
        'POST /authserver/login',
      ]);
      expect(platform.values.containsKey('union-session:synthetic'), true);
    },
  );
  test(
    'network timeout preserves the key and does not fall back to password',
    () async {
      final platform = _Platform();
      platform.values['active-account'] = 'synthetic';
      platform.values['school-key:synthetic'] = jsonEncode(_binding);
      final school = _School()..timeout = true;
      final auth = SchoolAuthentication(
        platform,
        transportFactory: () => school,
      );
      await expectLater(
        auth.ensureIdentity(),
        throwsA(
          isA<FoundationException>().having(
            (e) => e.code,
            'code',
            'network_timeout',
          ),
        ),
      );
      expect(
        (jsonDecode(platform.values['school-key:synthetic']!)
            as Map)['enabled'],
        true,
      );
      expect(platform.signatures, 0);
    },
  );
  test(
    'explicit school key rejection disables automatic key retry before password fallback',
    () async {
      final platform = _Platform();
      platform.values['active-account'] = 'synthetic';
      platform.values['school-key:synthetic'] = jsonEncode(_binding);
      final school = _School()..rejected = true;
      final auth = SchoolAuthentication(
        platform,
        transportFactory: () => school,
      );
      await expectLater(
        auth.ensureIdentity(),
        throwsA(
          isA<FoundationException>().having(
            (e) => e.code,
            'code',
            'login_required',
          ),
        ),
      );
      expect(
        (jsonDecode(platform.values['school-key:synthetic']!)
            as Map)['enabled'],
        false,
      );
      expect(platform.deleted, 0);
    },
  );
  test(
    'registration waits for a requested SMS, verifies once and persists the opaque school identifiers',
    () async {
      final platform = _Platform(), school = _School();
      final key = SchoolPasskey(platform, 'synthetic');
      final flow = SchoolKeyEnrollment(key, school, () {});
      final prompt = await flow.run('register');
      expect(prompt['methods'], ['phone', 'email']);
      expect(school.calls.any((c) => c.contains('sendReAuth')), false);
      expect(platform.created, 0);
      expect((await flow.sendCode('phone'))['retryAfter'], 60);
      expect(
        int.tryParse(platform.values['school-key-reminder:synthetic']!),
        isNotNull,
      );
      await flow.sendCode('phone');
      expect(school.calls.where((c) => c.contains('sendReAuth')).length, 1);
      final done = await flow.verify('phone', '123456');
      expect(done['registered'], true);
      expect(done['enabled'], true);
      expect((await key.binding())!['userId'], 'opaque-user');
      expect(school.finishFields!['anonbiometricsd'], null);
      expect(platform.values.containsKey(key.pendingStorage), false);
      await flow.run('register');
      expect(platform.created, 1);
    },
  );
  test(
    'incorrect verification code retains the same registration context without creating a key',
    () async {
      final platform = _Platform(), school = _School()..codeRejected = true;
      final flow = SchoolKeyEnrollment(
        SchoolPasskey(platform, 'synthetic'),
        school,
        () {},
      );
      await flow.run('register');
      await expectLater(
        flow.verify('phone', '123456'),
        throwsA(isA<FoundationException>()),
      );
      expect(platform.created, 0);
      school.codeRejected = false;
      expect((await flow.verify('phone', '123456'))['state'], 'registered');
    },
  );
  test(
    'uncertain school submission retains the candidate and prohibits duplicate registration',
    () async {
      final platform = _Platform(),
          school = _School()
            ..verified = true
            ..uncertain = true;
      final key = SchoolPasskey(platform, 'synthetic');
      final flow = SchoolKeyEnrollment(key, school, () {});
      await expectLater(
        flow.run('register'),
        throwsA(
          isA<FoundationException>().having(
            (e) => e.code,
            'code',
            'passkey_uncertain',
          ),
        ),
      );
      expect(platform.values.containsKey(key.pendingStorage), true);
      expect(platform.deleted, 0);
      await expectLater(
        flow.run('register'),
        throwsA(isA<FoundationException>()),
      );
      expect(platform.created, 1);
      final recovery = SchoolKeyEnrollment(key, school, () {});
      await recovery.run('recover');
      expect(platform.values.containsKey(key.pendingStorage), false);
      expect(platform.deleted, 1);
    },
  );
}
