import 'dart:convert';

import '../personal_schedule.dart';
import 'models.dart';

/// Owns the device's personal courses. School lessons expire independently.
class PersonalTimetable {
  PersonalTimetable(this._load, this._save, this._changed);

  final Future<String?> Function() _load;
  final Future<void> Function(String) _save;
  final void Function() _changed;
  List<PersonalCourse> _personalCourses = [];
  Map<String, DateTime> _termMondays = {};
  String? _lastScheduleTerm;
  bool _writingPersonalCourses = false;

  String get courseTerm {
    if (_lastScheduleTerm case final term?) return term;
    final today = chinaDay();
    final startYear = today.month >= 8 ? today.year : today.year - 1;
    final semester = today.month >= 8 || today.month == 1 ? 1 : 2;
    return '$startYear-${startYear + 1}-$semester';
  }

  DateTime? get courseTermMonday => mondayFor(courseTerm);

  DateTime? mondayFor(String term) =>
      _termMondays[term] ?? (term == '2026-2027-1' ? autumnStart : null);

  DateTime? courseWeekStart(int week) =>
      courseTermMonday?.add(Duration(days: (week - 1) * 7));

  int? courseWeekOn(DateTime date) {
    final monday = courseTermMonday;
    return monday == null ? null : weekAt(monday, date);
  }

  List<Lesson> lessonsFor(String courseOwner, {String? term}) => [
    for (final course in _personalCourses)
      if (course.term == (term ?? courseTerm) &&
          (course.owner.isEmpty || course.owner == courseOwner))
        ...course.lessons(mondayFor(course.term)),
  ];

  Future<void> restore() async {
    try {
      final saved = await _load();
      if (saved == null) return;
      final data = jsonDecode(saved);
      if (data is! Json) return;
      if (data['courses'] case final List courses) {
        _personalCourses = courses
            .whereType<Json>()
            .map(PersonalCourse.read)
            .nonNulls
            .toList();
      }
      if (data['mondays'] case final Json mondays) {
        for (final entry in mondays.entries) {
          final day = DateTime.tryParse(entry.value.toString());
          if (day != null && day.weekday == DateTime.monday) {
            _termMondays[entry.key] = calendarDate(day);
          }
        }
      }
    } on Exception {
      return;
    }
  }

  Future<void> savePersonalCourse(
    PersonalCourse course, {
    required DateTime monday,
    required String courseOwner,
  }) async {
    if (_writingPersonalCourses ||
        course.term != courseTerm ||
        (course.owner.isNotEmpty && course.owner != courseOwner)) {
      throw const FormatException('课表已切换，请重新打开课程。');
    }
    final next = [..._personalCourses];
    final existing = next.indexWhere(
      (item) =>
          item.id == course.id &&
          item.term == course.term &&
          item.owner == course.owner,
    );
    if (existing >= 0) next.removeAt(existing);
    if (course.times.isNotEmpty) {
      next.insert(existing < 0 ? next.length : existing, course);
    }
    final mondays = {..._termMondays, course.term: monday};
    _writingPersonalCourses = true;
    try {
      await _save(
        jsonEncode({
          'version': 1,
          'courses': next.map((item) => item.toJson()).toList(),
          'mondays': mondays.map((term, day) => MapEntry(term, dateLabel(day))),
        }),
      );
      _personalCourses = next;
      _termMondays = mondays;
      _changed();
    } finally {
      _writingPersonalCourses = false;
    }
  }

  void forgetTerm() => _lastScheduleTerm = null;

  void useTerm(Json data) {
    final year = data['schoolYear']?.toString() ?? '';
    final semester = data['semester']?.toString();
    if (RegExp(r'^\d{4}-\d{4}$').hasMatch(year)) {
      _lastScheduleTerm = '$year-${semester == '2' ? '2' : '1'}';
    } else if (knownTerm(data)) {
      _lastScheduleTerm = '2026-2027-1';
    }
  }
}
