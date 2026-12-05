import 'platform.dart';
import 'school_security.dart';
import 'totp.dart';
import 'transport.dart';
import 'school_key_reminder_time.dart';

class SchoolOtpEnrollment extends SchoolSecurityEnrollment {
  SchoolOtpEnrollment(
    this.platform,
    this.account,
    SchoolTransport http,
    void Function() check,
    this.pause,
    this.observe,
  ) : super(
        http,
        check,
        onSmsSent: SchoolKeyReminderTime(platform, account).smsSent,
      );

  final FoundationPlatform platform;
  final String account;
  final Future<void> Function(Duration) pause;
  final Future<void> Function(Map<String, dynamic>) observe;
  String? _uri;
  TotpCredential? _credential;
  DateTime? _serverTime;
  final _elapsed = Stopwatch();

  @override
  bool get needsOtpSign => true;

  static Future<bool> isSaved(
    FoundationPlatform platform,
    String account,
  ) async {
    final saved = await platform.load('school-otp:$account');
    if (saved == null) return false;
    try {
      if (TotpCredential.parse(saved).digits == 6) return true;
    } on FormatException {
      // Re-enroll an unreadable local token through the school verification flow.
    }
    await platform.clear('school-otp:$account');
    return false;
  }

  @override
  Future<Map<String, dynamic>> run(String operation) async {
    goal = operation;
    if (await isSaved(platform, account))
      return {'state': 'bound', 'registered': true};
    await observe({'stage': 'otp-setup'});
    await prepare();
    if (!await verifyIdentity()) return {'setup': true, ...prompt!};
    if (_credential == null) {
      await observe({'stage': 'mfa-enrollment'});
      final result = await json(
        '/otpToken/getOtpInfo',
        fields: {'sign': otpSign},
      );
      final data = result['data'];
      if (data is! Map ||
          data['base64OptUrl'] is! String ||
          data['date'] is! String) {
        throw const FoundationException(
          'otp_enrollment_failed',
          '学校暂未签发安全令牌，请重试',
        );
      }
      final date = data['date'] as String;
      if (!RegExp(r'^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$').hasMatch(date)) {
        throw const FoundationException(
          'otp_clock_unavailable',
          '暂时无法校准验证时间，请重试',
        );
      }
      _serverTime = DateTime.parse('${date.replaceFirst(' ', 'T')}+08:00');
      _elapsed
        ..reset()
        ..start();
      final image = data['base64OptUrl'] as String;
      if (image.isEmpty || image.length > 1500000) {
        throw const FoundationException('invalid_otp_image', '学校返回的令牌二维码无效');
      }
      final qr = await platform.invoke('otpQr', {'data': image});
      check();
      final uri = qr['value'];
      if (uri is! String)
        throw const FoundationException('invalid_otp_image', '未能识别令牌二维码');
      try {
        final credential = TotpCredential.parse(uri);
        if (credential.digits != 6) throw const FormatException();
        _credential = credential;
        _uri = uri;
      } on FormatException {
        throw const FoundationException('invalid_otp_image', '学校返回的令牌格式无效');
      }
    }
    var now = _serverTime!.add(_elapsed.elapsed);
    final remaining = _credential!.nextPeriod(now).difference(now);
    if (remaining < const Duration(seconds: 3)) {
      await observe({'stage': 'mfa-next-code'});
      await pause(remaining + const Duration(milliseconds: 200));
      check();
      now = _serverTime!.add(_elapsed.elapsed);
    }
    await observe({'stage': 'mfa-enrollment'});
    await json(
      '/otpToken/bindOtp',
      fields: {'dynamicCode': _credential!.codeAt(now)},
    );
    await observe({'stage': 'mfa-save'});
    await platform.save('school-otp:$account', _uri!);
    check();
    return {'state': 'bound', 'registered': true};
  }
}
