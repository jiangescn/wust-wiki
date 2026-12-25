import 'package:flutter_test/flutter_test.dart';
import '../lib/laundry_inventory.dart';

void main() {
  test('完整名单删除设备后，空闲查询和重启都不补回旧编号', () {
    const shop = '202608251409070000019431923484';
    final inventory = LaundryInventory();
    final original = inventory.observe(shop, []);
    expect(original, hasLength(59));
    final reduced = original.skip(1).toList();
    inventory.observe(shop, [], all: reduced);
    expect(inventory.observe(shop, []), hasLength(58));
    final restored = LaundryInventory()..restore(inventory.toJson());
    expect(restored.observe(shop, []), hasLength(58));
    expect(restored.observe(shop, [original.first]), hasLength(59));
  });

  test('用户确认南4楼1至6完整编号，不推断南8楼编号', () {
    const shop = '202608251409070000019431923484';
    final devices = LaundryInventory().observe(shop, []);
    expect(
      devices
          .where((d) => (d['name'] as String).startsWith('南楼4-'))
          .map((d) => d['name']),
      ['南楼4-1', '南楼4-2', '南楼4-3', '南楼4-4', '南楼4-5', '南楼4-6'],
    );
    expect(confirmedLaundryBuildingCount(shop, '南4'), 6);
    expect(confirmedLaundryBuildingCount(shop, '南8'), isNull);
    expect(devices.where((d) => d['name'] == '南楼8-2'), isEmpty);
  });
  test('空闲设备变为非空闲后保留，目录恢复不沿用旧状态', () {
    final inventory = LaundryInventory();
    inventory.observe('shop', [
      {'name': '南楼4-5'},
    ]);
    final unavailable = inventory.observe('shop', []);
    expect(unavailable.single['name'], '南楼4-5');
    expect(unavailable.single['statusLabel'], '非空闲');
    final restored = LaundryInventory()..restore(inventory.toJson());
    expect(restored.observe('shop', []).single['available'], false);
    expect(restored.observe('another-shop', []), isEmpty);
    expect(
      restored.observe('shop', [
        {'name': '南4-5'},
      ]),
      hasLength(1),
    );
    expect(
      restored.observe('shop', [
        {'name': '南4-5'},
      ]).single['available'],
      true,
    );
  });

  test('完整实时目录可移除旧设备；名称只按来源记录，不补猜缺号', () {
    final inventory = LaundryInventory();
    inventory.observe('shop', [
      {'name': '南4-1'},
      {'name': '南4-3'},
    ]);
    final devices = inventory.observe(
      'shop',
      [],
      all: [
        {'name': '南4-3'},
      ],
    );
    expect(devices.map((d) => d['name']), ['南4-3']);
    expect(devices.single['available'], false);
    inventory.restore({
      'shop': [null, 123, ''],
    });
    expect(inventory.observe('shop', []), hasLength(1));
  });

  test('来源确认的南5楼六台设备在非空闲时仍显示', () {
    final inventory = LaundryInventory();
    final devices = inventory.observe('202608251409070000019431923484', [
      {'name': '南5-1'},
    ]);
    final building = devices
        .where((d) => (d['name'] as String).startsWith('南5-'))
        .toList();
    expect(building.map((d) => d['name']), [
      '南5-1',
      '南5-2',
      '南5-3',
      '南5-4',
      '南5-5',
      '南5-6',
    ]);
    expect(building.where((d) => d['available'] == true), hasLength(1));
    expect(building.where((d) => d['statusLabel'] == '非空闲'), hasLength(5));
  });
}
