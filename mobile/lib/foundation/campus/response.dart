import '../transport.dart';
import 'data.dart';

Map<String, dynamic> campusRow(
  String title,
  Map<String, dynamic> fields, {
  String? resource,
  Map<String, dynamic> options = const {},
}) => {
  'title': title,
  'fields': campusFields(fields),
  if (resource != null) 'action': {'resource': resource, 'options': options},
};

Map<String, dynamic> campusAction(
  String label,
  String resource, [
  Map<String, dynamic> options = const {},
]) => {'label': label, 'resource': resource, 'options': options};
Map<String, dynamic> textControl(String key, String label, Object? value) => {
  'key': key,
  'label': label,
  'type': 'text',
  'value': value == null ? '' : '$value',
};
Map<String, dynamic> selectControl(
  String key,
  String label,
  String value,
  Map<String, String> options,
) => {
  'key': key,
  'label': label,
  'type': 'select',
  'value': value,
  'options': options.entries
      .map((e) => {'value': e.key, 'label': e.value})
      .toList(),
};

String stringOption(
  Map<String, dynamic> options,
  String key, [
  String fallback = '',
]) {
  final value = options[key];
  if (value == null) return fallback;
  if (value is! String) campusFail('invalid_query', '参数 $key 必须为文本。');
  return value;
}

int pageOption(
  Map<String, dynamic> options, [
  String key = 'page',
  int fallback = 1,
]) {
  final value = options[key] ?? fallback;
  final page = value is int
      ? value
      : (value is String ? int.tryParse(value) : null);
  if (page == null || page < 1 || page > 214748364)
    campusFail('invalid_pagination', '分页参数无效。');
  return page;
}

Uri serviceUri(String value) {
  if (campusURLHasUserInfo(value)) campusFail('invalid_url', '服务地址不能包含用户信息。');
  final uri = Uri.tryParse(value);
  if (uri == null ||
      !uri.hasAuthority ||
      uri.userInfo.isNotEmpty ||
      uri.authority.contains('@'))
    campusFail('invalid_url', '服务地址无效。');
  return uri;
}

bool sameOrigin(Uri uri, Uri base) =>
    uri.scheme == base.scheme &&
    uri.host == base.host &&
    uri.port == base.port &&
    uri.userInfo.isEmpty &&
    !uri.authority.contains('@');

void checkStatus(SchoolResponse response) {
  if (response.status == 401 ||
      ['auth.wust.edu.cn', 'atrust.wust.edu.cn'].contains(response.uri.host))
    throw FoundationException(
      'authentication_required',
      '学校服务会话失效，请重新认证。',
      status: response.status,
    );
  if (response.status != 200)
    throw FoundationException(
      'unexpected_status_code',
      '服务请求失败（HTTP ${response.status}）。',
      status: response.status,
    );
}
