import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/blog_surface.dart';
import 'package:wust_wiki/grade_statistics.dart';
import 'package:wust_wiki/grade_statistics_page.dart';
import 'package:wust_wiki/wiki_style.dart';

const _t1 = '2024-2025-1', _t2 = '2024-2025-2', _t3 = '2025-2026-1';

RecordData _row(
  String course,
  String term,
  Object point,
  Object credit,
  Object score,
) => {
  'code': course,
  'name': course,
  'term': term,
  'credit': credit,
  'point': point,
  'score': score,
};

final _rows = [
  _row('高等数学', _t3, '4.0', '3', '94'),
  _row('大学英语', _t1, '3.7', '1', '87'),
  _row('大学物理', _t2, '4', '3', '90'),
  _row('程序设计', _t2, '3.3', '1', '83'),
];

class _Grades extends AcademicStore {
  _Grades() {
    acceptCache({
      'schoolYear': '2025-2026',
      'semester': 1,
      'lessons': [],
    }, DateTime.now().millisecondsSinceEpoch + 60000);
    gradeCourses = _rows;
  }
  int requests = 0;
  @override
  bool get loggedIn => true;
  @override
  Future<void> init() async {}
  @override
  Future<Json> api(String action, String bearer, {String? resource}) async {
    requests++;
    return {
      'state': 'complete',
      'result': {'courses': _rows},
    };
  }
}

void main() {
  test('使用原始学分加权，按门数统计分布，年均值不平均各学期', () {
    final s = GradeStatistics(_rows);
    expect(s.gpa, (value: 3.875, count: 4, credits: 8.0));
    expect(s.score.value, 90.25);
    expect(s.semesters.map((p) => p.label(s.firstYear!)), [
      '大一上',
      '大一下',
      '大二上',
    ]);
    expect(s.semesters[1].average.value, closeTo(3.825, .000001));
    expect(s.schoolYears.first.average.value, 3.8);
    expect(s.byPoint.map((p) => p.point), [4.0, 3.7, 3.3]);
    expect(s.byPoint.first.courses.length, 2);
  });
  test('与计算器共用最新补重记录，歧义不猜测，无编号的课程各计一次', () {
    final repeat = {
      ..._row('英语', _t1, '4', '2', '95'),
      'attempt': '补考',
      'makeupTerm': _t3,
    };
    final s = GradeStatistics([
      _row('英语', _t1, 0, 2, 50),
      repeat,
      {...repeat},
      _row('冲突', _t2, 4, 3, 90),
      _row('冲突', _t2, 3, 3, 80),
      _row('', _t2, 2, 1, '70'),
      _row('', _t2, 0, 1, '39'),
    ]);
    expect(s.gpa, (value: 2.5, count: 3, credits: 4.0));
    expect(s.ambiguous, 1);
    expect(s.semesters.map((p) => p.label(s.firstYear!)), ['大一下', '大二上']);
    expect(s.semesters.last.courses, [repeat]);
    expect(s.byPoint.last.point, 0);
  });
  test('使用零绩点，区分等级成绩与无效学分，未知学期只计入总览', () {
    final s = GradeStatistics([
      _row('实验', '2023–2024 学年 第三学期', '4', '1.5', '优秀'),
      _row('体育', '未知', 0, 2, 0),
      _row('不计', '', 1, 0, 90),
      _row('无绩点', _t3, '—', 2, 100),
      _row('无成绩', _t2, 'NaN', 1, '—'),
      _row('错误', _t3, -1, 1, 120),
      _row('无学分', _t3, 3.5, 'Infinity', 83),
    ]);
    expect(s.gpa.value, closeTo(6 / 3.5, .000001));
    expect(s.gpa.count, 2);
    expect(s.score, (value: 50.0, count: 2, credits: 4.0));
    expect(s.unknownTerm, 1);
    expect(s.semesters.single.semester, 3);
    expect(GradeStatistics([]).gpa.value, isNull);
  });

  testWidgets('从筛选后成绩进入全部学期，点环图及柱形，返回保留搜索且无新请求', (t) async {
    final store = _Grades();
    addTearDown(store.dispose);
    await t.pumpWidget(MaterialApp(home: AcademicQuery(store, 'grades')));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '高等');
    await t.tap(find.byTooltip('图表统计'));
    await t.pumpAndSettle();
    expect(find.text('图表统计'), findsOneWidget);
    expect(find.text('3.875'), findsOneWidget);
    expect(find.text('90.250'), findsOneWidget);
    expect(find.text('50.0%'), findsOneWidget);
    final ring = t.getRect(find.byKey(const ValueKey('grade-ring')));
    await t.tapAt(ring.center + Offset(.39 * ring.width, 0));
    await t.pumpAndSettle();
    expect(find.text('绩点 4.0'), findsWidgets);
    expect(find.text('高等数学'), findsOneWidget);
    expect(find.text('大学物理'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    for (final (id, content) in [
      ('point-3.7', '大学英语'),
      ('period-2024-2', '2024–2025 学年 · 第 2 学期'),
      ('period-2024-year', '2024–2025 学年'),
    ]) {
      final item = find.byKey(ValueKey('grade-$id'));
      await t.ensureVisible(item);
      await t.pumpAndSettle();
      await t.tap(item);
      await t.pumpAndSettle();
      expect(find.text(content), findsWidgets);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
    }
    await t.tap(find.byTooltip('统计说明'));
    await t.pumpAndSettle();
    expect(find.textContaining('按学分加权'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('高等'), findsOneWidget);
    expect(find.text('94'), findsOneWidget);
    expect(find.text('87'), findsNothing);
    expect(store.requests, 0);
  });

  for (final (size, scale, look) in [
    (const Size(320, 640), 2.0, WikiLook.classic),
    (const Size(390, 844), 1.0, WikiLook.liquid),
    (const Size(844, 390), 1.3, WikiLook.expressive),
    (const Size(1280, 800), 1.0, WikiLook.expressive),
  ]) {
    testWidgets('多学期图表布局和滚动 $size ×$scale $look', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final rows = [
        for (int i = 0; i < 12; i++)
          _row(
            '长课程名称$i',
            '${2020 + i ~/ 2}-${2021 + i ~/ 2}-${i % 2 + 1}',
            (i * 3 % 40) / 10,
            '2.5',
            '86',
          ),
      ];
      await t.pumpWidget(
        WikiStyle(
          look: look,
          design: const WikiDesign().paint(
            ColorZone.grades,
            const AreaStyle(
              mode: SurfaceMode.custom,
              background: 0x1A2233,
              accent: 0x37E8A8,
            ),
          ),
          child: MaterialApp(
            theme: ThemeData.dark(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale),
                disableAnimations: true,
              ),
              child: child!,
            ),
            home: GradeStatisticsPage(rows),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final top = t.getTopLeft(find.text('绩点分布'));
      final period = t.getTopLeft(find.text('学期绩点'));
      if (size.width >= 1000) {
        expect(period.dx, greaterThan(top.dx));
      } else {
        expect(period.dy, greaterThan(top.dy));
      }
      final last = find.byKey(const ValueKey('grade-period-2025-2'));
      await t.ensureVisible(last);
      await t.pumpAndSettle();
      await t.tap(last);
      await t.pumpAndSettle();
      expect(find.text('长课程名称11'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  for (final (size, scale, look, buckets, length) in [
    (const Size(1100, 752), 1.0, WikiLook.liquid, 6, 3),
    (const Size(1280, 800), 1.2, WikiLook.classic, 1, 1),
    (const Size(1024, 700), 1.0, WikiLook.expressive, 12, 12),
    (const Size(940, 618), 1.24, WikiLook.liquid, 5, 12),
    (const Size(1366, 820), 1.4, WikiLook.expressive, 11, 10),
    (const Size(853, 440), 1.0, WikiLook.classic, 3, 8),
  ]) {
    testWidgets('平板统计双栏上下边界对齐 $size · $buckets 档 $length 学期', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final rows = [
        for (int i = 0; i < 24; i++)
          _row(
            '课程$i',
            '${2020 + (i % length) ~/ 2}-${2021 + (i % length) ~/ 2}-${i % length % 2 + 1}',
            (40 - (i % buckets) * 2) / 10,
            2,
            86,
          ),
      ];
      await t.pumpWidget(
        WikiStyle(
          look: look,
          child: MaterialApp(
            theme: look == WikiLook.classic
                ? classicTheme(Brightness.light)
                : ThemeData.dark(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: GradeStatisticsPage(rows),
          ),
        ),
      );
      await t.pumpAndSettle();
      Rect panel(String title) => t.getRect(
        find.ancestor(of: find.text(title), matching: find.byType(BlogPanel)),
      );
      final summary = panel('平均学分绩点'), ring = panel('绩点分布');
      final semesters = panel('学期绩点'), years = panel('学年绩点');
      expect(summary.top, closeTo(semesters.top, .01));
      expect(ring.bottom, closeTo(years.bottom, .01));
      expect(
        ring.top - summary.bottom,
        closeTo(years.top - semesters.bottom, .01),
      );
      expect(semesters.height, closeTo(years.height, .01));
      expect(summary.width, closeTo(semesters.width, .01));
      expect(t.takeException(), isNull);
      final last = find.byKey(
        ValueKey(
          'grade-period-${2020 + (length - 1) ~/ 2}-${(length - 1) % 2 + 1}',
        ),
      );
      await t.ensureVisible(last);
      await t.pumpAndSettle();
      await t.tap(last);
      await t.pumpAndSettle();
      expect(find.text('课程${length - 1}'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(panel('绩点分布').bottom, closeTo(panel('学年绩点').bottom, .01));
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('暂无成绩时保持返回和说明可用，不绘制伪零分', (t) async {
    await t.pumpWidget(MaterialApp(home: GradeStatisticsPage([])));
    await t.pumpAndSettle();
    expect(find.text('—'), findsNWidgets(2));
    expect(find.textContaining('暂无可统计的绩点'), findsOneWidget);
    expect(find.byKey(const ValueKey('grade-ring')), findsNothing);
  });
}
