import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/campus_card/models.dart';
import 'package:wust_wiki/campus_card/remote.dart';

import 'client_test.dart' show failure;
import 'loopback.dart';

void main() {
  late HttpServer server;
  late List<CardJson> sent;
  late void Function(HttpResponse response, CardJson body) reply;
  const status = {
    'state': 'password_required',
    'studentId': '00123',
    'apiVersion': 1,
  };
  const ready = {'state': 'ready', 'studentId': '00123', 'apiVersion': 1};
  Future<WikiCardClient> connect([String? token]) async {
    final client = await WikiCardClient.connect(
      token ?? 'a' * 64,
      createClient: () => CardLoopback(server.port),
    );
    addTearDown(client.close);
    return client;
  }

  setUp(() async {
    sent = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      expect(request.uri.toString(), '/api/campus-card');
      expect(request.method, 'POST');
      expect(request.headers.value('origin'), 'https://wiki.wustacm.com');
      expect(request.headers.value('authorization'), 'Bearer ${'a' * 64}');
      final body =
          jsonDecode(await utf8.decoder.bind(request).join()) as CardJson;
      sent.add(body);
      final response = request.response;
      response.headers.contentType = ContentType.json;
      response.headers.set('X-Campus-Card-API-Version', 1);
      reply(response, body);
      await response.close();
    });
  });
  tearDown(() async {
    await server.close(force: true);
  });

  test('本机标记、缺失或畸形教务会话不触网', () async {
    for (final key in ['', 'local', 'abc', 'A' * 64, 'a' * 65]) {
      await expectLater(
        connect(key),
        throwsA(failure('school_login_required')),
      );
    }
    expect(sent, isEmpty);
  });

  test('非一卡通端点、重定向和版本不符时不请求密码', () async {
    reply = (res, _) {
      res.statusCode = 307;
      res.headers.set('Location', '/other');
      res.headers.removeAll('X-Campus-Card-API-Version');
    };
    await expectLater(connect(), throwsA(failure('disabled')));
    reply = (res, _) {
      res.write(jsonEncode({...status, 'apiVersion': 2}));
    };
    await expectLater(connect(), throwsA(failure('invalid_response')));
    reply = (res, _) {
      res.headers.contentType = ContentType.html;
      res.write('not an API');
    };
    await expectLater(connect(), throwsA(failure('disabled')));
    expect(sent, List.filled(3, {'action': 'status'}));
  });

  test('错误密码只发一次，丢弃远端原文，处理限流提示', () async {
    reply = (res, _) => res.write(jsonEncode(status));
    final client = await connect();
    await expectLater(client.login(''), throwsA(failure('invalid_password')));
    await expectLater(
      client.profile(),
      throwsA(failure('card_login_required')),
    );
    reply = (res, _) {
      res.statusCode = 401;
      res.write(
        jsonEncode({
          'state': 'error',
          'code': 'credentials_rejected',
          'message': 'sensitive-example',
        }),
      );
    };
    await expectLater(
      client.login('05824X'),
      throwsA(
        isA<CardFailure>()
            .having((e) => e.code, 'code', 'credentials_rejected')
            .having(
              (e) => e.message,
              'message',
              isNot(contains('sensitive-example')),
            ),
      ),
    );
    expect(sent, [
      {'action': 'status'},
      {'action': 'login', 'password': '058240'},
    ]);
    expect(client.authenticated, isFalse);
    reply = (res, _) {
      res.statusCode = 429;
      res.headers.set('Retry-After', '15');
      res.write(jsonEncode({'state': 'error', 'code': 'rate_limited'}));
    };
    await expectLater(
      client.login('591064'),
      throwsA(
        isA<CardFailure>().having(
          (e) => e.message,
          'message',
          contains('15 秒'),
        ),
      ),
    );
    expect(sent, hasLength(3));
  });

  test('登录结果学号变更、资料学号不符或学校退出均不得显示余额', () async {
    reply = (res, _) => res.write(jsonEncode(status));
    final client = await connect();
    reply = (res, _) => res.write(jsonEncode({...ready, 'studentId': '00124'}));
    await expectLater(
      client.login('591065'),
      throwsA(failure('identity_mismatch')),
    );
    expect(client.authenticated, isFalse);
    reply = (res, _) => res.write(jsonEncode(ready));
    final resumed = await connect();
    expect(resumed.authenticated, isTrue);
    reply = (res, _) => res.write(
      jsonEncode({
        'profile': {'idSerial': '00124'},
        'balance': '42',
        'unit': '元',
        'accounts': [],
      }),
    );
    await expectLater(resumed.profile(), throwsA(failure('identity_mismatch')));
    expect(resumed.authenticated, isFalse);
    reply = (res, _) => res.write(jsonEncode(ready));
    final expired = await connect();
    reply = (res, _) {
      res.statusCode = 401;
      res.write(
        jsonEncode({'state': 'error', 'code': 'school_login_required'}),
      );
    };
    await expectLater(
      expired.profile(),
      throwsA(failure('school_login_required')),
    );
    expect(expired.authenticated, isFalse);
  });
  test('通知身份绑定和纯文本约定', () async {
    reply = (res, _) => res.write(jsonEncode(ready));
    final client = await connect();
    reply = (res, _) => res.write(
      jsonEncode({
        'types': [
          {'id': '07', 'name': '服务'},
        ],
      }),
    );
    final type = (await client.noticeTypes()).single;
    const entry = {'id': '001', 'title': '服务通知'};
    reply = (res, _) => res.write(
      jsonEncode({
        'list': [entry],
        'totalCount': 1,
        'pageNo': 0,
        'pageSize': 10,
      }),
    );
    final notice = (await client.notices(type, 0)).items.single;
    expect(sent.last['typeId'], '07');
    reply = (res, _) => res.write(
      jsonEncode({
        'notice': {
          ...entry,
          'contentFormat': 'plain-text',
          'contentText': '示例正文',
        },
      }),
    );
    expect((await client.notice(notice.id)).content, '示例正文');
    for (final broken in [
      <String, dynamic>{'contentFormat': 'html'},
      {'id': '002'},
    ]) {
      reply = (res, _) => res.write(
        jsonEncode({
          'notice': {
            ...entry,
            'contentFormat': 'plain-text',
            'contentText': '其他内容',
            ...broken,
          },
        }),
      );
      await expectLater(
        client.notice('001'),
        throwsA(failure('invalid_response')),
      );
    }
  });
}
