import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/course_editor.dart';
import 'package:wust_wiki/home_agenda.dart';
import 'package:wust_wiki/exam_schedule.dart';
import 'package:wust_wiki/main.dart';
import 'package:wust_wiki/native_pages.dart';
import 'package:wust_wiki/personal_schedule.dart';

class _PendingSchedule extends AcademicStore {
  final responses = <Completer<Json>>[];

  @override
  Future<Json> api(String action, String bearer, {String? resource}) {
    final pending = Completer<Json>();
    responses.add(pending);
    return pending.future;
  }
}

Json _schedule(int count) => {
  'schoolYear': '2026-2027',
  'semester': 1,
  'lessons': [
    for (var slot = 1; slot <= count; slot++)
      {
        'name': '合成课程$slot',
        'teacher': '示例教师',
        'location': '教三楼 641',
        'day': chinaDay().weekday,
        'sections': '${slot * 2 - 1}-${slot * 2}',
        'weeks': '1-20',
      },
  ],
};

Json _cache(int count) {
  final now = DateTime.now().millisecondsSinceEpoch;
  return {
    'snapshot': jsonEncode({
      'version': 1,
      'fetchedAt': now,
      'expiresAt': now + 604800000,
      'result': _schedule(count),
    }),
  };
}

String _week15() {
  final today = chinaDay();
  final monday = today.subtract(Duration(days: today.weekday - 1 + 14 * 7));
  return jsonEncode({
    'mondays': {'2026-2027-1': dateLabel(monday)},
  });
}

Future<void> _screen(WidgetTester tester, Size size) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.runAsync(() async => await nativeData);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(platform, null));

  test('清除使旧课表请求失效，旧请求结束也不能移除新的同步任务', () async {
    final writes = <String>[];
    messenger.setMockMethodCallHandler(platform, (call) async {
      if (call.method == 'save')
        writes.add(call.arguments['snapshot'] as String);
      return null;
    });
    final store = _PendingSchedule()..token = 'synthetic';
    final pending = store.academicResult('schedule');
    final stale = expectLater(pending, throwsFormatException);
    await store.clearSchedule();
    final current = store.academicResult('schedule');
    expect(store.responses, hasLength(2));
    store.responses.first.complete({
      'state': 'complete',
      'result': _schedule(4),
    });
    await stale;
    expect(store.schedule, isNull);
    expect(writes, ['']);
    expect(identical(current, store.academicResult('schedule')), isTrue);
    store.responses.last.complete({
      'state': 'complete',
      'result': _schedule(1),
    });
    await current;
    expect(store.lessons, hasLength(1));
    expect(writes, hasLength(2));
    expect(jsonDecode(writes.last)['result']['lessons'], hasLength(1));
    store.dispose();
  });

  testWidgets('恢复浅色前不绘制默认深色主题，慢课表恢复前不放出可移动入口', (t) async {
    await _screen(t, const Size(360, 792));
    final theme = Completer<Json>(), schedule = Completer<Json>();
    messenger.setMockMethodCallHandler(
      platform,
      (call) async => switch (call.method) {
        'loadAppearance' => theme.future,
        'restore' => schedule.future,
        'loadPersonalSchedule' => _week15(),
        _ => null,
      },
    );
    await t.pumpWidget(const WikiApp());
    await t.pump(const Duration(milliseconds: 80));
    expect(find.byType(MaterialApp), findsNothing);
    theme.complete({'theme': 'light'});
    await t.pumpAndSettle();
    expect(
      Theme.of(t.element(find.byType(Scaffold).first)).brightness,
      Brightness.light,
    );
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('成绩查询'), findsNothing);
    schedule.complete(_cache(4));
    await t.pumpAndSettle();
    expect(find.text('展开今日全部 4 个时段'), findsOneWidget);
    final grades = find.text('成绩查询');
    final rect = t.getRect(grades);
    expect(rect.bottom, lessThan(t.getTopLeft(find.text('首页').last).dy));
    await t.pump(const Duration(milliseconds: 1100));
    expect(t.getRect(grades), rect);
    await t.tap(find.text('展开今日全部 4 个时段'));
    await t.pumpAndSettle();
    expect(find.byType(TodayPeriodRow), findsNWidgets(4));
    await t.tap(find.byType(TodayPeriodRow).first);
    await t.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.textContaining('教三楼 641'), findsWidgets);
    await t.pumpWidget(const SizedBox());
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('考试异步返回只更新摘要，主动展开才移动工具，字号 $scale', (t) async {
      await _screen(t, const Size(320, 568));
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final now = DateTime.utc(2026, 12, 13);
      final exams = readScheduledExams([
        for (int i = 1; i <= 3; i++)
          {
            'title': '很长的考试课程名称$i',
            'fields': [
              {'name': '时间', 'value': '2026-12-1${i + 3} 08:20'},
              {'name': '场地', 'value': '很长的考试地点 教三楼 ${500 + i} 室'},
            ],
          },
      ]);
      Future<double> show(List<ScheduledExam>? records) async {
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                children: [
                  HomeExamAgenda(
                    now: now,
                    exams: records,
                    syncing: records == null,
                  ),
                  const Text('成绩查询'),
                ],
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        return t.getTopLeft(find.text('成绩查询')).dy;
      }

      final top = await show(null);
      expect(find.text('正在同步考试安排…'), findsNothing);
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('正在同步考试安排…'), findsOneWidget);
      expect(await show([]), top);
      expect(find.text('近两周暂无考试'), findsOneWidget);
      expect(await show(exams), top);
      expect(find.text('共 3 场'), findsOneWidget);
      await t.tap(find.text('共 3 场'));
      await t.pumpAndSettle();
      expect(find.byType(HomeExamRow), findsNWidgets(3));
      await t.ensureVisible(find.text('收起考试安排'));
      await t.pumpAndSettle();
      await t.tap(find.text('收起考试安排'));
      await t.pumpAndSettle();
      expect(t.getTopLeft(find.text('成绩查询')).dy, top);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('从星期栏打开全天课程时，分开的时段不会占用中间的空节', (t) async {
    await _screen(t, const Size(320, 568));
    final record = _cache(1);
    final snapshot = jsonDecode(record['snapshot']);
    snapshot['result']['lessons'][0].addAll({'day': 1, 'sections': '1,3-4'});
    record['snapshot'] = jsonEncode(snapshot);
    messenger.setMockMethodCallHandler(
      platform,
      (call) async => switch (call.method) {
        'loadAppearance' => {'theme': 'light'},
        'restore' => record,
        'loadPersonalSchedule' => _week15(),
        _ => null,
      },
    );
    await t.pumpWidget(const WikiApp());
    await t.pumpAndSettle();
    await t.tap(find.text('完整课表'));
    await t.pumpAndSettle();
    await t.tap(find.text('周一'));
    await t.pumpAndSettle();
    expect(find.textContaining('08:20–09:05、10:20–12:00'), findsOneWidget);
    expect(find.textContaining('08:20–12:00'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  for (final count in [0, 1]) {
    testWidgets('今日 $count 门课，底栏保留浏览周，首页完整课表定位当天', (t) async {
      await _screen(t, const Size(360, 792));
      messenger.setMockMethodCallHandler(
        platform,
        (call) async => switch (call.method) {
          'loadAppearance' => {'theme': 'light'},
          'restore' => _cache(count),
          'loadPersonalSchedule' => _week15(),
          _ => null,
        },
      );
      await t.pumpWidget(const WikiApp());
      await t.pumpAndSettle();
      expect(find.byType(TodayPeriodRow), findsNWidgets(count));
      expect(find.text('展开今日全部 1 个时段'), findsNothing);
      await t.tap(find.text('完整课表'));
      await t.pumpAndSettle();
      expect(find.text('第 15 周'), findsOneWidget);
      expect(
        t.getSize(find.byTooltip('选择教学周')).height,
        greaterThanOrEqualTo(48),
      );
      await t.tap(find.byTooltip('选择教学周'));
      await t.pumpAndSettle();
      await t.tap(find.text('第 16 周').last);
      await t.pumpAndSettle();
      expect(find.text('第 16 周'), findsNWidgets(2));
      for (final tab in ['首页', '课表', '首页', '完整课表']) {
        await t.tap(find.text(tab).last);
        await t.pumpAndSettle();
        if (tab == '课表') expect(find.text('第 16 周'), findsNWidgets(2));
      }
      expect(find.text('第 15 周'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('完整课表'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('加课注明次数，系统返回可继续编辑或放弃，未编辑时直接退出', (t) async {
    await _screen(t, const Size(320, 568));
    final store = AcademicStore()
      ..acceptCache(
        _schedule(1),
        DateTime.now().millisecondsSinceEpoch + 60000,
      );
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => openCourseEditor(context, store, 15),
              child: const Text('加课'),
            ),
          ),
        ),
      ),
    );
    Future<void> open() async {
      await t.tap(find.text('加课'));
      await t.pumpAndSettle();
      expect(find.text('仅第 15 周'), findsOneWidget);
    }

    await open();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('加课'), findsOneWidget);
    await open();
    await t.enterText(find.byType(TextFormField).first, '写到一半');
    t.view.viewInsets = const FakeViewPadding(bottom: 240);
    addTearDown(t.view.resetViewInsets);
    await t.pumpAndSettle();
    expect(t.getBottomLeft(find.text('保存')).dy, lessThan(328));
    t.view.resetViewInsets();
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tap(find.text('继续编辑'));
    await t.pumpAndSettle();
    expect(find.text('写到一半'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tap(find.text('放弃更改'));
    await t.pumpAndSettle();
    expect(find.text('加课'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    store.dispose();
  });

  testWidgets('小屏大字下可连选到课表的实际末周，确认冲突后只保存所选范围', (t) async {
    await _screen(t, const Size(320, 568));
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final store = AcademicStore()
      ..acceptCache(
        _schedule(1),
        DateTime.now().millisecondsSinceEpoch + 60000,
      );
    addTearDown(store.dispose);
    final writes = <String>[];
    messenger.setMockMethodCallHandler(platform, (call) async {
      if (call.method == 'savePersonalSchedule') {
        writes.add(call.arguments as String);
      }
      return null;
    });
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: Text('课表'))));
    openCourseEditor(t.element(find.text('课表')), store, 15);
    await t.pumpAndSettle();
    expect(find.text('仅第 15 周'), findsOneWidget);
    expect(
      t.getBottomLeft(find.text('仅此一次')).dy,
      lessThanOrEqualTo(t.getTopLeft(find.text('按周选择')).dy),
    );
    await t.enterText(find.byType(TextFormField).first, '合成实验');
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('上课周次'));
    await t.pumpAndSettle();
    await t.tap(find.text('上课周次'));
    await t.pumpAndSettle();
    await t.tap(find.text('连选第 15–20 周'));
    await t.pumpAndSettle();
    expect(find.text('已选 6 周'), findsOneWidget);
    await t.tap(find.text('确定'));
    await t.pumpAndSettle();
    expect(find.text('已选 6 周'), findsOneWidget);
    await t.tap(find.text('保存'));
    await t.pumpAndSettle();
    expect(find.text('上课时间有重叠'), findsOneWidget);
    expect(writes, isEmpty);
    await t.tap(find.text('仍然保存'));
    await t.pumpAndSettle();
    final saved = jsonDecode(writes.single)['courses'].single['times'].single;
    expect(saved['weeks'], [15, 16, 17, 18, 19, 20]);
    expect(find.text('课表'), findsOneWidget);
  });

  testWidgets('手算绩点不把百分制当绩点，提醒和小数输入不移动输入行', (t) async {
    await _screen(t, const Size(320, 568));
    final store = AcademicStore();
    await t.pumpWidget(
      MaterialApp(
        home: NativePage(store, '/tools/gpa', '手动计算', selectTab: (_) {}),
      ),
    );
    await t.pumpAndSettle();
    final fields = find.byType(TextField);
    final initial = t.getTopLeft(fields.first);
    await t.enterText(fields.first, '3');
    await t.enterText(fields.at(1), '85');
    await t.pumpAndSettle();
    expect(find.text('请先把分数换成绩点'), findsOneWidget);
    expect(find.text('85.00'), findsNothing);
    expect(t.getTopLeft(fields.first), initial);
    await t.enterText(fields.at(1), '3.5');
    await t.pumpAndSettle();
    expect(find.text('3.50'), findsOneWidget);
    expect(t.getTopLeft(fields.first), initial);
    await t.pumpWidget(const SizedBox());
    store.dispose();
  });
}
