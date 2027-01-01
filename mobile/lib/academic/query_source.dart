import '../json_types.dart';
import 'session.dart';

/// Same session and identity checks as login, without the timetable and home caches.
abstract interface class SchoolQuerySource implements SchoolSession {
  Future<Json> queryService(String resource, {Json options = const {}});
}
