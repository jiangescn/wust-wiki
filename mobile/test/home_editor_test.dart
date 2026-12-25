import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/daily_timeline.dart';
import 'package:wust_wiki/exam_schedule.dart';
import 'package:wust_wiki/home_clock.dart';
import 'package:wust_wiki/home_editor.dart';
import 'package:wust_wiki/home_layout.dart';
import 'package:wust_wiki/home_tools.dart';
import 'package:wust_wiki/main.dart';
import 'package:wust_wiki/wiki_style.dart';

Finder key(String name) => find.byKey(ValueKey(name));
Future<void> tap(WidgetTester t, Finder target) async {
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

Future<void> slide(WidgetTester t, Finder from, Offset target) async {
  final start = t.getCenter(from);
  final hand = await t.startGesture(start);
  await t.pump(const Duration(milliseconds: 80));
  for (int i = 1; i <= 18; i++) {
    await hand.moveTo(Offset.lerp(start, target, i / 18)!);
    await t.pump(const Duration(milliseconds: 23));
  }
  await hand.up();
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Map<String, dynamic> prefs;
  bool fail = false;
  late int saves;
  setUpAll(() async {
    await nativeData;
  });
  setUp(() {
    fail = false;
    saves = 0;
    prefs = {};
    // Reopening the app must return the exact same exam instants even when
    // the test happens to run across the wall clock's minute boundary.
    final anchor = DateTime.now();
    messenger.setMockMethodCallHandler(platform, (call) async {
      switch (call.method) {
        case 'loadAppearance':
          return {'theme': 'light', 'liquidGlass': true, ...prefs};
        case 'restore':
          return prefs;
        case 'loadCountdowns':
          return jsonEncode([
            for (final n in [2, 9, 28])
              {
                'name': '考试$n',
                'note': '教一楼',
                'startsAt':
                    anchor.add(Duration(days: n)).millisecondsSinceEpoch ~/
                    60000 *
                    60000,
              },
          ]);
        case 'save':
          if (fail) throw PlatformException(code: 'storage');
          prefs.addAll(Map<String, dynamic>.from(call.arguments as Map));
          saves++;
          return null;
        default:
          return null;
      }
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(platform, null));

  HomeLayout saved() =>
      HomeLayout.restore(prefs['homeLayout'], prefs['pinnedHomeTools']);

  Future<void> start(
    WidgetTester t, {
    Size size = const Size(412, 932),
    double scale = 1,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpWidget(const WikiApp());
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  test(
    'old pins migrate, invalid fields fall back and section IDs are unique',
    () {
      final bad = HomeLayout.restore('{broken', '/tools/times\n/tools/times\n');
      expect(bad.toolOrder, ['/tools/times']);
      expect(bad.panels, HomePanel.values);
      final edited = HomeLayout.restore(
        jsonEncode({
          'face': 'gone',
          'size': 30,
          'panels': ['life', 'life', 'gone', false],
          'columns': {'study': 12, 'life': 3},
          'hidden': ['gone', 'study'],
          'tools': ['a', 'b', 'a'],
          'exams': {'days': 0},
        }),
        null,
      );
      expect(edited.panels, [
        HomePanel.life,
        HomePanel.schedule,
        HomePanel.exams,
        HomePanel.study,
      ]);
      expect(edited.hiddenPanels, {HomePanel.study});
      expect(edited.clockSize, 1.35);
      expect(edited.columns, {HomePanel.life: 3});
      expect(edited.clock(classic: true), ClockFace.hidden);
      expect(edited.clock(classic: false), ClockFace.flower);
      expect(edited.exams.days, 1);
      expect(edited.ordered(['b', 'a', 'c']), ['a', 'b', 'c']);
      final all = [
        for (final p in HomePanel.values) ...HomeToolGroup.entries(p),
      ];
      expect(all.map((e) => e.path).toSet(), hasLength(13));
      expect(all.map((e) => e.label).toSet(), hasLength(13));
      expect(all.length, 13);
    },
  );

  test(
    'legacy pins keep their order and can be dragged anywhere after upgrade',
    () {
      final migrated = HomeLayout.restore(
        jsonEncode({
          'tools': ['b', 'a', 'c', 'z', 'x', 'y'],
        }),
        'c\na\nc',
      );
      expect(migrated.ordered(['a', 'b', 'c']), ['c', 'a', 'b']);
      final moved = migrated.moveTool('b', 'c', ['a', 'b', 'c']);
      expect(moved.ordered(['a', 'b', 'c']), ['b', 'c', 'a']);
      expect(moved.ordered(['x', 'y', 'z']), ['z', 'x', 'y']);
      expect(moved.preferences['pinnedHomeTools'], '');
      expect(
        HomeLayout.restore(
          moved.preferences['homeLayout'],
          moved.preferences['pinnedHomeTools'],
        ).toolOrder,
        moved.toolOrder,
      );
    },
  );

  testWidgets('custom digital clocks maintain readable hours and minutes', (
    t,
  ) async {
    for (final value in [0x808080, 0xffffff, 0, 0x797042, ...paletteSeeds]) {
      final color = opaque(value);
      await t.pumpWidget(
        MaterialApp(
          home: Center(
            child: HomeClock(
              ClockFace.digital,
              DateTime(2026, 12, 24, 19, 53),
              side: 92,
              dialColor: color,
              segments: const [],
            ),
          ),
        ),
      );
      for (final digits in ['19', '53']) {
        final ink = t.widget<Text>(find.text(digits)).style!.color!;
        expect(contrastRatio(color, ink), greaterThanOrEqualTo(4.5));
      }
    }
  });

  test('course progress at 19:53, empty intervals, boundaries and overlap', () {
    const periods = <DailySegment>[
      (start: 1120, end: 1220, color: Colors.blue),
      (start: 500, end: 600, color: Colors.green),
    ];
    final progress = lessonProgress(periods, 1193);
    expect(progress.label, '余 27 分');
    expect(progress.fraction, closeTo(.73, 1e-9));
    expect(lessonProgress(periods, 600).label, '距上课 520 分');
    expect(lessonProgress(periods, 1120).label, '余 100 分');
    expect(lessonProgress(periods, 1220).label, '今日已结束');
    expect(lessonProgress([], 980).label, '暂无时段');
    expect(
      lessonProgress([
        ...periods,
        (start: 1180, end: 1200, color: Colors.black),
      ], 1193).label,
      '余 7 分',
    );
  });

  test('automatic and manual exam ranges merge duplicate reminders and omit past events', () {
    final school = ScheduledExam.fromRow({
      'title': '高数',
      'fields': [
        {'name': '时间', 'value': '2026-12-24 19:53'},
        {'name': '场地', 'value': '一教'},
      ],
    });
    final instant = school.startsAt!;
    final manual = ScheduledExam.personal('高数', instant, '私密备注');
    final before = instant.subtract(const Duration(days: 7));
    final near = ScheduledExam.personal(
      '英语',
      before.add(const Duration(days: 2)),
      '',
    );
    final all = mergeHomeExams([school], [manual, near]);
    expect(all, [school, near]);
    expect(const HomeExamFilter(days: 7).visible(all, before), [near]);
    expect(const HomeExamFilter().visible(all, before), [near, school]);
    expect(const HomeExamFilter(includePersonal: false).visible(all, before), [
      school,
    ]);
    final chosen = HomeExamFilter(days: 1, selection: {manual.selectionId});
    expect(chosen.visible(all, before), [school]);
    expect(
      chosen.visible(all, instant.add(const Duration(seconds: 1))),
      isEmpty,
    );
    final prefs = HomeLayout(exams: chosen).preferences;
    expect(prefs.toString(), isNot(contains('高数')));
    expect(prefs.toString(), isNot(contains('私密备注')));
    expect(
      HomeLayout.restore(prefs['homeLayout'], null).exams.visible(all, before),
      [school],
    );
  });

  testWidgets(
    'drag the live clock, tools and whole sections, save once, reopen and reset',
    (t) async {
      await start(t);
      await tap(t, find.byTooltip('编辑首页'));
      await tap(t, key('clock-picker'));
      await tap(t, key('clock-progress'));
      expect(find.text('余 27 分'), findsWidgets);
      await t.drag(key('sample-time'), const Offset(-60, 0));
      await t.pumpAndSettle();
      expect(find.text('余 27 分'), findsNothing);
      await t.drag(key('clock-size'), const Offset(48, 0));
      await t.pumpAndSettle();
      await tap(t, key('apply-clock'));
      await slide(t, key('drag-clock'), const Offset(86, 204));
      await tap(t, find.text('课程时间轴'));
      await slide(
        t,
        key('drag-/study/grades'),
        t.getCenter(key('tool-/tools/gpa')),
      );
      expect(
        t.getCenter(key('tool-/study/grades')).dx,
        lessThan(t.getCenter(key('tool-/tools/gpa')).dx),
      );
      await tap(t, key('toggle-/study/credits'));
      await t.ensureVisible(key('drag-schedule'));
      await t.pumpAndSettle();
      final next = t.getCenter(key('drag-exams'));
      await slide(t, key('drag-schedule'), next + const Offset(0, 32));
      expect(saves, 0);
      await tap(t, find.text('完成'));
      expect(saves, 1);
      expect(saved().clockLeading, isTrue);
      expect(saved().clockSize, greaterThan(1));
      expect(saved().timeline, isFalse);
      expect(saved().panels.first, HomePanel.exams);
      expect(saved().face, ClockFace.progress);
      expect(saved().hiddenTools, contains('/study/credits'));
      expect(saved().toolOrder.first, '/study/grades');
      await start(t);
      expect(
        t.getTopLeft(find.text('近两周考试')).dy,
        lessThan(t.getTopLeft(find.text('今日课表')).dy),
      );
      expect(find.text('主修进度'), findsNothing);
      expect(
        t.widget<HomeClock>(find.byType(HomeClock)).face,
        ClockFace.progress,
      );
      await tap(t, find.byTooltip('编辑首页'));
      await tap(t, find.byTooltip('恢复默认'));
      await tap(t, find.text('完成'));
      expect(saved().panels, HomePanel.values);
      expect(saved().face, isNull);
      expect(saved().hiddenTools, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'all clock options, per-group columns, cancel and retry after save failure',
    (t) async {
      await start(t);
      await tap(t, find.byTooltip('编辑首页'));
      await tap(t, key('clock-picker'));
      for (final face in ClockFace.values) {
        await tap(t, key('clock-${face.name}'));
      }
      await tap(t, key('apply-clock'));
      expect(key('drag-clock'), findsNothing);
      await tap(t, key('toggle-exams'));
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(saves, 0);
      expect(t.widget<HomeEditor>(find.byType(HomeEditor)).editing, isFalse);
      expect(key('drag-exams'), findsNothing);
      expect(find.text('近两周考试'), findsOneWidget);
      await tap(t, find.byTooltip('编辑首页'));
      await tap(t, key('toggle-exams'));
      await tap(t, find.byTooltip('学习工具列数'));
      await tap(t, find.widgetWithText(CheckedPopupMenuItem<int>, '3 列'));
      fail = true;
      await tap(t, find.text('完成'));
      expect(find.text('首页保存失败，请重试'), findsOneWidget);
      expect(saves, 0);
      fail = false;
      await tap(t, find.text('完成'));
      expect(saved().columns[HomePanel.study], 3);
      final row = t.getTopLeft(key('tool-/tools/gpa')).dy;
      expect(t.getTopLeft(key('tool-/study/grades')).dy, row);
      expect(t.getTopLeft(key('tool-/study/course-grade-stats')).dy, row);
      expect(t.getTopLeft(key('tool-/study/credits')).dy, greaterThan(row));
      expect(find.text('近两周考试'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'manual choices override days, survive reopening and return to auto mode',
    (t) async {
      await start(t);
      expect(find.text('考试2'), findsOneWidget);
      expect(find.text('共 2 场'), findsOneWidget);
      await tap(t, find.text('考试2'));
      expect(find.text('考试9'), findsOneWidget);
      expect(find.text('考试28'), findsNothing);
      Future<void> open() async {
        await tap(t, find.byTooltip('编辑首页'));
        await tap(t, key('edit-exams'));
      }

      Future<void> save() async {
        await tap(t, key('apply-exams'));
        await tap(t, find.text('完成'));
      }

      await open();
      await tap(t, find.text('一周'));
      await save();
      expect(saved().exams.days, 7);
      expect(find.text('考试9'), findsNothing);
      await open();
      await tap(t, find.text('手动选择'));
      await tap(t, find.text('清空'));
      await tap(t, find.text('考试28'));
      await save();
      await start(t);
      expect(find.text('考试2'), findsNothing);
      expect(find.text('考试9'), findsNothing);
      expect(find.text('考试28'), findsOneWidget);
      await open();
      await tap(t, find.text('按天数'));
      await t.enterText(key('exam-days'), '0');
      await t.pumpAndSettle();
      expect(t.widget<FilledButton>(key('apply-exams')).onPressed, isNull);
      await t.enterText(key('exam-days'), '18');
      await t.pumpAndSettle();
      await save();
      expect(saved().exams.days, 18);
      expect(saved().exams.manual, isFalse);
      expect(find.text('考试2'), findsOneWidget);
      expect(find.text('共 2 场'), findsOneWidget);
      await tap(t, find.text('考试2'));
      expect(find.text('考试9'), findsOneWidget);
      expect(find.text('考试28'), findsNothing);
      await start(t);
      await open();
      await tap(t, find.text('手动选择'));
      expect(find.text('已选 1 门'), findsOneWidget);
      await save();
      expect(find.text('考试2'), findsNothing);
      expect(find.text('考试28'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'manual starts from the edited window, including an explicit empty selection',
    (t) async {
      await start(t);
      await tap(t, find.byTooltip('编辑首页'));
      await tap(t, key('edit-exams'));
      await tap(t, find.text('一周'));
      await tap(t, find.text('手动选择'));
      expect(find.text('已选 1 门'), findsOneWidget);
      await tap(t, find.text('清空'));
      await tap(t, key('apply-exams'));
      await tap(t, find.text('完成'));
      await start(t);
      expect(saved().exams.manual, isTrue);
      expect(saved().exams.selection, isEmpty);
      expect(find.text('暂无待考的自选考试'), findsOneWidget);
      await tap(t, find.byTooltip('编辑首页'));
      await tap(t, key('edit-exams'));
      await tap(t, find.text('全选'));
      await tap(t, key('apply-exams'));
      await tap(t, find.text('完成'));
      expect(saved().exams.selection, hasLength(3));
      expect(find.text('共 3 场'), findsOneWidget);
      await tap(t, find.text('考试2'));
      expect(find.text('考试9'), findsOneWidget);
      expect(find.text('考试28'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'all hidden remains editable and original tools are recoverable',
    (t) async {
      prefs.addAll(
        HomeLayout(hiddenPanels: HomePanel.values.toSet()).preferences,
      );
      await start(t, size: const Size(320, 720), scale: 1.6);
      expect(find.text('今日课表'), findsNothing);
      await tap(t, find.byTooltip('编辑首页'));
      await tap(t, key('toggle-study'));
      await tap(t, find.text('完成'));
      expect(find.text('绩点计算'), findsOneWidget);
      expect(find.text('今日课表'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('编辑和返回原位交接，快速取消保持首页的 ScrollPosition 和草稿边界', (t) async {
    await start(t, size: const Size(392, 712));
    final scroll = key('home-scroll');
    ScrollPosition position() => t
        .state<ScrollableState>(
          find.descendant(of: scroll, matching: find.byType(Scrollable)).first,
        )
        .position;
    await t.drag(scroll, const Offset(0, -90));
    await t.pumpAndSettle();
    final original = position(), y = original.pixels;
    expect(y, greaterThan(0));
    final bar = key('home-edit-toolbar');
    double height() => t.getSize(bar).height;
    final resting = height();
    await t.tap(find.byTooltip('编辑首页'));
    await t.pump();
    expect(height(), resting);
    await t.pump(const Duration(milliseconds: 52));
    final middle = height();
    expect(find.text('编辑首页'), findsOneWidget);
    expect(find.byTooltip('编辑首页'), findsOneWidget);
    expect(position(), same(original));
    await t.pumpAndSettle();
    expect(middle, lessThan(resting));
    expect(middle, greaterThan(height()));
    expect(position(), same(original));
    await t.tap(find.byTooltip('取消'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 55));
    expect(height(), lessThan(resting));
    await t.pumpAndSettle();
    expect(position(), same(original));
    expect(original.pixels, closeTo(y, 1));
    await t.tap(find.byTooltip('编辑首页'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 62));
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(position(), same(original));
    expect(t.widget<HomeEditor>(find.byType(HomeEditor)).editing, isFalse);
    expect(saves, 0);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('考试列表连续展开、途中收回，卡片下面的工具同步移动', (t) async {
    await start(t);
    final scope = key('home-exam-content');
    double height() => t.getSize(scope).height;
    final folded = height();
    await t.tap(find.text('共 2 场'));
    await t.pump();
    expect(height(), closeTo(folded, .01));
    await t.pump(const Duration(milliseconds: 55));
    final middle = height();
    expect(middle, greaterThan(folded));
    await t.pumpAndSettle();
    expect(height(), greaterThan(middle));
    final full = height();
    await t.tap(find.text('收起考试安排'));
    await t.pump();
    expect(height(), closeTo(full, .01));
    await t.pump(const Duration(milliseconds: 60));
    expect(height(), inExclusiveRange(folded, full));
    await t.pumpAndSettle();
    expect(height(), closeTo(folded, .01));
    await t.tap(find.text('共 2 场'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    final before = height();
    await t.tapAt(t.getTopLeft(scope) + const Offset(16, 25));
    await t.pump();
    expect(height(), closeTo(before, .01));
    await t.pumpAndSettle();
    expect(height(), closeTo(folded, .01));
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
