import '../json_types.dart';
import 'session.dart';
import 'timetable_source.dart';

/// A login may also restore a timetable. The revision suppresses a duplicate fetch.
abstract interface class ScheduleSyncSource implements SchoolSession {
  Json? get schedule;
  int get scheduleRevision;
  Future<Json> academicResult(String resource, {String? scheduleTerm});
}

abstract interface class WeekSource
    implements ScheduleSyncSource, TimetableSource {
  DateTime? courseWeekStart(int week);
  Future<void> saveCampus(String value);
  Future<void> clearSchedule();
}

abstract interface class GradesSource implements ScheduleSyncSource {
  String get courseTerm;
  List<Json>? get gradeCourses;
}
