import 'dart:convert';
import 'dart:isolate';

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html;

import '../transport.dart';
import 'form.dart';

/// One transport policy for all academic pages, including expired sessions.
class AcademicRequest {
  const AcademicRequest(this.http);
  final SchoolTransport http;
  static final base = Uri.parse('https://bkjx.wust.edu.cn');
  // Keep small pages synchronous. Only document text and optional local
  // filters enter a worker, never a client, session or HTTP transport.
  static const largeDocument = 32 * 1024;
  static Future<Document> _parseDocument(String source) =>
      Isolate.run(() => html.parse(source), debugName: 'plan-html');
  Future<SchoolResponse> fetch(
    String path, {
    Map<String, String>? form,
    AcademicForm? sourceForm,
    Uri? uri,
    Uri? referer,
    void Function(String, Document)? onDocument,
  }) async {
    final request = uri ?? base.resolve(path);
    if (request.scheme != 'https' ||
        request.origin != base.origin ||
        request.userInfo.isNotEmpty ||
        request.hasFragment ||
        !request.path.startsWith('/jsxsd/')) {
      throw FoundationException('invalid_query', '教务地址不符合预期');
    }
    final response = await http.send(
      request,
      method: form == null ? 'GET' : 'POST',
      form: sourceForm == null ? form : null,
      formFields: sourceForm != null && form != null
          ? sourceForm.submission(form)
          : null,
      headers: {
        'Accept': 'text/html',
        if (referer != null) 'Referer': referer.toString(),
      },
    );
    final String source;
    try {
      source = utf8.decode(response.bytes);
    } on FormatException {
      throw FoundationException('invalid_encoding', '教务页面不是有效 UTF-8');
    }
    final doc = onDocument != null && source.length >= largeDocument
        ? await _parseDocument(source)
        : html.parse(source);
    if (response.status == 401 ||
        [
          'auth.wust.edu.cn',
          'atrust.wust.edu.cn',
        ].contains(response.uri.host) ||
        response.uri.path.contains('/login') ||
        RegExp(r'登录|统一身份认证').hasMatch(doc.querySelector('title')?.text ?? '') ||
        doc.querySelector('input[type="password"]') != null ||
        doc.querySelectorAll('script:not([src])').any((script) {
          final type = (script.attributes['type'] ?? '').trim().toLowerCase();
          return [
                '',
                'text/javascript',
                'application/javascript',
              ].contains(type) &&
              _loginRedirectScript(script.text);
        })) {
      throw FoundationException(
        'authentication_required',
        '教务会话已失效，请重新登录',
        status: response.status,
      );
    }
    if (response.status != 200) {
      throw FoundationException(
        'unexpected_status',
        '教务请求失败（HTTP ${response.status}）',
        status: response.status,
      );
    }
    if (response.uri.scheme != request.scheme ||
        response.uri.origin != request.origin ||
        response.uri.path != request.path ||
        response.uri.userInfo.isNotEmpty) {
      throw FoundationException('unexpected_redirect', '教务请求转到了非预期页面');
    }
    onDocument?.call(source, doc);
    return response;
  }

  // Expired academic sessions can return HTTP 200 at the original URL with
  // only an immediate JavaScript login redirect. Recognize that statement;
  // never execute scripts or follow a URL supplied by the response body.
  bool _loginRedirectScript(String source) {
    final statement = RegExp(
      r'''^\s*(?:(?:window|top|parent|self)\s*\.\s*)?location(?:\s*\.\s*href)?\s*=\s*(["'])([^"']+)\1\s*;?\s*$''',
    ).firstMatch(source);
    if (statement == null) return false;
    final target = Uri.tryParse(statement.group(2)!);
    return target != null &&
        target.scheme == 'https' &&
        target.host == 'auth.wust.edu.cn' &&
        target.port == 443 &&
        target.userInfo.isEmpty &&
        !target.hasFragment &&
        ['/lyuapServer/login', '/authserver/login'].contains(target.path);
  }
}
