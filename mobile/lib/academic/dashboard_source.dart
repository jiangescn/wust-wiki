import '../home_layout.dart';
import 'exam_source.dart';
import 'lesson_source.dart';
import 'models.dart' show Lesson;
import 'session.dart';
import 'timetable_source.dart';

/// The settings editor previews course names without fetching grades.
abstract interface class ProfileSource implements SchoolSession {
  List<Lesson> get displayedLessons;
  HomeLayout get homeLayout;
}

abstract interface class HomeSource
    implements ScheduleSyncSource, TimetableSource, ExamSummarySource {
  Future<void> saveHomeLayout(HomeLayout value, {String? design});
}
