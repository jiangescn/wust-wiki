import 'dart:convert';

class CampusParseException implements Exception {
  const CampusParseException(this.code, this.message);
  final String code;
  final String message;
}

Never campusFail(String code, String message) =>
    throw CampusParseException(code, message);

Map<String, dynamic> campusMap(Object? value) {
  if (value is! Map || value.keys.any((key) => key is! String)) {
    campusFail('invalid_response', '服务返回的数据结构无法识别。');
  }
  return Map<String, dynamic>.from(value);
}

List<Map<String, dynamic>> campusRecords(Object? value) {
  if (value is! List) campusFail('invalid_response', '服务没有返回列表。');
  return value.map(campusMap).toList();
}

int campusInt(Object? value) {
  if (value is double && value.isFinite) {
    final integer = value.toInt();
    if (integer.toDouble() == value) return integer;
  }
  final result = value is int ? value : int.tryParse('$value');
  if (result == null) campusFail('invalid_response', '服务返回的整数无效。');
  return result;
}

String campusID(Object? value) {
  if ((value is String && value.isNotEmpty) || value is int) return '$value';
  campusFail('invalid_response', '服务没有返回有效标识。');
}

String campusDisplay(Object? value) => value == null
    ? '未提供'
    : value is Map || value is List
    ? jsonEncode(value)
    : '$value';

List<Map<String, String>> campusFields(Map<String, dynamic> value) => value
    .entries
    .map((e) => {'name': e.key, 'value': campusDisplay(e.value)})
    .toList();

bool campusURLHasUserInfo(String value) => RegExp(
  r'^(?:[a-z][a-z0-9+.-]*:)?//[^/?#]*@',
  caseSensitive: false,
).hasMatch(value.trim());

String? campusDate(String text, {bool exact = false}) {
  if (exact && !RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$').hasMatch(text))
    return null;
  final match = RegExp(
    r'(?<![0-9])([0-9]{4})\s*[-年/.]\s*([0-9]{1,2})\s*[-月/.]\s*([0-9]{1,2})(?:日)?(?![0-9])',
  ).firstMatch(text);
  if (match == null) return null;
  final year = int.parse(match[1]!);
  final month = int.parse(match[2]!);
  final day = int.parse(match[3]!);
  final date = DateTime.utc(year, month, day);
  if (year < 1 || date.year != year || date.month != month || date.day != day)
    return null;
  return '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
}
