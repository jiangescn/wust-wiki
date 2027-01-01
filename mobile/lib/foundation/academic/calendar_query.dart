import 'calendar_parser.dart';
import 'dom.dart';
import 'request.dart';

Future<AcademicJson> queryCalendar(
  AcademicRequest request,
  AcademicJson options,
) async {
  final reference = options['date'] == null
      ? DateTime.now().toUtc().add(const Duration(hours: 8))
      : parseAcademicDate(options['date'].toString());
  final day = DateTime.utc(reference.year, reference.month, reference.day);
  final requestValue =
      '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
  final response = await request.fetch(
    '/jsxsd/framework/main_index_loadkb.jsp',
    form: {'rq': requestValue},
  );
  return parseAcademicCalendar(response.text, referenceDate: day);
}
