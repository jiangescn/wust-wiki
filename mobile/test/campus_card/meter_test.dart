import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/campus_card/access.dart';
import 'package:wust_wiki/campus_card/client.dart';
import 'package:wust_wiki/campus_card/meter.dart';
import 'package:wust_wiki/campus_card/models.dart';

import 'client_test.dart' show FakeWire;
import 'example.dart';
import 'meter_fixture.dart';

/// In-memory path API, same structure as the Wiki client's validated paths.
class _PathClient implements CardAccess {
  _PathClient(this.tree);
  final Map<String, (String, String?, Map<String, String>)> tree;
  final queries = <String>[];
  final meters = <String>[];
  @override
  bool get authenticated => true;
  @override
  Future<List<CardLocation>> locations(CardLocation parent) async {
    final id = parent.steps.lastOrNull?['id'] ?? 'root';
    queries.add(id);
    final (type, next, list) = tree[id]!;
    return CardLocation.choices(parent, {
      'locationType': type,
      'end': next == null,
      'nextLocationType': next,
      'locationList': [
        for (final e in list.entries) {'id': e.key, 'name': e.value},
      ],
    });
  }

  @override
  Future<CardReading> reading(CardLocation room) async {
    meters.add(room.steps.map((s) => s['id']).join('/'));
    return CardReading.fromApi({
      'meters': [
        {'name': '剩余电量', 'value': '5.00', 'unit': '度'},
      ],
    });
  }

  @override
  Future<CardReading> currentReading() async => CardReading.fromApi({
    'roomName': '示例校区 / 示例公寓 / 照明3层 / 301房间',
    'meters': [
      {'name': '剩余电量', 'value': '25.00', 'unit': '度'},
    ],
  });
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('显示地址省去冗余路径，保留楼栋、前导零和原始地址', () {
    for (final (full, short) in [
      ('示例校区 / 南十舍 / 照明3层 / 0301房间', '南十舍 · 0301室'),
      ('示例校区 / 东区 / 东二舍 / 2层（空调） / 1208房间', '东二舍 · 1208室'),
      ('示例校区 / 3楼 / 0201房间', '3楼 · 0201室'),
      ('示例校区 / 示例 2 栋 / 301 室', '示例 2 栋 · 301 室'),
      ('示例电表', '示例电表'),
    ]) {
      final reading = MeterSnapshot(full, const []);
      expect(reading.shortAddress, short);
      expect(reading.address, full);
    }
  });

  bool active() => true;
  Future<CampusCardClient> liveFixture(DormFixture dorm) async {
    final card = ExampleCard()..override = dorm.answer;
    addTearDown(card.school.dispose);
    final client = CampusCardClient(
      account: '0000123456',
      platform: card.memory,
      wire: FakeWire(card.answer),
    );
    addTearDown(client.close);
    expect(await client.restore(), isTrue);
    return client;
  }

  for (final air in [false, true]) {
    test('学校默认表为${air ? "空调" : "照明"}时只补读另一块表，保留真实路径与两种单价', () async {
      final dorm = DormFixture()..airDefault = air;
      final client = await liveFixture(dorm);
      final result = (await MeterPlace.current(client, active))!;
      expect(result.address, '示例校区 / 示例学生公寓 / 3层 / 301房间');
      expect(result.accounts.map((m) => m.name), ['插座', '空调']);
      expect(result.accounts.first.price, isNull);
      expect(result.accounts.first.estimate, '25.99');
      expect(result.accounts.last.price?.value, '0.60');
      expect(result.accounts.last.estimate, '74.07');
      expect(dorm.paths.map((p) => p['locationType']), [
        'level',
        'room',
        'room',
      ]);
      expect(
        dorm.reads.map((r) => (r['level'], r['room'])),
        air
            ? [('023', '00AC7'), ('013', '00S4')]
            : [('013', '00S4'), ('023', '00AC7')],
      );
    });
  }
  for (final air in [false, true]) {
    test('沁湖默认读数恢复双表，空调优先=$air', () async {
      final dorm = DormFixture(qinhu: true)..airDefault = air;
      final result = (await MeterPlace.current(
        await liveFixture(dorm),
        active,
      ))!;
      expect(result.shortAddress, '沁湖一舍D栋 · 9501室');
      expect(result.accounts.map((m) => m.name), ['插座', '空调']);
      expect(
        dorm.reads.map((r) => r['room']),
        air ? ['00AC7', '00S4'] : ['00S4', '00AC7'],
      );
    });
  }

  test('沁湖按栋、层和完整房号配对，不按返回顺序推断表号', () async {
    for (final (building, wing, floor, room) in [
      ('沁湖一舍AB栋', 'A栋', '1', '101'),
      ('沁湖一舍AB栋', 'B栋', '3', '9301'),
      ('沁湖一舍CD栋', 'C栋', '13', '1301'),
      ('沁湖一舍CD栋', 'D栋', '6', '9601'),
    ]) {
      final client = _PathClient({
        'root': ('building', 'level', {'b': building}),
        'b': (
          'level',
          'room',
          {'l': '${wing}照明${floor}层', 'k': '${wing}${floor}层（空调）'},
        ),
        'l': ('room', null, {'001': '${room}房间', '002': '401房间'}),
        'k': ('room', null, {'09': '2401房间', '08': '2${room}房间'}),
      });
      final block = (await MeterPlace.choices(client, null, active)).single;
      final level = (await MeterPlace.choices(client, block, active)).single;
      final options = await MeterPlace.choices(client, level, active);
      final pair = options.where((m) => m.cooling != null).single;
      expect(pair.name, '${room}房间');
      await pair.read(client, active);
      expect(client.meters, ['b/l/001', 'b/k/08']);
    }
  });

  test('默认表 ID 变化或空调同名歧义，只读已知表', () async {
    for (final dorm in [
      DormFixture()..staleId = true,
      DormFixture()..duplicate = true,
    ]) {
      final client = await liveFixture(dorm);
      final result = (await MeterPlace.current(client, active))!;
      expect(result.accounts.single.name, '插座');
      expect(dorm.reads, hasLength(1));
    }
  });
  test('分表超时保留另一块有效读数，分组同类表互不借用电价', () async {
    final dorm = DormFixture()..airTimeout = true;
    final client = await liveFixture(dorm);
    final result = (await MeterPlace.current(client, active))!;
    expect(result.missing, ['空调']);
    expect(result.accounts.single.estimate, '25.99');
    final reading = CardReading.fromApi({
      'meters': [
        {'name': '空调剩余电量', 'value': '5.0', 'unit': '度'},
        {'name': '照明甲 · 剩余电量', 'value': '1.0', 'unit': '度'},
        {'name': '照明乙 · 剩余电量', 'value': '2.0', 'unit': '度'},
        {'name': '照明乙 · 电价', 'value': '0.75', 'unit': '元/度'},
      ],
    });
    final meters = MeterAccount.split(reading);
    expect(meters.map((m) => m.name), ['空调', '照明甲', '照明乙']);
    expect(meters.map((m) => m.estimate), ['2.85', '0.57', '1.50']);
  });

  test('缺一块保留有效表，学校返回异房读数时拒绝', () async {
    final dorm = DormFixture()..missingAir = true;
    final client = await liveFixture(dorm);
    final result = (await MeterPlace.current(client, active))!;
    expect(result.accounts.single.name, '插座');
    expect(result.missing, ['空调']);
    dorm
      ..missingAir = false
      ..airMismatch = true;
    await expectLater(
      MeterPlace.current(client, active),
      throwsA(
        isA<CardFailure>().having((e) => e.code, 'code', 'room_mismatch'),
      ),
    );
  });
  test('服务器会话按逐层返回的路径精确选表，不使用手工合成的房号 ID', () async {
    final client = _PathClient({
      'root': ('bigArea', 'building', {'A': '示例校区'}),
      'A': ('building', 'level', {'b': '示例公寓'}),
      'b': ('level', 'room', {'01': '照明3层', '07': '3层（空调）'}),
      '01': ('room', null, {'s': '301房间', 't': '302房间'}),
      '07': ('room', null, {'u': '1302房间', 'v': '1301房间'}),
    });
    final result = (await MeterPlace.current(client, active))!;
    expect(client.queries, ['root', 'A', 'b', '01', '07']);
    expect(client.meters, ['A/b/07/v']);
    expect(result.accounts.map((m) => m.estimate), ['14.25', '2.85']);
    expect(result.accounts.map((m) => m.name), ['插座', '空调']);
  });
  test('房间同级和末级分表都保留各自的选房路径，单表不跨房补齐', () async {
    final client = _PathClient({
      'root': (
        'room',
        null,
        {
          '000': '301（空调）',
          '001': '301（插座）',
          '002': '302（插座）',
          '003': '303（空调）',
        },
      ),
    });
    final options = await MeterPlace.choices(client, null, active);
    expect(options.map((e) => e.name), ['301', '302（插座）', '303（空调）']);
    await options.first.read(client, active);
    expect(client.meters, ['001', '000']);
    final endClient = _PathClient({
      'root': ('room', 'subArea', {'00': '示例房间'}),
      '00': ('subArea', null, {'S': '插座', 'A': '空调'}),
    });
    final room = (await MeterPlace.choices(endClient, null, active)).single;
    final choice = (await MeterPlace.choices(endClient, room, active)).single;
    expect(choice.isCircuitPair, isTrue);
    await choice.read(endClient, active);
    expect(endClient.meters, ['00/S', '00/A']);
  });
  test('不跨楼层、不随意去除前导数位、取消读取时不补发请求', () async {
    final client = _PathClient({
      'root': ('level', 'room', {'01': '照明3层', '02': '3层（空调）', '03': '4层（空调）'}),
      '01': ('room', null, {'001': '201房间', '002': '301房间', '003': '0302房间'}),
      '02': ('room', null, {'004': '1201房间', '005': '1301房间', '006': '302房间'}),
    });
    final floors = await MeterPlace.choices(client, null, active);
    expect(floors, hasLength(2));
    expect(floors.last.cooling, isNull);
    final options = await MeterPlace.choices(client, floors.first, active);
    expect(options.where((e) => e.cooling != null).single.name, '301房间');
    final pair = options.singleWhere((e) => e.cooling != null);
    expect(await pair.read(client, () => client.meters.isEmpty), isNull);
    expect(client.meters, ['01/002']);
  });
  test('分组电量按各自电价估算，优先原余额，不把卡余额或别的表的电价相乘', () {
    final room = CardLocation({'room': '00'}, '测试', end: true);
    final reading = CardReading.parse(room, {
      'templateList': [
        {
          'name': '插座',
          'children': [
            {'code': 'quantity', 'value': '1.50', 'unit': '度'},
            {'code': 'price', 'value': '0.57', 'unit': '元/度'},
          ],
        },
        {
          'name': '空调',
          'children': [
            {'code': 'quantity', 'value': '20', 'unit': '度'},
            {'code': 'balance', 'value': '11.22', 'unit': '元'},
          ],
        },
        {'code': 'balance', 'name': '一卡通余额', 'value': '77.77', 'unit': '元'},
      ],
    });
    final group = MeterAccount.split(reading);
    expect(group, hasLength(2));
    expect(group.first.estimate, '0.86');
    expect(group.last.estimate, isNull);
    expect(group.last.balance?.value, '11.22');
    expect(group.last.price, isNull);
    final flat = CardReading.parse(room, {
      'templateList': [
        {'name': '插座余量', 'code': 'quantity', 'value': '18', 'unit': '度'},
        {'name': '空调余量', 'code': 'quantity', 'value': '7', 'unit': '度'},
        {'name': '空调电价', 'code': 'price', 'value': '0.6', 'unit': '元/度'},
      ],
    });
    expect(MeterAccount.split(flat).map((g) => g.estimate), ['10.26', '4.20']);
  });
}
