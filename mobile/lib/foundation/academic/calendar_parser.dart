import 'package:html/parser.dart' as html;

import 'dom.dart';

DateTime parseAcademicDate(String source) {
  final match = RegExp(r'^(\d{4})(\d{2})(\d{2})$').firstMatch(source);
  if (match == null) academicFail('日期必须为 yyyyMMdd', 'invalid_date');
  final y = int.parse(match[1]!),
      m = int.parse(match[2]!),
      d = int.parse(match[3]!);
  final date = DateTime.utc(y, m, d);
  if (y < 1 || date.year != y || date.month != m || date.day != d)
    academicFail('无效日期', 'invalid_date');
  return date;
}

String academicDateString(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}${date.month.toString().padLeft(2, '0')}${date.day.toString().padLeft(2, '0')}';

AcademicJson parseAcademicCalendar(
  String source, {
  required DateTime referenceDate,
}) {
  final document = html.parse(source);
  final labels = document
      .querySelectorAll('#li_showWeek')
      .map((e) => e.innerHtml)
      .toList();
  final pattern = RegExp(
    r'''(?:\$|jQuery)\(\s*["']#li_showWeek["']\s*\)\s*\.html\(\s*(?:"((?:\\.|[^"\\])*)"|'((?:\\.|[^'\\])*)')\s*\)''',
  );
  for (final script in document.querySelectorAll('script')) {
    for (final match in pattern.allMatches(script.text)) {
      labels.add(
        (match[1] ?? match[2]!)
            .replaceAll(r'\/', '/')
            .replaceAll(r'\"', '"')
            .replaceAll(r"\'", "'"),
      );
    }
  }
  int? week, total;
  for (final label in labels) {
    for (final m in RegExp(
      r'第\s*(\d+)\s*周\s*/\s*(\d+)\s*周',
    ).allMatches(academicText(html.parseFragment(label)))) {
      final w = int.tryParse(m[1]!), t = int.tryParse(m[2]!);
      if (w == null ||
          t == null ||
          w < 1 ||
          t < w ||
          t > 4096 ||
          (week != null && (week != w || total != t)))
        academicFail('教学周无效或存在冲突', 'invalid_teaching_week');
      week = w;
      total = t;
    }
  }
  if (week == null || total == null) academicFail('未找到教学周标签');
  final day = DateTime.utc(
    referenceDate.year,
    referenceDate.month,
    referenceDate.day,
  );
  final monday = day.subtract(Duration(days: day.weekday - 1 + (week - 1) * 7));
  final sunday = monday.add(Duration(days: total * 7 - 1));
  if (monday.year < 1 || sunday.year > 9999) {
    academicFail('教学周日期越界', 'invalid_date');
  }
  return {
    'rows': [
      academicRow('教学信息', {
        '当前教学周': '第 $week 周',
        '总周数': '$total',
        '学期起点': academicDateString(monday),
        '学期终点': academicDateString(sunday),
      }),
      for (var i = 1; i <= total; i++)
        academicRow('第 $i 周', {
          '教学周': '第 $i 周',
          '开始': academicDateString(monday.add(Duration(days: (i - 1) * 7))),
          '结束': academicDateString(monday.add(Duration(days: i * 7 - 1))),
        }),
    ],
  };
}
