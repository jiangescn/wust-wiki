import 'dart:convert';

import 'platform.dart';
import 'totp.dart';
import 'transport.dart';
import 'school_key_reminder_time.dart';

class SchoolOtpSession {
  SchoolOtpSession({
    required this.http,
    required this.platform,
    required this.account,
    required this.service,
    required this.multifactor,
    required this.check,
    required this.pause,
    required this.observe,
  });

  final SchoolTransport http;
  final FoundationPlatform platform;
  final String account;
  final Uri service;
  final bool multifactor;
  final void Function() check;
  final Future<void> Function(Duration) pause;
  final Future<void> Function(Map<String, dynamic>) observe;
  static final _base = Uri.parse('https://auth.wust.edu.cn/authserver/');
  bool bound = false, sent = false, verified = false, initialized = false;
  bool _rejected = false;
  bool _recovering = false;
  String phone = '';
  String? _enrollmentUri;
  TotpCredential? _credential;
  DateTime? _serverTime, _sendAgainAt;
  final _clock = Stopwatch();

  Map<String, dynamic> get prompt => {
    'enrollment': !bound || _recovering,
    'hasToken': canSubmitAutomatically,
    'phone': phone,
    'smsSent': sent,
    'automatic': !initialized || canSubmitAutomatically && !_rejected,
    'verified': verified,
    'retryAfter': _sendAgainAt == null
        ? 0
        : _sendAgainAt!.difference(DateTime.now()).inSeconds.clamp(0, 300),
  };
  FoundationException required() =>
      FoundationException('mfa_required', '请完成校外验证', details: prompt);

  static bool? parseMultifactor(String source, Uri service) {
    final match = RegExp(
      r'var\s+reAuthParams\s*=\s*(\{[\s\S]*?\n\s*\})',
    ).firstMatch(source);
    if (match == null) return null;
    try {
      final config = jsonDecode(match.group(1)!);
      if (config is! Map) return null;
      final supplied = config['service'];
      if (supplied != null &&
          supplied != '' &&
          supplied != service.toString()) {
        return null;
      }
      return switch (config['isMultifactor']) {
        true || 'true' => true,
        false || 'false' => false,
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, String> body,
  ) async {
    check();
    final response = await http.send(
      _base.resolve(path),
      method: 'POST',
      form: body,
      headers: {
        'Referer': _base.resolve('reAuthCheck/reAuthLoginView.do').toString(),
        'Origin': _base.origin,
        'X-Requested-With': 'XMLHttpRequest',
      },
      followRedirects: false,
    );
    check();
    if (response.status == 429 || response.status >= 500) {
      throw FoundationException(
        'mfa_unavailable',
        '学校验证服务暂不可用，请稍后重试',
        status: response.status,
        details: prompt,
      );
    }
    if (response.status != 200 || response.bytes.length > 2000000) {
      throw const FoundationException('mfa_session_expired', '验证会话已失效，请重新登录');
    }
    try {
      final value = response.json;
      if (value is Map<String, dynamic>) return value;
    } on FormatException {
      /* HTML login responses are expired challenges. */
    }
    throw const FoundationException('mfa_session_expired', '验证会话已失效，请重新登录');
  }

  Map<String, String> get _context => {
    'service': service.toString(),
    'isMultifactor': multifactor.toString(),
    'reAuthType': '10',
  };

  void _syncTime(Object? value) {
    if (value is! String ||
        !RegExp(r'^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$').hasMatch(value)) {
      throw const FoundationException(
        'otp_clock_unavailable',
        '暂时无法校准验证时间，请重试',
      );
    }
    _serverTime = DateTime.tryParse('${value.replaceFirst(' ', 'T')}+08:00');
    if (_serverTime == null) {
      throw const FoundationException(
        'otp_clock_unavailable',
        '暂时无法校准验证时间，请重试',
      );
    }
    _clock
      ..reset()
      ..start();
  }

  Future<void> begin() async {
    await observe({'stage': 'mfa-options'});
    final result = await _post('reAuthCheck/changeReAuthType.do', _context);
    final data = result['data'];
    if (result['code'].toString() != '1' ||
        data is! Map ||
        data['otpIsBind'] is! bool) {
      throw const FoundationException(
        'interactive_login_required',
        '请使用学校网页完成此次验证',
      );
    }
    bound = data['otpIsBind'];
    final number = data['userPhone'];
    if (number is String && number.length >= 7) {
      phone =
          '${number.substring(0, 3)}****${number.substring(number.length - 4)}';
    }
    _syncTime(data['systemTime']);
    if (bound) {
      final saved = await platform.load('school-otp:$account');
      check();
      if (saved != null) {
        try {
          _credential = _parseCredential(saved);
        } on FormatException {
          await platform.clear('school-otp:$account');
          check();
        }
      }
    } else if (data['otpUrl'] is String &&
        (data['otpUrl'] as String).isNotEmpty) {
      await _readEnrollment(data);
    }
    initialized = true;
  }

  bool get canSubmitAutomatically => _credential != null;

  static TotpCredential _parseCredential(String uri) {
    final credential = TotpCredential.parse(uri);
    if (credential.digits != 6) throw const FormatException('学校令牌需要 6 位动态码');
    return credential;
  }

  Future<void> sendCode({bool recover = false}) async {
    if (recover && !verified) {
      _recovering = true;
      _credential = null;
      _enrollmentUri = null;
    }
    if (bound && !_recovering) throw required();
    if (_sendAgainAt?.isAfter(DateTime.now()) == true) return;
    await observe({'stage': 'mfa-sms-send'});
    final result = await _post('otp/getDynamicCodeByReAuthOtp.do', {
      'showPhoneOrEmail': 'phone',
    });
    if (result['errCode'].toString() != '1') {
      throw FoundationException(
        'mfa_sms_failed',
        '验证码发送失败，请稍后重试',
        details: prompt,
      );
    }
    sent = true;
    final delay = int.tryParse('${result['data']}') ?? 120;
    _sendAgainAt = DateTime.now().add(Duration(seconds: delay.clamp(1, 300)));
    await SchoolKeyReminderTime(platform, account).smsSent(delay);
  }

  Future<void> enroll(String smsCode) async {
    if (bound && !_recovering || !sent) throw required();
    if (!RegExp(r'^\d{4,8}$').hasMatch(smsCode)) {
      throw FoundationException(
        'mfa_sms_rejected',
        '请输入短信验证码',
        details: prompt,
      );
    }
    await observe({'stage': 'mfa-sms-check'});
    final checked = await _post('otp/checkDynamicCodeByReAuthOtp.do', {
      'showPhoneOrEmail': 'phone',
      'checkPhoneCode': smsCode,
    });
    if (checked['errCode'].toString() != '1' ||
        checked['data'] is! String ||
        (checked['data'] as String).isEmpty) {
      throw FoundationException(
        'mfa_sms_rejected',
        '验证码错误或已过期，请重新输入',
        details: prompt,
      );
    }
    await observe({'stage': 'mfa-enrollment'});
    final result = await _post('otp/getOtpToken.do', {
      'otpSign': checked['data'],
    });
    if (result['code'].toString() != '1' || result['data'] is! Map) {
      throw FoundationException(
        'mfa_enrollment_failed',
        '令牌申请失败，请重新获取验证码',
        details: prompt,
      );
    }
    await _readEnrollment(result['data']);
  }

  Future<void> _readEnrollment(Map data) async {
    final image = data['otpUrl'];
    if (image is! String || image.isEmpty || image.length > 1500000) {
      throw const FoundationException('invalid_otp_image', '学校返回的令牌二维码无效');
    }
    final decoded = await platform.invoke('otpQr', {'data': image});
    check();
    final uri = decoded['value'];
    if (uri is! String)
      throw const FoundationException('invalid_otp_image', '未能识别令牌二维码');
    try {
      _credential = _parseCredential(uri);
    } on FormatException {
      throw const FoundationException('invalid_otp_image', '学校返回的令牌格式无效');
    }
    _enrollmentUri = uri;
    _syncTime(data['systemTime']);
  }

  Future<void> submit({String? code, String? enrollmentUri}) async {
    if (verified) return _saveEnrollment();
    if (enrollmentUri != null && enrollmentUri.isNotEmpty) {
      try {
        _credential = _parseCredential(enrollmentUri);
      } on FormatException {
        throw FoundationException('invalid_otp_uri', '令牌格式无效', details: prompt);
      }
      _enrollmentUri = enrollmentUri;
    }
    if (_credential != null &&
        (_enrollmentUri != null || code == null || code.isEmpty)) {
      await observe({'stage': 'mfa-clock'});
      final timeResult = await _post('systemTime', {});
      _syncTime(timeResult['systemTime']);
      var now = _serverTime!.add(_clock.elapsed);
      final remaining = _credential!.nextPeriod(now).difference(now);
      if (remaining < const Duration(seconds: 3)) {
        await observe({'stage': 'mfa-next-code'});
        await pause(remaining + const Duration(milliseconds: 200));
        check();
        now = _serverTime!.add(_clock.elapsed);
      }
      code = _credential!.codeAt(now);
    }
    if (code == null || !RegExp(r'^\d{6}$').hasMatch(code)) throw required();
    await observe({'stage': 'mfa'});
    final result = await _post('reAuthCheck/reAuthSubmit.do', {
      ..._context,
      'otpCode': code,
    });
    if (result['code'] != 'reAuth_success') {
      _rejected = true;
      throw FoundationException(
        'mfa_rejected',
        '动态码未通过，请重试或更新令牌',
        details: prompt,
      );
    }
    verified = true;
    _rejected = false;
    bound = true;
    await _saveEnrollment();
  }

  Future<void> _saveEnrollment() async {
    if (_enrollmentUri == null) return;
    await observe({'stage': 'mfa-save'});
    await platform.save('school-otp:$account', _enrollmentUri!);
    check();
    _enrollmentUri = null;
  }
}
