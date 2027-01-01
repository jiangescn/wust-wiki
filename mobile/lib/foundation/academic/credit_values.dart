import 'dom.dart' show academicFail;

// Decimal arithmetic is performed with scaled BigInt, preserving Swift Decimal's
// exact subtraction and the distinction between absent values and zero.
String? creditValue(String? value) {
  if (value == null || value.isEmpty) return null;
  if (value.length > 38 || !RegExp(r'^\d+(?:\.\d+)?$').hasMatch(value))
    academicFail('学分数值无效', 'invalid_number');
  return value;
}

String remainingCredits(String? required, String? earned) {
  if (required == null || earned == null) return '未提供';
  final scale = [required, earned]
      .map((s) => s.contains('.') ? s.split('.').last.length : 0)
      .reduce((a, b) => a > b ? a : b);
  BigInt scaled(String value) {
    final p = value.split('.');
    return BigInt.parse(
      p.first + (p.length == 1 ? '' : p.last).padRight(scale, '0'),
    );
  }

  final diff = scaled(required) - scaled(earned);
  final raw = (diff < BigInt.zero ? BigInt.zero : diff).toString().padLeft(
    scale + 1,
    '0',
  );
  if (scale == 0) return raw;
  return '${raw.substring(0, raw.length - scale)}.${raw.substring(raw.length - scale)}'
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}
