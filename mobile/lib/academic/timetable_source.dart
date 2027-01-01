import '../home_layout.dart';
import '../personal_schedule.dart';
import 'models.dart';

/// The editor has no reason to access saved credentials or unrelated results.
abstract interface class CourseEditorSource {
  String get campus;
  String get courseTerm;
  String get courseOwner;
  DateTime? get courseTermMonday;
  List<Lesson> get lessons;
  List<Lesson> get displayedLessons;
  Future<void> savePersonalCourse(
    PersonalCourse course, {
    required DateTime monday,
  });
}

abstract interface class TimetableSource implements CourseEditorSource {
  bool get initialized;
  bool get needsLogin;
  bool get needsVerification;
  bool get syncingSchedule;
  HomeLayout get homeLayout;
  Json? get schedule;
  int? courseWeekOn(DateTime date);
}
