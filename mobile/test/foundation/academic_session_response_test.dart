import 'package:flutter_test/flutter_test.dart';
import '../../lib/foundation/academic_queries.dart';
import '../../lib/foundation/transport.dart';
import 'academic_fixtures.dart';
import 'academic_queries_checks.dart' show AcademicFakeTransport, AcademicReply;

Matcher errorCode(String code) => throwsA(
  isA<FoundationException>().having((error) => error.code, 'code', code),
);

void main() {
  test('真实 HTTP 200 脚本登录跳转应触发教务会话恢复', () async {
    final http = AcademicFakeTransport([
      AcademicReply(academicExpiredScriptFixture),
    ]);
    addTearDown(http.close);
    await expectLater(
      AcademicQueries(http).query('grades'),
      errorCode('authentication_required'),
    );
    expect(http.sent, 1);
  });

  test('成绩表单 GET 与 POST 之间过期同样触发恢复', () async {
    final http = AcademicFakeTransport([
      AcademicReply(academicGradeFormFixture()),
      AcademicReply(academicExpiredScriptFixture),
    ]);
    addTearDown(http.close);
    await expectLater(
      AcademicQueries(http).query('grades'),
      errorCode('authentication_required'),
    );
    expect(http.sent, 2);
  });

  test('正常页面中的退出函数和登录示例不会被当作会话过期', () async {
    final http = AcademicFakeTransport([
      AcademicReply(
        '''${academicGradeFormFixture()}
        <script>function logout() { window.location.href='https://auth.wust.edu.cn/lyuapServer/login'; }</script>
        <script>const example = "window.location.href='https://auth.wust.edu.cn/lyuapServer/login'";</script>
        <script type="text/plain">window.location.href='https://auth.wust.edu.cn/lyuapServer/login'</script>
        <script src="/static/helper.js">window.location.href='https://auth.wust.edu.cn/lyuapServer/login'</script>
        <script>// window.location.href='https://auth.wust.edu.cn/lyuapServer/login'</script>''',
      ),
      AcademicReply(academicGradesFixture()),
    ]);
    addTearDown(http.close);
    final result = await AcademicQueries(http).query('grades');
    expect(result['courses'], hasLength(2));
  });

  test('非学校登录目标和用户信息 URL 不会触发自动重新认证', () async {
    for (final target in [
      'https://auth.wust.edu.cn.evil.invalid/lyuapServer/login',
      'https://evil.invalid/lyuapServer/login',
      'https://user@auth.wust.edu.cn/lyuapServer/login',
      'http://auth.wust.edu.cn/lyuapServer/login',
      'https://auth.wust.edu.cn:444/lyuapServer/login',
      'https://auth.wust.edu.cn/unrelated',
    ]) {
      final http = AcademicFakeTransport([
        AcademicReply("<script>window.location.href='$target'</script>"),
      ]);
      try {
        await expectLater(
          AcademicQueries(http).query('grades'),
          errorCode('parse_error'),
        );
        expect(http.sent, 1);
      } finally {
        http.close();
      }
    }
  });

  test('真实页面结构缺失和重复仍报告解析错误', () async {
    for (final source in [
      '<html><body>学校服务维护</body></html>',
      '${academicGradeFormFixture()}${academicGradeFormFixture()}',
    ]) {
      final http = AcademicFakeTransport([AcademicReply(source)]);
      try {
        await expectLater(
          AcademicQueries(http).query('grades'),
          errorCode('parse_error'),
        );
        expect(http.sent, 1);
      } finally {
        http.close();
      }
    }
  });
}
