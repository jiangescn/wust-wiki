import '../json_types.dart';

final _termFormat = RegExp(r'^(\d{4})-(\d{4})-[12]$');
String validScheduleTerm(Object? value) {
  if (value is! String) return '';
  final match = _termFormat.firstMatch(value);
  if (match == null || int.parse(match[2]!) != int.parse(match[1]!) + 1)
    return '';
  return value;
}

String scheduleTermOf(Json schedule) =>
    validScheduleTerm('${schedule['schoolYear']}-${schedule['semester']}');

String scheduleTermLabel(String term) =>
    '${term.substring(0, 9)} 学年 第${term.endsWith('-1') ? '一' : '二'}学期';

Set<String> availableScheduleTerms(Json? schedule) {
  final listed = schedule?['schoolTerms'];
  if (listed is List) {
    return listed
        .map(validScheduleTerm)
        .where((term) => term.isNotEmpty)
        .toSet();
  }
  final controls = schedule?['controls'];
  if (controls is! List) return {};
  return {
    for (final control in controls.whereType<Json>())
      if (control['key'] == 'termID' && control['options'] is List)
        for (final option in (control['options'] as List).whereType<Json>())
          if (validScheduleTerm(option['value']) case final term
              when term.isNotEmpty)
            term,
  };
}
