import 'dart:math' as math;

import 'data.dart';

num secondClassNumber(Object? value) {
  if (value is String && !RegExp(r'^[0-9]+(?:\.[0-9]+)?$').hasMatch(value))
    campusFail('invalid_response', '第二课堂学分格式无效。');
  final number = value is num
      ? value
      : (value is String ? num.tryParse(value) : null);
  if (number == null || !number.isFinite || number < 0)
    campusFail('invalid_response', '第二课堂学分格式无效。');
  return number;
}

num _secondClassRemaining(num required, num earned) {
  (BigInt, int) parts(num number) {
    if (number == 0) return (BigInt.zero, 0);
    final match = RegExp(r'^([0-9]+)(?:\.([0-9]+))?(?:e([+-]?[0-9]+))?$')
        .firstMatch('$number')!;
    final fraction = match[2] ?? '';
    return (
      BigInt.parse('${match[1]}$fraction'),
      fraction.length - int.parse(match[3] ?? '0'),
    );
  }

  final a = parts(required), b = parts(earned);
  final scale = math.max(0, math.max(a.$2, b.$2));
  final difference =
      a.$1 * BigInt.from(10).pow(scale - a.$2) -
      b.$1 * BigInt.from(10).pow(scale - b.$2);
  if (difference <= BigInt.zero) return 0;
  if (scale == 0) return num.parse('$difference');
  final digits = '$difference'.padLeft(scale + 1, '0');
  return num.parse(
    '${digits.substring(0, digits.length - scale)}.${digits.substring(digits.length - scale)}',
  );
}

Map<String, dynamic> secondClassPayload(Object? value) {
  final root = campusMap(value);
  if (!(root['code'] is int || root['code'] is String))
    campusFail('invalid_response', '第二课堂业务码无效。');
  final code = '${root['code']}';
  if (code != '0')
    campusFail('second_class_rejected_$code', '第二课堂拒绝请求（业务码 $code）。');
  return campusMap(root['data']);
}

Map<String, dynamic> parseSecondClass(Object? grades, Object? summary) {
  final g = secondClassPayload(grades), s = secondClassPayload(summary);
  final categories = <Map<String, dynamic>>[];
  for (final entry in campusRecords(g['cj'])) {
    final numbers = {
      for (final key in ['XF', 'YXXF', 'BXXF', 'XXXF', 'bxyxxf', 'xxyxxfR'])
        key: secondClassNumber(entry[key]),
    };
    if (entry['MKDM'] is! String || entry['NR'] is! String)
      campusFail('invalid_response', '第二课堂类别无效。');
    final requirements = <Map<String, dynamic>>[];
    for (final pair in [
      ('required', 'BXXF', 'bxyxxf'),
      ('elective', 'XXXF', 'xxyxxfR'),
    ]) {
      final required = numbers[pair.$2]!, earned = numbers[pair.$3]!;
      if (required > 0)
        requirements.add({
          'kind': pair.$1,
          'requiredCredits': required,
          'earnedCredits': earned,
          'remainingCredits': _secondClassRemaining(required, earned),
          'isCompleted': earned >= required,
        });
    }
    if (requirements.isNotEmpty)
      categories.add({
        'id': entry['MKDM'],
        'name': entry['NR'],
        'requiredCredits': numbers['XF'],
        'earnedCredits': numbers['YXXF'],
        'requirements': requirements,
      });
  }
  if (s['PJ'] is! String) campusFail('invalid_response', '第二课堂评价无效。');
  return {
    'categories': categories,
    'earnedCredits': secondClassNumber(s['ZXF']),
    'evaluation': s['PJ'],
  };
}
