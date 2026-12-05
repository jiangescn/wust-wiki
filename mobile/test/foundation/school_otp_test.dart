import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/foundation/school_otp.dart';
import 'package:wust_wiki/foundation/auth_response.dart';
import 'package:wust_wiki/foundation/totp.dart';
import 'package:wust_wiki/foundation/transport.dart';
import 'auth_test.dart' show MemoryPlatform;

const syntheticUri =
    'otpauth://totp/Synthetic:test?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ';

class OtpPlatform extends MemoryPlatform {
  bool failSave = false;
  @override
  Future<Map<String, dynamic>> invoke(
    String operation, [
    Map<String, dynamic> arguments = const {},
  ]) async {
    if (operation == 'otpQr') return {'value': syntheticUri};
    return super.invoke(operation, arguments);
  }

  @override
  Future<void> save(String key, String value) async {
    if (failSave)
      throw const FoundationException(
        'platform_failed',
        'synthetic storage failure',
      );
    await super.save(key, value);
  }
}

class OtpHttp extends SchoolTransport {
  bool bound = false, rejectSms = false, rejectOtp = false, expired = false;
  bool rejectSend = false;
  int submissions = 0;
  final paths = <String>[];
  Map<String, String>? submitted;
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
    expect(uri.origin, 'https://auth.wust.edu.cn');
    expect(method, 'POST');
    expect(followRedirects, false);
    paths.add(uri.path);
    Object result = switch (uri.path.split('/').last) {
      'changeReAuthType.do' => {
        'code': '1',
        'data': {
          'otpIsBind': bound,
          'systemTime': '2026-12-03 13:00:05',
          'userPhone': '13800000000',
        },
      },
      'getDynamicCodeByReAuthOtp.do' => {
        'errCode': rejectSend ? 0 : 1,
        'data': 120,
      },
      'checkDynamicCodeByReAuthOtp.do' => {
        'errCode': rejectSms ? 0 : 1,
        'data': 'synthetic-sign',
      },
      'getOtpToken.do' => {
        'code': '1',
        'data': {
          'otpUrl': 'synthetic-image',
          'systemTime': '2026-12-03 13:00:05',
        },
      },
      'systemTime' => {'systemTime': '2026-12-03 13:00:05'},
      'reAuthSubmit.do' => {
        'code': rejectOtp ? 'reAuth_failed' : 'reAuth_success',
      },
      _ => throw StateError('Unexpected endpoint ${uri.path}'),
    };
    if (uri.path.endsWith('reAuthSubmit.do')) {
      submissions++;
      submitted = form;
    }
    if (expired) result = '<html>login</html>';
    return SchoolResponse(
      status: 200,
      uri: uri,
      bytes: Uint8List.fromList(
        utf8.encode(result is String ? result : jsonEncode(result)),
      ),
    );
  }
}

void main() {
  late OtpPlatform platform;
  late OtpHttp http;
  late SchoolOtpSession session;
  var cancelled = false;
  setUp(() {
    platform = OtpPlatform();
    http = OtpHttp();
    cancelled = false;
    session = SchoolOtpSession(
      http: http,
      platform: platform,
      account: 'synthetic',
      service: Uri.parse(schoolServices['academic']!),
      multifactor: true,
      check: () {
        if (cancelled)
          throw const FoundationException('cancelled', 'cancelled');
      },
      pause: (_) async {},
      observe: (_) async {},
    );
  });
  tearDown(() => http.close());

  test('学校绑定状态与本机令牌分开，首次使用不自动发短信', () async {
    http.bound = true;
    await session.begin();
    expect(session.prompt['hasToken'], false);
    expect(session.prompt['automatic'], false);
    expect(http.paths.any((p) => p.contains('DynamicCode')), false);
  });

  test('首次短信验证、识别二维码、校准时间、通过后才保存令牌', () async {
    await session.begin();
    expect(session.prompt['phone'], '138****0000');
    expect(session.prompt['enrollment'], true);
    await session.sendCode();
    await session.sendCode();
    expect(
      http.paths
          .where((p) => p.endsWith('getDynamicCodeByReAuthOtp.do'))
          .length,
      1,
    );
    await session.enroll('123456');
    expect(platform.values.containsKey('school-otp:synthetic'), false);
    expect(
      int.tryParse(platform.values['school-key-reminder:synthetic']!),
      isNotNull,
    );
    expect(jsonEncode(session.prompt), isNot(contains('secret')));
    expect(jsonEncode(session.prompt), isNot(contains('synthetic-image')));
    await session.submit();
    expect(
      http.submitted?['otpCode'],
      TotpCredential.parse(
        syntheticUri,
      ).codeAt(DateTime.parse('2026-12-03T13:00:05+08:00')),
    );
    expect(http.submitted?['service'], schoolServices['academic']);
    expect(platform.values['school-otp:synthetic'], syntheticUri);
    expect(session.verified, true);
  });
  test('短信申请未成功时不记录提醒时间', () async {
    http.rejectSend = true;
    await session.begin();
    await expectLater(session.sendCode(), throwsA(isA<FoundationException>()));
    expect(platform.values, isEmpty);
    expect(session.sent, false);
  });
  test('提醒时间保存失败不改变短信验证流程', () async {
    platform.failSave = true;
    await session.begin();
    await session.sendCode();
    expect(session.sent, true);
    expect(session.prompt['retryAfter'], inInclusiveRange(118, 120));
  });
  test('短信错误立即停止，不申请令牌也不提交 OTP', () async {
    http.rejectSms = true;
    await session.begin();
    await session.sendCode();
    await expectLater(
      session.enroll('123456'),
      throwsA(
        isA<FoundationException>().having(
          (e) => e.code,
          'code',
          'mfa_sms_rejected',
        ),
      ),
    );
    expect(http.paths.any((p) => p.endsWith('getOtpToken.do')), false);
    expect(http.submissions, 0);
    expect(platform.values.containsKey('school-otp:synthetic'), false);
  });
  test('OTP 错误不保存、不自动重复提交，允许更正后继续', () async {
    http.bound = true;
    http.rejectOtp = true;
    await session.begin();
    await expectLater(
      session.submit(enrollmentUri: syntheticUri),
      throwsA(isA<FoundationException>()),
    );
    expect(platform.values, isEmpty);
    expect(http.submissions, 1);
    expect(session.prompt['automatic'], false);
    http.rejectOtp = false;
    await session.submit();
    expect(http.submissions, 2);
    expect(platform.values['school-otp:synthetic'], syntheticUri);
  });
  test('已绑定令牌跨会话自动验证，不发送短信', () async {
    platform.values['school-otp:synthetic'] = syntheticUri;
    http.bound = true;
    await session.begin();
    expect(session.canSubmitAutomatically, true);
    await session.submit();
    expect(http.submissions, 1);
    expect(http.paths.any((p) => p.contains('DynamicCode')), false);
  });
  test('保存失败可重试保存，不重复消费已通过的 OTP', () async {
    http.bound = true;
    await session.begin();
    platform.failSave = true;
    await expectLater(
      session.submit(enrollmentUri: syntheticUri),
      throwsA(isA<FoundationException>()),
    );
    expect(session.verified, true);
    platform.failSave = false;
    await session.submit();
    expect(http.submissions, 1);
    expect(platform.values['school-otp:synthetic'], syntheticUri);
  });
  test('令牌丢失通过短信重新绑定，通过之前保留旧密钥', () async {
    http.bound = true;
    platform.values['school-otp:synthetic'] = syntheticUri;
    await session.begin();
    await session.sendCode(recover: true);
    expect(session.prompt['enrollment'], true);
    expect(session.canSubmitAutomatically, false);
    expect(platform.values['school-otp:synthetic'], syntheticUri);
    await session.enroll('123456');
    await session.submit();
    expect(http.submissions, 1);
    expect(session.verified, true);
  });
  test('失效挑战和取消均不会继续提交', () async {
    http.expired = true;
    await expectLater(
      session.begin(),
      throwsA(
        isA<FoundationException>().having(
          (e) => e.code,
          'code',
          'mfa_session_expired',
        ),
      ),
    );
    http.expired = false;
    await session.begin();
    cancelled = true;
    await expectLater(
      session.sendCode(),
      throwsA(
        isA<FoundationException>().having((e) => e.code, 'code', 'cancelled'),
      ),
    );
    expect(http.submissions, 0);
  });
  test('挑战解析固定服务，不执行网页脚本', () {
    final service = Uri.parse(schoolServices['academic']!);
    expect(
      SchoolOtpSession.parseMultifactor(
        'var reAuthParams = {"isMultifactor":"true", "service": null\n};',
        service,
      ),
      true,
    );
    expect(
      SchoolOtpSession.parseMultifactor(
        'var reAuthParams = {"isMultifactor":"true", "service":"https://example.org"\n};',
        service,
      ),
      null,
    );
    expect(
      SchoolOtpSession.parseMultifactor(
        'var reAuthParams = {"isMultifactor": evil()\n};',
        service,
      ),
      null,
    );
  });
}
