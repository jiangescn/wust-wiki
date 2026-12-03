import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// RFC 6238. The enrollment URI and secret must stay out of logs and UI state.
class TotpCredential {
  TotpCredential._(this._key, this.algorithm, this.digits, this.period);

  final Uint8List _key;
  final String algorithm;
  final int digits;
  final int period;

  factory TotpCredential.parse(String source) {
    try {
      return _parse(source);
    } on FormatException {
      throw const FormatException('无效的 OTP 令牌');
    }
  }

  static TotpCredential _parse(String source) {
    const invalid = FormatException('无效的 OTP 令牌');
    if (source.length > 4096) throw invalid;
    final uri = Uri.tryParse(source);
    if (uri == null ||
        uri.scheme != 'otpauth' ||
        uri.authority != 'totp' ||
        uri.path.length <= 1 ||
        uri.fragment.isNotEmpty ||
        uri.queryParametersAll.values.any((v) => v.length != 1)) {
      throw invalid;
    }
    final values = uri.queryParameters;
    final algorithm = (values['algorithm'] ?? 'SHA1').toUpperCase();
    final digits = int.tryParse(values['digits'] ?? '6');
    final period = int.tryParse(values['period'] ?? '30');
    if (!{'SHA1', 'SHA256', 'SHA512'}.contains(algorithm) ||
        digits == null ||
        digits < 6 ||
        digits > 8 ||
        period == null ||
        period < 1 ||
        period > 86400) {
      throw invalid;
    }
    final secret = (values['secret'] ?? '').toUpperCase();
    if (!RegExp(r'^[A-Z2-7]+={0,6}$').hasMatch(secret)) throw invalid;
    final unpadded = secret.replaceFirst(RegExp(r'=+$'), '');
    if (!{0, 2, 4, 5, 7}.contains(unpadded.length % 8) ||
        (secret.contains('=') && secret.length % 8 != 0))
      throw invalid;
    var bits = 0, buffer = 0;
    final bytes = <int>[];
    for (final unit in unpadded.codeUnits) {
      final value = unit >= 65 && unit <= 90 ? unit - 65 : unit - 24;
      buffer = (buffer << 5) | value;
      bits += 5;
      if (bits >= 8) {
        bits -= 8;
        bytes.add((buffer >> bits) & 255);
        buffer &= (1 << bits) - 1;
      }
    }
    if (bytes.isEmpty || buffer != 0) throw invalid;
    return TotpCredential._(
      Uint8List.fromList(bytes),
      algorithm,
      digits,
      period,
    );
  }

  String codeAt(DateTime time) {
    final seconds = time.millisecondsSinceEpoch ~/ 1000;
    if (seconds < 0) throw ArgumentError('OTP 时间无效');
    final counter = ByteData(8)..setUint64(0, seconds ~/ period);
    final hash = switch (algorithm) {
      'SHA256' => sha256,
      'SHA512' => sha512,
      _ => sha1,
    };
    final digest = Hmac(hash, _key).convert(counter.buffer.asUint8List()).bytes;
    final offset = digest.last & 15;
    final value =
        ((digest[offset] & 127) << 24) |
        (digest[offset + 1] << 16) |
        (digest[offset + 2] << 8) |
        digest[offset + 3];
    final modulus = switch (digits) {
      8 => 100000000,
      7 => 10000000,
      _ => 1000000,
    };
    return (value % modulus).toString().padLeft(digits, '0');
  }

  DateTime nextPeriod(DateTime time) => DateTime.fromMillisecondsSinceEpoch(
    (time.millisecondsSinceEpoch ~/ (period * 1000) + 1) * period * 1000,
    isUtc: true,
  );

  @override
  String toString() => 'TotpCredential($algorithm, $digits digits, ${period}s)';
}
