import 'package:flutter_test/flutter_test.dart';
import '../lib/laundry_categories.dart';
import '../lib/laundry_follow.dart';

void main() {
  test('南楼与南命名统一归类，楼栋自然排序且不补猜缺失楼栋', () {
    final areas = laundryAreas('fixture', [
      {'name': '南楼10-2'},
      {'name': '南2-1'},
      {'name': '南楼2-2'},
      {'name': '北楼1-1'},
      {'name': '门口设备'},
    ]);
    expect(areas.map((area) => area.label), ['南区', '北区', '其他设备']);
    expect(areas.first.buildings, [2, 10]);
    expect(areas[1].buildings, [1]);
  });

  test('已核实分类在所有设备暂不空闲时保留，实时名称可扩充', () {
    const id = '202608251409070000019431923484';
    final empty = laundryAreas(id, []);
    expect(empty.first.buildings, contains(5));
    expect(empty.last.buildings, contains(11));
    expect(laundryAreas('unknown', []), isEmpty);
    final extended = laundryAreas(id, [
      {'name': '北楼3-2'},
    ]);
    expect(extended.last.buildings, contains(3));
  });

  test('楼栋精确匹配，1楼不会匹配10楼；兼容旧关注输入', () {
    for (final filter in ['南1-', '南1', '南楼1', '南楼1层']) {
      expect(matchesLaundryFilter('南楼1-2', filter), true);
      expect(matchesLaundryFilter('南10-2', filter), false);
      expect(matchesLaundryFilter('北1-2', filter), false);
    }
    expect(matchesLaundryFilter('南楼01-2', '南1-'), true);
    expect(matchesLaundryFilter('南5-10', '南5-1'), false);
    expect(matchesLaundryFilter('南楼5-1', '南5-1'), true);
    expect(matchesLaundryFilter('门口设备', '@other'), true);
    expect(matchesLaundryFilter('北楼5-1', '@other'), false);
  });

  test('旧格式与选择生成格式去重，显示为可读楼栋名称', () {
    const old = LaundryFollow(shopId: 'shop', shopName: '洗衣点', filter: '南楼5');
    const selected = LaundryFollow(
      shopId: 'shop',
      shopName: '洗衣点',
      filter: '南5-',
    );
    expect(old.id, selected.id);
    expect(selected.title, '南5楼');
  });
}
