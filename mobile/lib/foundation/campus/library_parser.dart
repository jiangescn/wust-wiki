import 'data.dart';

Object? libraryPayload(Object? value) {
  if (value is! Map) return value;
  final root = campusMap(value);
  if (root.containsKey('code')) {
    final code = campusInt(root['code']);
    if (code != 0 && code != 200)
      campusFail('library_rejected_$code', '图书馆拒绝请求（业务码 $code）。');
    if (!root.containsKey('data')) campusFail('invalid_payload', '图书馆响应缺少数据。');
    return root['data'];
  }
  return root['data'] ?? root;
}

Map<String, dynamic> parseLibraryPage(
  Object? payload, {
  int page = 1,
  int pageSize = 100,
  bool strict = false,
}) {
  final root = payload is List ? <String, dynamic>{} : campusMap(payload);
  final items = campusRecords(payload is List ? payload : root['items']);
  if (strict &&
      [
        'currentPage',
        'pageSize',
        'totalPage',
        'total',
      ].any((k) => !root.containsKey(k)))
    campusFail('invalid_payload', '图书馆分页数据不完整。');
  final current = root.containsKey('currentPage')
      ? campusInt(root['currentPage'])
      : page;
  final size = root.containsKey('pageSize')
      ? campusInt(root['pageSize'])
      : pageSize;
  final totalPage = root.containsKey('totalPage')
      ? campusInt(root['totalPage'])
      : (items.isEmpty ? 0 : 1);
  final total = root.containsKey('total')
      ? campusInt(root['total'])
      : items.length;
  if (current < 1 || size < 1 || totalPage < 0 || total < 0)
    campusFail('invalid_payload', '图书馆分页数据无效。');
  return {
    'currentPage': current,
    'pageSize': size,
    'totalPage': totalPage,
    'total': total,
    'items': items,
  };
}
