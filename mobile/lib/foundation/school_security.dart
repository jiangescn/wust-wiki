import 'dart:math';
import 'transport.dart';

const schoolKeyAgent = 'WustWiki SchoolKey';
final schoolKeyCenter = Uri.https(
  'auth.wust.edu.cn',
  '/personalInfo/personCenter/index.html',
);

abstract class SchoolSecurityEnrollment {
  SchoolSecurityEnrollment(this.http, this.check, {this.onSmsSent});
  final SchoolTransport http;
  final void Function() check;
  final Future<void> Function(int seconds)? onSmsSent;
  bool prepared = false, verified = false;
  bool get needsOtpSign => false;
  String otpSign = '';
  Future<Map<String, dynamic>> run(String operation);
  String? goal;
  Map<String, dynamic>? prompt;
  int _lastSent = 0;

  Future<Map<String, dynamic>> json(
    String path, {
    Map<String, dynamic> fields = const {},
    bool get = false,
    bool requireSuccess = true,
  }) async {
    check();
    final uri = Uri.https(
      'auth.wust.edu.cn',
      '/personalInfo$path',
      get && fields.isNotEmpty
          ? fields.map((key, value) => MapEntry(key, value.toString()))
          : null,
    );
    final cookies = http.cookies.export();
    String? cookie(String name) {
      for (final value in cookies) {
        final item = SessionCookie.fromJson(value);
        if (item != null && item.name == name && item.matches(uri))
          return item.value;
      }
      return null;
    }

    final response = await http.send(
      uri,
      method: get ? 'GET' : 'POST',
      jsonBody: get
          ? null
          : {...fields, 'n': Random.secure().nextDouble().toString()},
      headers: {
        'User-Agent': schoolKeyAgent,
        'Referer': schoolKeyCenter.toString(),
        'X-Requested-With': 'XMLHttpRequest',
        'Accept': 'application/json',
        if (!get) 'Origin': schoolKeyCenter.origin,
        if (cookie('REFERERCE_TOKEN') case final value?) 'refererToken': value,
        if (cookie('XSRF-TOKEN') case final value?)
          'X-XSRF-TOKEN': Uri.decodeComponent(value),
      },
      followRedirects: false,
    );
    check();
    if (response.status != 200 ||
        response.uri != uri ||
        response.bytes.length > 8000000) {
      throw const FoundationException(
        'passkey_session_expired',
        '学校验证会话失效，请重新打开',
      );
    }
    final data = response.json;
    if (data is! Map<String, dynamic> || data['code'] == null) {
      throw const FoundationException('passkey_response', '学校密钥响应发生变化');
    }
    if (requireSuccess && data['code'].toString() != '0') {
      throw FoundationException(
        'passkey_verification_failed',
        '学校验证未通过，请检查验证码后重试',
        details: {'schoolCode': data['code'].toString(), 'endpoint': path},
      );
    }
    return data;
  }

  Future<void> prepare() async {
    if (prepared) return;
    final fingerprintUrl = Uri.https(
      'auth.wust.edu.cn',
      '/authserver/bfp/info',
    );
    final hasFingerprint = http.cookies.export().any((value) {
      final cookie = SessionCookie.fromJson(value);
      return cookie != null &&
          cookie.name == 'MULTIFACTOR_BROWSER_FINGERPRINT' &&
          cookie.value.isNotEmpty &&
          cookie.matches(fingerprintUrl);
    });
    if (!hasFingerprint) {
      await http.send(
        fingerprintUrl.replace(
          queryParameters: {
            'bfp': List.generate(
              32,
              (_) => Random.secure().nextInt(16).toRadixString(16),
            ).join(),
          },
        ),
        headers: {
          'User-Agent': schoolKeyAgent,
          'X-Requested-With': 'XMLHttpRequest',
        },
      );
      check();
    }
    final page = await http.send(
      schoolKeyCenter,
      headers: {'User-Agent': schoolKeyAgent},
    );
    check();
    if (page.status != 200 || page.uri.path != schoolKeyCenter.path) {
      throw const FoundationException('passkey_session_expired', '请先完成学校登录');
    }
    await json('/common/getUserConf');
    prepared = true;
  }

  Future<bool> verifyIdentity() async {
    if (!verified) {
      final necessity = await json(
        '/common/isUserRecheckNecessary',
        get: true,
        fields: needsOtpSign ? {'needOtpSign': true} : const {},
        requireSuccess: false,
      );
      if (necessity['code'].toString() == '2106010002') {
        final methods = (await json('/common/recheckApproach'))['datas'];
        if (methods is! Map || methods['approachName'] is! String) {
          throw const FoundationException('passkey_response', '学校验证方式发生变化');
        }
        final offered = (methods['approachName'] as String)
            .split(',')
            .map((e) => e.trim())
            .toList();
        prompt = {
          'state': 'verification',
          'methods': offered.where({'phone', 'email', 'otp'}.contains).toList(),
        };
        return false;
      }
      if (necessity['code'].toString() != '0') {
        throw const FoundationException(
          'passkey_session_expired',
          '请重新登录后登记密钥',
        );
      }
      otpSign = necessity['datas'] is Map
          ? (necessity['datas']['sign'] as String? ?? '')
          : '';
      verified = true;
    }
    return true;
  }

  Future<Map<String, dynamic>> sendCode(String method) async {
    if (prompt == null ||
        !(prompt!['methods'] as List).contains(method) ||
        !{'phone', 'email'}.contains(method)) {
      throw const FoundationException('invalid_input', '请选择学校提供的验证方式');
    }
    final remaining = _lastSent - DateTime.now().millisecondsSinceEpoch;
    if (remaining > 0)
      return {...prompt!, 'retryAfter': (remaining / 1000).ceil()};
    final sign = (await json(
      '/common/getSign',
      fields: {'type': method == 'phone' ? '1' : '2'},
    ))['datas'];
    if (sign is! String || sign.isEmpty)
      throw const FoundationException('passkey_response', '学校验证码请求无效');
    final sent = await json(
      method == 'phone'
          ? '/common/sendReAuthPhoneDynamicCode'
          : '/common/sendReauthEmailCode',
      fields: {'sign': sign},
    );
    final seconds = int.tryParse(sent['datas'].toString()) ?? 60;
    _lastSent =
        DateTime.now().millisecondsSinceEpoch + seconds.clamp(1, 300) * 1000;
    if (method == 'phone') await onSmsSent?.call(seconds);
    return {...prompt!, 'retryAfter': seconds.clamp(1, 300)};
  }

  Future<Map<String, dynamic>> verify(String method, String code) async {
    if (verified) return run(goal!);
    if (prompt == null ||
        !(prompt!['methods'] as List).contains(method) ||
        code.trim().isEmpty ||
        code.length > 128) {
      throw const FoundationException('invalid_input', '请填写验证码');
    }
    final result = await json(
      '/common/recheckUserInfo',
      fields: {'reauthType': method, 'captcha': code.trim()},
    );
    otpSign = result['datas'] is Map
        ? (result['datas']['sign'] as String? ?? '')
        : '';
    verified = true;
    prompt = null;
    return run(goal!);
  }
}
