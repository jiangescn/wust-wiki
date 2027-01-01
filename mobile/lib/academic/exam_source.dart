import '../exam_schedule.dart';
import '../foundation/api.dart';

/// Read-only home summary plus the existing explicit retry.
abstract interface class ExamSummarySource {
  bool get canSyncExams;
  bool get needsVerification;
  bool get examFailed;
  bool get syncingExams;
  List<ScheduledExam>? get examSchedule;
  DateTime? get examSyncStartedAt;
  FoundationApi get foundation;
  Future<void> ensureExamSchedule({bool resume = false, bool force = false});
}
