import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/dorm_service.dart';
import 'package:wust_wiki/geetest_verification.dart';
import 'package:wust_wiki/foundation/transport.dart';

class _Transport extends SchoolTransport {
  bool enabled = true;
  int status = 200;
  Object? response;
  final calls = <(Uri, Object?)>[];
  @override
  Future<SchoolResponse> send(
    Uri uri, {
    String method = 'GET',
    Map<String, String>? form,
    List<MapEntry<String, String>>? formFields,
    Object? jsonBody,
    Map<String, String> headers = const {},
    bool followRedirects = true,
  }) async {
    calls.add((uri, jsonBody));
    expect(uri.origin, 'https://dorm.wustacm.com');
    expect(followRedirects, false);
    final payload =
        response ??
        (method == 'GET'
            ? {
                'geetest_enabled': enabled,
                'geetest_captcha_id': '00000000000000000000000000000000',
              }
            : {
                'success': true,
                'data': {
                  'area': 'A',
                  'room': 301,
                  'type': 'standard_4',
                  'people': 4,
                },
              });
    return SchoolResponse(
      status: status,
      uri: uri,
      bytes: Uint8List.fromList(utf8.encode(jsonEncode(payload))),
    );
  }
}

void main() {
  late _Transport transport;
  late DormService service;
  setUp(() {
    transport = _Transport();
    service = DormService(transport: transport);
  });
  tearDown(() => service.close());

  test('公开配置和查询分离，验证结果按官方四字段提交', () async {
    expect(
      (await service.challenge())!.captchaId,
      '00000000000000000000000000000000',
    );
    expect(transport.calls, hasLength(1));
    final data = {
      'lot_number': 'test',
      'captcha_output': 'test',
      'pass_token': 'test',
      'gen_time': '1234567890',
    };
    final result = await service.query(
      'A',
      '301',
      proof: GeeTestProof.fromJson(data),
    );
    expect(result.label, '标准四人寝');
    expect(result.people, 4);
    expect(transport.calls.last.$2, {
      'area': 'A',
      'room': '301',
      'geetest': data,
    });
  });

  test('未开启验证时无需凭据也可请求', () async {
    transport.enabled = false;
    expect(await service.challenge(), isNull);
    await service.query('A', '301');
    expect((transport.calls.last.$2 as Map).containsKey('geetest'), false);
  });

  test('业务错误使用失败提示，不作为宿舍结果展示', () async {
    transport.response = {
      'success': false,
      'code': 'HUMAN_VERIFICATION_REQUIRED',
    };
    await expectLater(
      service.query('A', '301'),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          '验证已失效，请重新查询并验证',
        ),
      ),
    );
    transport.status = 429;
    transport.response = {'success': false, 'code': 'RATE_LIMITED'};
    await expectLater(
      service.query('A', '301'),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          '查询过于频繁，请稍后重试',
        ),
      ),
    );
  });

  test('结果必须对应本次寝室且人数类型有效', () async {
    for (final data in [
      {'area': 'A', 'room': '302', 'type': 'standard_4', 'people': 4},
      {'area': 'A', 'room': '301', 'type': 'standard_4', 'people': 4.0},
      {'area': 'A', 'room': '301', 'type': 'standard_4', 'people': 5},
    ]) {
      transport.response = {'success': true, 'data': data};
      await expectLater(
        service.query('A', '301'),
        throwsA(isA<FormatException>()),
      );
    }
  });

  test('无效输入和不完整验证凭据在网络边界被拒绝', () async {
    await expectLater(service.query('A', 'x'), throwsA(isA<FormatException>()));
    expect(transport.calls, isEmpty);
    expect(
      () => GeeTestProof.fromJson({'gen_time': '123'}),
      throwsFormatException,
    );
  });
}
