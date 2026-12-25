import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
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
    await t.tap(find.text('高等数学'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    final middle = t.getSize(panel).height;
    await t.pumpAndSettle();
    expect(find.text('13:00~14:40'), findsOneWidget);
    expect(find.text('2026年12月24日'), findsOneWidget);
    expect(middle, inExclusiveRange(collapsed, t.getSize(panel).height));
    await t.tap(find.text('高等数学'));
    await t.pumpAndSettle();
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
        final p = t.renderObject<RenderParagraph>(find.text(s));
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
      expect(find.text('计算机基础'), findsOneWidget);
      await t.tap(header);
      await t.pumpAndSettle();
      expect(find.text('计算机基础'), findsNothing);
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
