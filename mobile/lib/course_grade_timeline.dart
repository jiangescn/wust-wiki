import 'academic.dart' show Json;
import 'course_grade_stats_service.dart';

typedef PersonalCourseScore = ({String score, String attempt});

class CourseGradeRow {
  const CourseGradeRow(
    this.courseName,
    this.teacherName, {
    this.scores = const [],
  });

  final String courseName, teacherName;
  final List<PersonalCourseScore> scores;

  CourseGradeTarget? get target => teacherName.isEmpty
      ? null
      : (courseName: courseName, teacherName: teacherName);
}

String _text(Object? value) => value is String ? value.trim() : '';
final _termFormat = RegExp(r'^(\d{4})-(\d{4})-[12]$');
final _missingScore = RegExp(r'^(?:[-—–－]+|暂无成绩|无成绩|未录入|未公布|未出分|无考试|未考试)$');
final _extraAttempt = RegExp(r'补考|重修|重考|缓考');
final _teacherSeparator = RegExp(r'[、,，;；\n]');
final _spaces = RegExp(r'\s+');

String courseGradeTerm(Object? value) {
  if (value is! String) return '';
  final match = _termFormat.firstMatch(value);
  if (match == null || int.parse(match[2]!) != int.parse(match[1]!) + 1)
    return '';
  return value;
}

String courseGradeScheduleTerm(Json schedule) =>
    courseGradeTerm('${schedule['schoolYear']}-${schedule['semester']}');

String courseGradeTermLabel(String term) =>
    '${term.substring(0, 9)} 学年 第${term.endsWith('-1') ? '一' : '二'}学期';

Set<String> courseGradeScheduleTerms(Json? schedule) {
  final listed = schedule?['schoolTerms'];
  if (listed is List) {
    return listed.map(courseGradeTerm).where((term) => term.isNotEmpty).toSet();
  }
  final controls = schedule?['controls'];
  if (controls is! List) return {};
  return {
    for (final control in controls.whereType<Json>())
      if (control['key'] == 'termID' && control['options'] is List)
        for (final option in (control['options'] as List).whereType<Json>())
          if (courseGradeTerm(option['value']) case final term
              when term.isNotEmpty)
            term,
  };
}

String _courseKey(String value) => String.fromCharCodes(
  value.runes.map(
    (code) => code >= 0xff01 && code <= 0xff5e ? code - 0xfee0 : code,
  ),
).replaceAll(_spaces, '');

Map<String, List<CourseGradeRow>> courseGradeTimeline(
  List<Json> grades,
  Map<String, List<Json>> schedule,
) {
  final gradesByTerm = <String, List<Json>>{};
  for (final grade in grades) {
    if (_text(grade['name']).isEmpty) continue;
    (gradesByTerm[courseGradeTerm(grade['term'])] ??= []).add(grade);
  }
  final terms = {...gradesByTerm.keys, ...schedule.keys}.toList()
    ..sort((left, right) => right.compareTo(left));
  return {
    for (final term in terms)
      if (_semesterRows(gradesByTerm[term] ?? [], schedule[term] ?? [])
          case final rows when rows.isNotEmpty)
        term: rows,
  };
}

List<CourseGradeRow> _semesterRows(List<Json> grades, List<Json> lessons) {
  final transcripts = <String, Map<(String, String), CourseGradeRow>>{};
  for (final grade in grades) {
    final name = _text(grade['name']);
    final identities = transcripts[_courseKey(name)] ??= {};
    final identity = (_text(grade['code']), _text(grade['group']));
    final scores = (identities[identity] ??= CourseGradeRow(
      name,
      '',
      scores: [],
    )).scores;
    final value = _text(grade['score']);
    final attempt = _text(grade['attempt']);
    scores.add((
      score: value.isEmpty || _missingScore.hasMatch(value) ? '--' : value,
      attempt: _extraAttempt.hasMatch(attempt) ? attempt : '',
    ));
  }

  final titles = <String, String>{};
  final teachers = <String, Set<String>>{};
  final classes = <String, Set<String>>{};
  final codes = <String, Set<String>>{};
  for (final lesson in lessons) {
    final title = _text(lesson['name']);
    if (title.isEmpty) continue;
    final key = _courseKey(title);
    titles.putIfAbsent(key, () => title);
    (teachers[key] ??= {}).addAll(
      _text(lesson['teacher'])
          .split(_teacherSeparator)
          .map((name) => name.trim())
          .where((name) => name.isNotEmpty),
    );
    final group = _text(lesson['teachingClass']);
    final classKey = _courseKey(group.isEmpty ? _text(lesson['group']) : group);
    if (classKey.isNotEmpty) (classes[key] ??= {}).add(classKey);
    final code = _text(lesson['code']);
    if (code.isNotEmpty) (codes[key] ??= {}).add(code);
  }

  final rows = <CourseGradeRow>[];
  for (final entry in titles.entries) {
    final key = entry.key;
    final identities = transcripts[key];
    final classCodes = codes[key] ?? const <String>{};
    final gradeCode = identities?.length == 1 ? identities!.keys.single.$1 : '';
    final sameCourse =
        gradeCode.isEmpty ||
        classCodes.isEmpty ||
        classCodes.contains(gradeCode);
    final scores =
        sameCourse &&
            identities?.length == 1 &&
            (classes[key]?.length ?? 0) <= 1 &&
            classCodes.length <= 1
        ? transcripts.remove(key)!.values.single.scores
        : const <PersonalCourseScore>[];
    for (final teacher in teachers[key]!.isEmpty ? [''] : teachers[key]!) {
      rows.add(CourseGradeRow(entry.value, teacher, scores: scores));
    }
  }
  // Keep the original grade rows when a timetable course cannot be identified.
  for (final records in transcripts.values) {
    rows.addAll(records.values);
  }
  return rows;
}
