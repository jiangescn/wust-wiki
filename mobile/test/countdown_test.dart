import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/archive_motion.dart';
import 'package:wust_wiki/countdown.dart';
import 'package:wust_wiki/home_agenda.dart';

import 'package:wust_wiki/exam_schedule.dart';
import 'package:wust_wiki/wiki_motion.dart';
import 'package:wust_wiki/wiki_style.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;

class _CountdownStore extends AcademicStore {
  @override
  Future<void> ensureExamSchedule({
    bool resume = false,
    bool force = false,
  }) async {}
}

// SelectionArea may add a mouse region above Text. Measure the rendered
// paragraph itself, regardless of whether this row supports copying.
RenderParagraph paragraph(WidgetTester t, String text) =>
    t.renderObject<RenderParagraph>(
      find.descendant(of: find.text(text), matching: find.byType(RichText)),
    );

void main() {
  testWidgets('短标题、长标题、待定和已开考的时间都靠同一右边缘', (t) async {
    final now = DateTime.utc(2026, 12, 21);
    for (final width in [320.0, 393.0]) {
      for (final scale in [1.0, 2.0]) {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = Size(width, 1800);
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        t.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: Scaffold(
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (subject, time) in [
                    ('高数', '2026-12-22 09:00~11:00'),
                    ('计算机科学与技术专业综合实践能力测试', '2026-12-25 14:10–15:50'),
                    ('数据结构', '2026-12-20 13:30~15:30'),
                    ('大学英语', ''),
                  ])
                    SchoolExamRow(
                      ScheduledExam.fromRow({
                        'title': subject,
                        'fields': [
                          {'name': '时间', 'value': time},
                          {'name': '场地', 'value': '教学楼 201'},
                          if (subject == '高数') {'name': '座位号', 'value': '12'},
                        ],
                      }),
                      now: now,
                    ),
                ],
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        final seat = paragraph(t, '座位 12');
        final boxes = seat.getBoxesForSelection(
          const TextSelection(baseOffset: 0, extentOffset: 5),
        );
        expect(boxes.map((box) => box.top).toSet(), hasLength(1));
        for (final field in [
          '09:00~11:00',
          '14:10–15:50',
          '13:30~15:30',
          '时间待公布',
          '2026年12月22日',
          '2026年12月25日',
        ]) {
          final item = find.text(field);
          expect(
            t.getTopRight(item).dx,
            closeTo(width - 16, .1),
            reason: field,
          );
          expect(t.widget<Text>(item).textAlign, TextAlign.end);
        }
        final chips = find.byType(ExamTimeBadge);
        expect(chips, findsNWidgets(2));
        for (var i = 0; i < 2; i++) {
          expect(t.getTopRight(chips.at(i)).dx, closeTo(width - 16, .1));
        }
        expect(t.takeException(), isNull);
      }
    }
  });

  testWidgets('考试和首页在深色下随主题变化，单独指定的强调色和底色仍然生效', (t) async {
    for (final zone in [ColorZone.exams, ColorZone.countdown]) {
      for (final seed in [Colors.teal, Colors.indigo]) {
        final scheme = ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        );
        for (final custom in [false, true]) {
          final design = custom
              ? const WikiDesign().paint(
                  zone,
                  const AreaStyle(
                    mode: SurfaceMode.custom,
                    background: 0x141832,
                    accent: 0x4ed7c5,
                  ),
                )
              : const WikiDesign();
          await t.pumpWidget(
            MaterialApp(
              theme: ThemeData(colorScheme: scheme),
              home: WikiStyle(
                look: WikiLook.liquid,
                design: design,
                child: Scaffold(
                  body: ExamTimeBadge(const Duration(days: 4), zone: zone),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          final badge = find.byType(ExamTimeBadge);
          final box = t.widget<DecoratedBox>(
            find
                .descendant(of: badge, matching: find.byType(DecoratedBox))
                .first,
          );
          final fill = (box.decoration as BoxDecoration).color!;
          expect(
            fill,
            custom ? const Color(0xff4ed7c5) : scheme.primaryContainer,
          );
          final ink = t.widget<Text>(find.text('还有 4 天')).style!.color!;
          expect(contrastRatio(ink, fill), greaterThanOrEqualTo(4.5));
          if (custom)
            expect(
              design.resolve(zone, scheme, fill: scheme.surface).fill,
              const Color(0xff141832),
            );
        }
      }
    }
  });

  testWidgets('首页展开后隐藏箭头，倒计时靠右，复用明细且不横向揭字', (t) async {
    final now = DateTime.utc(2026, 12, 21);
    const hours = ['09:00~11:00', '14:00~15:30', '10:00~12:00'];
    final records = [
      for (final (i, time) in hours.indexed)
        ScheduledExam.fromRow({
          'title': ['高等数学', '线性代数', '计算机科学与技术专业综合实践能力测试'][i],
          'fields': [
            {'name': '时间', 'value': '2026-12-${22 + i} $time'},
            {'name': '场地', 'value': '教学楼 10$i'},
          ],
        }),
    ];
    for (final scale in [1.0, 2.0]) {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 1500);
      addTearDown(t.view.reset);
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      Future<void> show(List<ScheduledExam> exams) => t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                ArchiveBatch(
                  child: HomeExamAgenda(now: now, syncing: false, exams: exams),
                ),
              ],
            ),
          ),
        ),
      );
      await show(records);
      await t.pumpAndSettle();
      final details = find.text(hours.last, skipOffstage: false);
      expect(details, findsNothing);
      await t.tap(find.text('共 3 场'));
      await t.pump();
      await t.pumpAndSettle();
      final saved = t.element(details);
      final originalRow = t.widget(find.byType(ExamDetails).last);
      expect(find.byIcon(Icons.keyboard_arrow_up), findsNothing);
      expect(find.byIcon(Icons.keyboard_arrow_down), findsNothing);
      expect(
        find.descendant(
          of: find.byType(HomeExamAgenda),
          matching: find.byType(ArchiveReveal),
        ),
        findsNothing,
      );
      for (final time in hours) {
        expect(t.getTopRight(find.text(time)).dx, closeTo(320, .1));
      }
      for (final badge in find.byType(ExamTimeBadge).evaluate()) {
        expect(t.getTopRight(find.byWidget(badge.widget)).dx, closeTo(320, .1));
      }
      await t.tap(find.text('收起考试安排'));
      await t.pumpAndSettle();
      expect(find.text(hours.last), findsNothing);
      expect(t.element(details), same(saved));
      await t.tap(find.text('共 3 场'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 60));
      expect(t.element(details), same(saved));
      expect(
        find.descendant(
          of: find.byType(HomeExamAgenda),
          matching: find.byType(ArchiveReveal),
        ),
        findsNothing,
      );
      expect(t.widget(find.byType(ExamDetails).last), same(originalRow));
      await t.pumpAndSettle();
      await show([records.first]);
      await t.pumpAndSettle();
      expect(details, findsNothing);
      expect(find.text(hours.first), findsOneWidget);
      await show([]);
      await t.pumpAndSettle();
      expect(find.text(hours.first, skipOffstage: false), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('首页只有一场考试也能展开到完整日期和起止时间，再平滑收回', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 340,
            child: HomeExamAgenda(
              now: DateTime.utc(2026, 12, 21),
              syncing: false,
              exams: [
                ScheduledExam.fromRow({
                  'title': '高等数学',
                  'fields': [
                    {'name': '时间', 'value': '2026-12-24 13:00~14:40'},
                    {'name': '场地', 'value': '教学楼 101'},
                  ],
                }),
              ],
            ),
          ),
        ),
      ),
    );
    final panel = find.byKey(const ValueKey('home-exam-content'));
    final collapsed = t.getSize(panel).height;
    expect(find.text('12月24日 13:00'), findsOneWidget);
    final arrow = find.byIcon(Icons.keyboard_arrow_down);
    final hold = await t.startGesture(t.getCenter(arrow));
    await t.pump(const Duration(milliseconds: 120));
    await t.pump(const Duration(milliseconds: 120));
    final touch = t.widget<InkWell>(
      find.ancestor(of: arrow, matching: find.byType(InkWell)).first,
    );
    expect(touch.splashFactory, same(NoSplash.splashFactory));
    expect(
      touch.overlayColor?.resolve({WidgetState.pressed}),
      Colors.transparent,
    );
    final spot = t.widget<DecoratedBox>(
      find.byKey(const ValueKey('exam-arrow')),
    );
    expect((spot.decoration as BoxDecoration).shape, BoxShape.circle);
    final start = t.getTopRight(find.byType(ExamTimeBadge)).dx;
    await hold.up();
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    final middle = t.getSize(panel).height;
    final moving = t.getTopRight(find.byType(ExamTimeBadge)).dx;
    expect(moving, inExclusiveRange(start, 340));
    expect(arrow, findsNothing);
    expect(find.byIcon(Icons.keyboard_arrow_up), findsNothing);
    expect(find.byType(WikiSwap), findsNothing);
    await t.pumpAndSettle();
    expect(find.text('13:00~14:40'), findsOneWidget);
    expect(find.text('2026年12月24日'), findsOneWidget);
    expect(middle, inExclusiveRange(collapsed, t.getSize(panel).height));
    expect(t.getTopRight(find.byType(ExamTimeBadge)).dx, closeTo(340, .01));
    final full = t.getSize(panel).height;
    await t.tap(find.text('高等数学'));
    await t.pumpAndSettle();
    expect(t.getSize(panel).height, full);
    await t.tap(find.text('收起考试安排'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    expect(t.getSize(panel).height, inExclusiveRange(collapsed, full));
    await t.pumpAndSettle();
    expect(arrow, findsOneWidget);
    expect(t.getSize(panel).height, closeTo(collapsed, .01));
  });

  testWidgets('窄屏和大字下保留完整短句，已开考原地展开且按压只在圆角行内', (t) async {
    final messenger = t.binding.defaultBinaryMessenger;
    final now = DateTime.now();
    messenger.setMockMethodCallHandler(platform, (call) async {
      if (call.method != 'loadCountdowns') return null;
      return jsonEncode([
        for (final delta in [-1, 1])
          {
            'name': delta < 0 ? '大学物理' : '概率统计',
            'note': '教学楼 201',
            'startsAt': now.add(Duration(hours: delta)).millisecondsSinceEpoch,
          },
      ]);
    });
    addTearDown(() => messenger.setMockMethodCallHandler(platform, null));
    final store = _CountdownStore()
      ..initialized = true
      ..token = 'local'
      ..examSchedule = [
        ScheduledExam.personal(
          '线性代数',
          now.add(const Duration(minutes: 43)),
          '教三楼 402',
        ),
        ScheduledExam.personal(
          '计算机基础',
          now.subtract(const Duration(days: 1)),
          '',
        ),
        ScheduledExam.fromRow({'title': '模拟电路'}),
      ];
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 1600);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    for (final factor in [1.0, 2.0]) {
      await t.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(320, 1600),
              textScaler: TextScaler.linear(factor),
            ),
            child: WikiStyle(
              look: WikiLook.liquid,
              child: CountdownPage(store: store),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      for (final s in ['线性代数', '已开考 1 门', '2 门待考', '1 门时间待确认', '已到时间', '分钟']) {
        final p = paragraph(t, s);
        final boxes = p.getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: s.length),
        );
        expect(boxes.map((b) => b.top).toSet(), hasLength(1), reason: s);
      }
      expect(find.byType(ExpansionTile), findsNothing);
      expect(find.byIcon(Icons.hourglass_bottom_rounded), findsNothing);
      final rows = find.byType(ExamDetails);
      for (final row in rows.evaluate()) {
        final timing = find.descendant(
          of: find.byWidget(row.widget),
          matching: find.byKey(const ValueKey('exam-timing')),
        );
        expect(t.getTopRight(timing).dx, closeTo(288, .2));
      }
      final header = find.text('已开考 1 门');
      final ink = t.widget<InkWell>(
        find.ancestor(of: header, matching: find.byType(InkWell)).first,
      );
      expect(ink.borderRadius, isNotNull);
      final mask = t.widget<Material>(
        find.ancestor(of: header, matching: find.byType(Material)).first,
      );
      expect(mask.clipBehavior, Clip.antiAlias);
      expect(mask.borderRadius, ink.borderRadius);
      expect(find.text('计算机基础'), findsNothing);
      final pane = find.byType(WikiSwap);
      final start = t.getSize(pane).height;
      await t.tap(header);
      await t.pump();
      await t.pump(const Duration(milliseconds: 70));
      final mid = t.getSize(pane).height;
      await t.pumpAndSettle();
      expect(mid, greaterThan(start));
      expect(mid, lessThan(t.getSize(pane).height));
      final past = t.element(find.text('计算机基础'));
      await t.tap(header);
      await t.pumpAndSettle();
      expect(find.text('计算机基础'), findsNothing);
      expect(t.element(find.text('计算机基础', skipOffstage: false)), same(past));
      await t.tap(header);
      await t.pumpAndSettle();
      expect(t.element(find.text('计算机基础')), same(past));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    }
    store.dispose();
  });

  testWidgets('无需登录即可添加倒计时，重新打开后可编辑和删除', (t) async {
    final messenger = t.binding.defaultBinaryMessenger;
    var storage = '[]';
    messenger.setMockMethodCallHandler(platform, (call) async {
      if (call.method == 'loadCountdowns') return storage;
      if (call.method == 'saveCountdowns') storage = call.arguments as String;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(platform, null));
    Future<void> mount() async {
      await t.pumpWidget(const MaterialApp(home: CountdownPage()));
      await t.pumpAndSettle();
    }

    Future<void> tap(String text) async {
      await t.tap(find.text(text).last);
      await t.pumpAndSettle();
    }

    await mount();
    await tap('添加倒计时');
    await t.enterText(find.byType(TextFormField).first, '物理');
    await tap('保存');
    expect(find.text('选择考试时间后再保存'), findsOneWidget);
    await tap('选择考试时间');
    await tap('OK');
    await tap('OK');
    await t.enterText(find.byType(TextFormField).last, '教学楼 201');
    await tap('保存');
    expect(find.text('1 门待考'), findsOneWidget);
    expect((jsonDecode(storage) as List).single['name'], '物理');

    await t.pumpWidget(const SizedBox());
    await mount();
    expect(find.text('物理'), findsOneWidget);
    expect(find.text('教学楼 201'), findsOneWidget);
    await tap('物理');
    await t.enterText(find.byType(TextFormField).first, '大学物理');
    await tap('保存');
    expect(find.text('大学物理'), findsOneWidget);
    await t.tap(find.byTooltip('倒计时选项'));
    await t.pumpAndSettle();
    await tap('删除');
    await tap('删除');
    expect(find.text('0 门待考'), findsOneWidget);
    expect(storage, '[]');
    await t.pumpWidget(const SizedBox());
  });
}
