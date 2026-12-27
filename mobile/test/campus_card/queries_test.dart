import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/campus_card/client.dart';
import 'package:wust_wiki/campus_card/details.dart';
import 'package:wust_wiki/campus_card/models.dart';
import 'package:wust_wiki/campus_card/transactions.dart';

import 'client_test.dart' show MemoryPlatform, FakeWire, failure, ok;

void main() {
  test('分组电量各自估算，保留零值，钱包余额与隐藏读数不参与', () {
    final room = CardLocation({'room': '01'}, '示例宿舍', end: true);
    final reading = CardReading.parse(room, {
      'room': '01',
      'templateList': [
        {'code': 'balance', 'value': '199.99', 'unit': '元', 'name': '校园卡余额'},
        {'code': 'balance', 'value': '199.99', 'unit': '元', 'show': false},
        {
          'name': '照明',
          'children': [
            {'code': 'quantity', 'value': '5.25', 'unit': '度'},
            {'code': 'price', 'value': '0.5', 'unit': '元/度'},
          ],
        },
        {
          'name': '空调',
          'children': [
            {'code': 'quantity', 'value': 0, 'unit': 'kWh'},
            {'code': 'price', 'value': '0.90', 'unit': '元/kWh'},
            {'code': 'balance', 'value': '0.00', 'unit': '元'},
          ],
        },
      ],
    });
    expect(
      {for (final m in reading.meters) m.name: m.value},
      {
        '照明 · 剩余电量': '5.25',
        '照明 · 电价': '0.5',
        '照明 · 估算电费': '2.63',
        '空调 · 剩余电量': '0',
        '空调 · 电价': '0.90',
        '空调 · 电费余额': '0.00',
      },
    );
    expect(
      () => CardReading.parse(room, {'room': '02', 'templateList': []}),
      throwsA(failure('room_mismatch')),
    );
    expect(
      () => CardReading.fromApi({
        'roomName': '示例',
        'meters': [
          {'name': '校园卡余额', 'unit': '元', 'value': '1.00'},
        ],
      }),
      throwsA(failure('missing_reading')),
    );
  });
  test('本地账单和 Wiki 账单只做一次分元换算，拒绝不一致的页号和单位', () {
    final direct = CardBills.parse(
      {
        'rows': [
          {'txamt': '-109', 'mername': '商店'},
        ],
        'totalpage': '1',
      },
      0,
      viaWiki: false,
    );
    final api = {
      'list': [
        {'amount': '-1.09', 'unit': '元', 'mername': '商店'},
      ],
      'totalPages': 1,
      'pageSize': 20,
      'pageNo': 0,
    };
    expect(direct.items.single.amount, '-1.09');
    expect(CardBills.parse(api, 0, viaWiki: true).items.single.amount, '-1.09');
    expect(
      () => CardBills.parse(api, 1, viaWiki: true),
      throwsA(failure('invalid_response')),
    );
    expect(
      () => CardBills.parse(
        {
          ...api,
          'list': [
            {'amount': '109', 'unit': '分'},
          ],
        },
        0,
        viaWiki: true,
      ),
      throwsA(failure('invalid_response')),
    );
  });
  test('招领只读本人，身份不一致清除该账号的会话和保存密码', () async {
    final platform = MemoryPlatform()
      ..saved.addAll({
        'campus-card:session:001': jsonEncode({
          'accessToken': 'access',
          'refreshToken': 'refresh',
        }),
        'campus-card:password:001': 'sample',
        'campus-card:password:002': 'other',
      });
    final wire = FakeWire((path, body, _) async {
      expect(path, 'card/lossList');
      expect(body, {'idSerial': '001'});
      return ok([
        {'idSerial': '002', 'address': '不应展示'},
      ]);
    });
    final client = CampusCardClient(
      account: '001',
      platform: platform,
      wire: wire,
    );
    addTearDown(client.close);
    await client.restore();
    await expectLater(
      client.information(CardInfo.lost),
      throwsA(failure('identity_mismatch')),
    );
    expect(client.authenticated, isFalse);
    expect(platform.saved, {'campus-card:password:002': 'other'});
  });
  test('通知正文移除脚本、内嵌对象和外部资源，类型必须来自本次学校返回', () async {
    const raw =
        '<p>第一行 &amp; 示例</p><script>private()</script><style>bad</style><iframe>hidden</iframe><p>第二行</p>';
    final notice = CardNotice.parse({
      'id': '01',
      'title': '示例',
      'content': raw,
    }, expectedId: '01');
    expect(notice.content, '第一行 & 示例\n第二行');
    expect(
      () => CardNotice.parse({
        'id': '02',
        'title': '其他',
        'content': raw,
      }, expectedId: '01'),
      throwsA(failure('invalid_response')),
    );
    final wire = FakeWire(
      (_, _, _) async => throw StateError('unexpected request'),
    );
    final client = CampusCardClient(
      account: '001',
      platform: MemoryPlatform(),
      wire: wire,
    );
    addTearDown(client.close);
    await expectLater(
      client.notices(const CardTradeType(1, '自造分类'), 0),
      throwsA(failure('invalid_notice_filter')),
    );
    expect(wire.paths, isEmpty);
  });
}
