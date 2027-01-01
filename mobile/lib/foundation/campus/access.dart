import '../transport.dart';
import 'data.dart';
import 'response.dart';

/// Only school-authenticated services receive this object. Public notices
/// and laundry never need a school ticket or a ticket provider.
class CampusAccess {
  CampusAccess(this.http, {this.credential, this.ticketProvider, this.onQuery});

  final SchoolTransport http;
  final Future<String?> Function()? credential;
  final Future<String> Function(String service)? ticketProvider;
  final void Function()? onQuery;

  Future<String> tgt() async {
    final value = await credential?.call();
    if (value == null || value.trim().isEmpty)
      throw FoundationException('tgt_required', '此服务需要当前学校账号的有效 TGT，请先完成学校认证。');
    if (!RegExp(r'^TGT-[A-Za-z0-9._~-]+$').hasMatch(value))
      throw FoundationException('invalid_credential', '学校 TGT 格式无效。');
    return value;
  }

  Future<String> ticket(String? tgt, String service) async {
    if (ticketProvider != null) return ticketProvider!(service);
    if (tgt == null)
      throw const FoundationException('tgt_required', '缺少学校认证凭据。');
    final uri = Uri.https('auth.wust.edu.cn', '/lyuapServer/v1/tickets/$tgt');
    final response = await http.send(
      uri,
      method: 'POST',
      form: {'service': service, 'loginToken': 'loginToken'},
      followRedirects: false,
    );
    if (response.uri != uri)
      campusFail('unexpected_redirect', '学校票据接口跳转到非预期地址。');
    if (response.status == 500 && response.text.trim().startsWith('TGT :'))
      throw FoundationException('authentication_required', '学校 TGT 已失效，请重新认证。');
    if (response.status != 200)
      throw FoundationException(
        'unexpected_status_code',
        '学校票据请求失败（HTTP ${response.status}）。',
        status: response.status,
      );
    final ticket = response.text.trim();
    if (!RegExp(r'^ST-[A-Za-z0-9._~-]+$').hasMatch(ticket))
      campusFail('invalid_response', '学校票据响应无效。');
    return ticket;
  }

  Future<SchoolResponse> followWithin(
    Uri uri,
    Uri origin, {
    void Function(SchoolResponse)? observe,
    bool Function(Uri)? stopAt,
  }) async {
    for (var attempt = 0; attempt < 10; attempt++) {
      if (!sameOrigin(uri, origin))
        campusFail('unexpected_redirect', '学校服务跳转到非预期地址。');
      final response = await http.send(uri, followRedirects: false);
      observe?.call(response);
      if (!sameOrigin(response.uri, origin))
        campusFail('unexpected_redirect', '学校服务跳转到非预期地址。');
      if (response.status < 300 || response.status >= 400) return response;
      final location = response.headers['location'];
      if (location == null) campusFail('invalid_response', '学校服务重定向缺少目标地址。');
      if (campusURLHasUserInfo(location))
        campusFail('unexpected_redirect', '学校服务跳转地址含用户信息。');
      uri = response.uri.resolve(location);
      if (!sameOrigin(uri, origin))
        campusFail('unexpected_redirect', '学校服务跳转到非预期地址。');
      if (stopAt?.call(uri) == true) return response;
    }
    campusFail('unexpected_redirect', '学校服务重定向次数过多。');
  }
}
