import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/foundation/api.dart';
import 'package:wust_wiki/navigation_catalog.dart';

void main() {
  test('每个快捷入口只有一个稳定标识，导航和首页共享查询类型', () {
    final entries = [
      ...homeTools.values.expand((items) => items),
      ...extraTools,
    ];
    final ids = entries.map((entry) => entry.path).toSet();
    expect(ids, hasLength(entries.length));
    expect(
      DockOrder.catalog.keys,
      unorderedEquals([...WikiTab.values.map((tab) => tab.name), ...ids]),
    );
    final resources = {
      for (final id in [...ids, '/study/student', '/services/captures'])
        if (schoolResourceFor(id) case final resource?) id: resource,
    };
    expect(resources, containsPair('/services/laundry', 'laundry-shops'));
    expect(resources, containsPair('/study/credits', 'credits'));
    expect(resources, containsPair('/services/captures', 'raw-schedule'));
    for (final entry in resources.entries) {
      expect(
        {
          ...SchoolResources.academicResources,
          ...SchoolResources.campusResources,
        },
        contains(entry.value),
        reason: entry.key,
      );
    }
    expect(
      SchoolResources.requiresSchoolLogin(resources['/services/library']!),
      isTrue,
    );
    expect(
      SchoolResources.requiresSchoolLogin(resources['/services/notices']!),
      isFalse,
    );
    expect(schoolResourceFor('/services/campus-card'), isNull);
  });

  test('恢复旧路径时保留用户排序并合并重复入口', () {
    final dock = DockOrder.restore([
      '/services/electricity',
      '/study/exams',
      '/services/campus-card',
      '/study/grades',
      '/tools/countdown',
      '/services/library',
      'unknown',
    ]);
    expect(dock.ids, [
      '/services/campus-card',
      '/tools/countdown',
      '/study/grades',
      '/services/library',
    ]);
    expect(dock.slots.map((it) => it.shortLabel), [
      '一卡通',
      '倒计时',
      '成绩',
      '图书馆',
      '切换',
    ]);
    expect(toolHue('/tools/countdown', Brightness.dark), 220);
    expect(toolHue('/tools/countdown', Brightness.light), 32);
    expect(toolHue('/services/laundry', Brightness.dark), 266);
  });
}
