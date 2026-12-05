import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/foundation/school_otp_enrollment.dart';
import 'package:wust_wiki/foundation/school_security.dart';
import 'package:wust_wiki/foundation/totp.dart';
import 'package:wust_wiki/foundation/transport.dart';
import 'auth_test.dart' show MemoryPlatform;

const _token =
    'otpauth://totp/Test:student?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ';

class _Platform extends MemoryPlatform {
  @override
  Future<Map<String, dynamic>> invoke(
    String op, [
    Map<String, dynamic> args = const {},
  ]) async {
    if (op == 'otpQr') return {'value': _token};
    return super.invoke(op, args);
  }
}

class _School extends SchoolTransport {
  final calls = <String>[];
  bool verified = false,
      rejectCode = false,
      rejectBind = false,
      invalidQr = false;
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
    calls.add(uri.path);
    final fields = jsonBody as Map? ?? {};
    Map<String, dynamic> body = {'code': '0'};
    if (uri.path.endsWith('/isUserRecheckNecessary')) {
      expect(uri.queryParameters['needOtpSign'], 'true');
      body = {
        'code': verified ? '0' : '2106010002',
        'datas': {'sign': 'synthetic-enrollment-sign'},
      };
    } else if (uri.path.endsWith('/recheckApproach')) {
      body['datas'] = {'approachName': 'email,phone'};
    } else if (uri.path.endsWith('/getSign')) {
      expect(fields['type'], '1');
      body['datas'] = 'synthetic-send-sign';
    } else if (uri.path.endsWith('/sendReAuthPhoneDynamicCode')) {
      expect(fields['sign'], 'synthetic-send-sign');
      body['datas'] = '60';
    } else if (uri.path.endsWith('/recheckUserInfo')) {
      expect(fields['reauthType'], 'phone');
      expect(fields['captcha'], '123456');
      body = rejectCode
          ? {'code': '1'}
          : {
              'code': '0',
              'datas': {'sign': 'synthetic-enrollment-sign'},
            };
      verified = !rejectCode;
    } else if (uri.path.endsWith('/getOtpInfo')) {
      expect(fields['sign'], 'synthetic-enrollment-sign');
      body['data'] = {
        'date': '2026-12-04 12:00:10',
        if (!invalidQr) 'base64OptUrl': 'synthetic-image',
      };
    } else if (uri.path.endsWith('/bindOtp')) {
      expect(
        fields['dynamicCode'],
        TotpCredential.parse(
          _token,
        ).codeAt(DateTime.parse('2026-12-04T12:00:10+08:00')),
      );
      body['code'] = rejectBind ? '1' : '0';
    } else if (uri.path != schoolKeyCenter.path &&
        !uri.path.endsWith('/getUserConf') &&
        uri.path != '/authserver/bfp/info') {
      throw StateError('Unexpected endpoint ${uri.path}');
    }
    return SchoolResponse(
      status: 200,
      uri: uri,
      bytes: Uint8List.fromList(utf8.encode(jsonEncode(body))),
    );
  }
}

void main() {
  late _Platform platform;
  late _School school;
  late SchoolOtpEnrollment enrollment;
  setUp(() {
    platform = _Platform();
    school = _School();
    enrollment = SchoolOtpEnrollment(
      platform,
      'synthetic-account',
      school,
      () {},
      (_) async {},
      (_) async {},
    );
  });

  test('本机已有有效 OTP 时不发请求也不重复收验证码', () async {
    platform.values['school-otp:synthetic-account'] = _token;
    expect((await enrollment.run('bind'))['state'], 'bound');
    expect(school.calls, isEmpty);
  });

  test('校内首次绑定复用个人中心，先等待验证码，再签发并验证令牌', () async {
    final prompt = await enrollment.run('bind');
    expect(prompt['methods'], ['email', 'phone']);
    expect(platform.values, isEmpty);
    expect(school.calls.any((p) => p.endsWith('/getOtpInfo')), false);
    await enrollment.sendCode('phone');
    expect((await enrollment.verify('phone', '123456'))['state'], 'bound');
    expect(platform.values['school-otp:synthetic-account'], _token);
    expect(
      school.calls.where((p) => p.endsWith('/sendReAuthPhoneDynamicCode')),
      hasLength(1),
    );
    expect(school.calls.where((p) => p.endsWith('/bindOtp')), hasLength(1));
    expect(
      school.calls.any(
        (p) =>
            p.contains('/authserver/reAuthCheck') || p.endsWith('/unbindOtp'),
      ),
      false,
    );
  });

  test('验证码错误停留原会话，更正后继续，不重复登录或申请短信', () async {
    await enrollment.run('bind');
    await enrollment.sendCode('phone');
    school.rejectCode = true;
    await expectLater(
      enrollment.verify('phone', '123456'),
      throwsA(isA<FoundationException>()),
    );
    expect(platform.values.containsKey('school-otp:synthetic-account'), false);
    expect(
      int.tryParse(platform.values['school-key-reminder:synthetic-account']!),
      isNotNull,
    );
    school.rejectCode = false;
    expect((await enrollment.verify('phone', '123456'))['state'], 'bound');
    expect(
      school.calls.where((p) => p.endsWith('/sendReAuthPhoneDynamicCode')),
      hasLength(1),
    );
  });

  test('学校未确认绑定时不保存令牌，重试复用已验证的候选', () async {
    school.verified = true;
    school.rejectBind = true;
    await expectLater(
      enrollment.run('bind'),
      throwsA(isA<FoundationException>()),
    );
    expect(platform.values, isEmpty);
    school.rejectBind = false;
    expect((await enrollment.verify('phone', '123456'))['state'], 'bound');
    expect(school.calls.where((p) => p.endsWith('/getOtpInfo')), hasLength(1));
  });

  test('学校二维码响应不完整时不提交绑定也不保存', () async {
    school.verified = true;
    school.invalidQr = true;
    await expectLater(
      enrollment.run('bind'),
      throwsA(isA<FoundationException>()),
    );
    expect(platform.values, isEmpty);
    expect(school.calls.any((p) => p.endsWith('/bindOtp')), false);
  });

  test('损坏的本机令牌重新绑定，保留其他账号的令牌', () async {
    platform.values['school-otp:synthetic-account'] = 'broken';
    platform.values['school-otp:another-account'] = _token;
    expect((await enrollment.run('bind'))['state'], 'verification');
    expect(platform.values.containsKey('school-otp:synthetic-account'), false);
    expect(platform.values['school-otp:another-account'], _token);
  });
}
