import '../academic/models.dart';
import '../foundation/api.dart';
import '../foundation/campus/notice_parser.dart'
    show isNoticeArticle, isUniversityURL;
import '../school_service_privacy.dart' as privacy;
import '../school_service_result.dart' as service;

enum SchoolPortal {
  library(
    'library',
    '打开我的图书馆',
    'https://libsys.wust.edu.cn/space/reader/readerHome',
  ),
  shuttle('shuttle', '打开学校信息门户', 'https://portal.wust.edu.cn/'),
  secondClass(
    'second-class',
    '打开学校第二课堂',
    'https://xg.wust.edu.cn/xsfw/sys/dektapp/*default/index.do',
  );

  const SchoolPortal(this.key, this.button, this.url);
  final String key, button, url;
}

SchoolPortal? _officialService(String resource) {
  if (resource == 'library' || resource.startsWith('library-')) {
    return SchoolPortal.library;
  }
  return switch (resource) {
    'shuttle' => SchoolPortal.shuttle,
    'second-class' => SchoolPortal.secondClass,
    _ => null,
  };
}

Uri? _protectedNotice(String resource, Json options) {
  final address = switch (resource) {
    'notice-detail' => service.text(options['url']),
    'notice-file' => service.text(options['sourceURL']),
    _ => '',
  };
  final uri = Uri.tryParse(address);
  if (uri == null ||
      uri.scheme != 'https' ||
      !isUniversityURL(uri) ||
      !isNoticeArticle(uri))
    return null;
  return uri;
}

class ServiceIssue {
  const ServiceIssue(
    this.message,
    this.needsLogin,
    this.portal,
    this.notice,
    this.returnToLaundryLogin,
  );

  final String? message;
  final bool needsLogin;
  final SchoolPortal? portal;
  final Uri? notice;
  final bool returnToLaundryLogin;

  factory ServiceIssue.describe(
    Object error,
    String resource,
    Json options,
    List<String> secrets, {
    required bool laundryAccountRoute,
    required bool hasLoginIssue,
  }) {
    final message = error is FormatException
        ? error.message.toString()
        : '查询未完成，请重试。';
    final link =
        error is AcademicApiException &&
            const {
              'tgt_required',
              'invalid_credential',
              'authentication_required',
            }.contains(error.code)
        ? _officialService(resource)
        : null;
    final code = error is AcademicApiException ? error.code : null;
    final returnToLaundryLogin =
        laundryAccountRoute &&
        const {'laundry-order', 'laundry-orders'}.contains(resource) &&
        const {'laundry_login_required', 'invalid_credential'}.contains(code);
    final notice = code == 'authentication_required'
        ? _protectedNotice(resource, options)
        : null;

    final needsLogin =
        SchoolResources.requiresSchoolLogin(resource) &&
        (SchoolResources.loginIssues.contains(code) || hasLoginIssue);
    final text = switch (code) {
      _ when returnToLaundryLogin => null,
      'invalid_phone_number' when resource.startsWith('laundry') => '请输入正确的手机号',
      'invalid_sms_code' when resource.startsWith('laundry') => '请输入短信验证码',
      'captcha_required' when resource.startsWith('laundry') => '请在胖乖完成验证后重试',
      'laundry_rejected_429' => '操作太频繁，请稍后重试',
      _ when resource == 'laundry-sms' => '验证码发送失败，请重试',
      _ when resource == 'laundry-login' && options['action'] == 'login' =>
        '登录失败，请核对手机号和验证码',
      _ when resource == 'laundry-orders' || resource == 'laundry-order' =>
        '订单加载失败',
      _ when resource.startsWith('laundry') => '洗衣服务暂时无法加载',
      'credentials_rejected' => '账号或密码错误，请修改后重新登录',
      'password_expired' => '统一认证密码已过期，请修改后重新登录',
      'invalid_schedule' when resource == 'shuttle' => '班次格式有变化，请到学校信息门户查看。',
      'shuttle_empty' => '信息门户暂未提供校车信息。',
      'shuttle_image' => '学校发布的是图片，请到信息门户查看。',
      'invalid_response' when resource == 'shuttle' => '暂时无法读取校车信息，请稍后重试。',
      _ when notice != null => '此通知需登录后查看',
      _ => link == null ? privacy.redactText(message, secrets) : '此服务需要学校授权',
    };
    final portal =
        resource == 'shuttle' &&
            const {
              'invalid_schedule',
              'shuttle_empty',
              'shuttle_image',
              'invalid_response',
            }.contains(code)
        ? SchoolPortal.shuttle
        : link;
    return ServiceIssue(text, needsLogin, portal, notice, returnToLaundryLogin);
  }
}
