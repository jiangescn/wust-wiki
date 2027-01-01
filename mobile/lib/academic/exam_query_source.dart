import '../exam_schedule.dart';
import '../json_types.dart';
import 'exam_source.dart';
import 'query_source.dart';

abstract interface class ExamQuerySource
    implements SchoolQuerySource, ExamSummarySource {
  List<ExamFilter> get examFilters;
  int get examAccountRevision;
  bool isDefaultExamQuery(Json options);
}
