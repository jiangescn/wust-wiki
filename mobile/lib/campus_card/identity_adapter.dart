import '../academic/query_source.dart';
import 'access.dart';
import 'models.dart';

/// Infrastructure boundary: retrieve the identity from an authenticated
/// student response; never infer it from a local owner hash or text input.
Future<String> campusCardIdentity(SchoolQuerySource store) async {
  await store.init();
  if (store.canRecoverLocal) await store.recoverSavedLogin();
  if (!store.hasLocalAccess)
    throw const CardFailure('identity_required', '请先登录学校账号。');
  final owner = (store.accountRevision, store.token, store.courseOwner);
  final result = await store.queryService('student');
  if (!store.hasLocalAccess ||
      owner != (store.accountRevision, store.token, store.courseOwner))
    throw const CardFailure('cancelled', '学校账号已切换。');
  final ids = <String>[];
  final rows = result['rows'];
  if (rows is List) {
    for (final row in rows.whereType<Map>()) {
      final fields = row['fields'];
      if (fields is List) {
        for (final field in fields.whereType<Map>()) {
          if (field['name'] == '学号' && field['value'] is String)
            ids.add(field['value']);
        }
      }
    }
  }
  if (ids.length != 1 || !validCardIdentity(ids.single))
    throw const CardFailure('identity_required', '学校未返回唯一学号，请重新登录学校账号。');
  return ids.single;
}
