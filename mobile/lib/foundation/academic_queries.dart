import 'academic/calendar_query.dart';
import 'academic/credits_parser.dart';
import 'academic/dom.dart';
import 'academic/exams_query.dart';
import 'academic/grades_query.dart';
import 'academic/request.dart';
import 'academic/schedule_query.dart';
import 'academic/student_parser.dart';
import 'academic/training_plan_query.dart';
import 'transport.dart';

class AcademicQueries {
  AcademicQueries(this.http);
  final SchoolTransport http;

  Future<Map<String, dynamic>> query(
    String resource, {
    Map<String, dynamic> options = const {},
  }) async {
    final request = AcademicRequest(http);
    try {
      switch (resource) {
        case 'schedule':
        case 'raw-schedule':
          return await queryTimetable(request, resource, options);
        case 'grades':
          return await queryGrades(request, options);
        case 'exams':
          return await queryExams(request, options);
        case 'student':
          return parseAcademicStudent(
            (await request.fetch('/jsxsd/grxx/xsxx')).text,
          );
        case 'credits':
          return parseAcademicCredits(
            (await request.fetch('/jsxsd/xxwcqk/xxwcqk_idxOnzh.do')).text,
          );
        case 'calendar':
          return await queryCalendar(request, options);
        case 'training-plan':
          return await queryTrainingPlan(request, options);
        default:
          throw FoundationException(
            'unsupported_resource',
            '不支持的教务查询：$resource',
          );
      }
    } on AcademicParseException catch (error) {
      throw FoundationException(error.code, error.message);
    }
  }
}
