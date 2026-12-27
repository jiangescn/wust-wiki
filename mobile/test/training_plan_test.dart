import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/foundation/academic_parsers.dart';
import 'package:wust_wiki/native_pages.dart';
import 'package:wust_wiki/training_plan.dart';
import 'package:wust_wiki/training_plan_view.dart';

import 'foundation/academic_fixtures.dart';
import 'plan_fixture.dart';

class _Store extends AcademicStore {
  int calls = 0;
  bool unavailable = false;
  @override
  Future<Json> queryService(String resource, {Json options = const {}}) async {
    expect(resource, 'training-plan');
    calls++;
    if (unavailable) throw const FormatException('示例未登录');
    return planFixture();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('折叠重复的整段双语方案，保留各栏独有的文字和表格', () {
    final cover = [
      '示例学院本科教学文件',
      '示例专业本科培养方案',
      'Training plan for the sample programme',
      '一、专业介绍',
      '示例专业的介绍。' * 18,
      ('Students practise technical writing and problem solving. ' * 10).trim(),
      '二、培养目标',
      '课程和实践环节的培养目标说明。' * 8,
    ];
    final groups = [
      '一、培养目标',
      ...cover,
      '第一栏独有说明',
      '二、培养要求',
      ...cover,
      '第二栏独有说明',
      '三、专业特色',
      ...cover,
      '第三栏独有说明',
    ];
    final page = planFixture();
    (page['blocks'] as List).insertAll(0, <Json>[
      for (final line in groups) {'type': 'paragraph', 'text': line},
    ]);
    final plan = TrainingPlan.fromResult(page);
    final text = plan.notes.map((p) => p.text).toList();
    expect(text.take(cover.length + 6), [
      '一、培养目标',
      ...cover,
      '第一栏独有说明',
      '二、培养要求',
      '第二栏独有说明',
      '三、专业特色',
      '第三栏独有说明',
    ]);
    expect(text.where((t) => t == '一、专业介绍'), hasLength(1));
    expect(plan.courses.single.rows, hasLength(32));
    expect(plan.notes.where((b) => b.table != null), hasLength(1));
  });

  test('Word 英文空白丢失且分段不同，只保留完整开篇和新章节', () {
    final first = [
      '联合培养项目',
      '示例专业本科培养方案',
      'Academic Plan and Curriculum for Students',
      '一、专业介绍',
      'This programme supports team projects. ' * 10,
      'I. Background of Program',
      'Applications are welcome.',
      '二、培养目标',
      '具备组织、表达和沟通能力。' * 6,
      '1. 能使用合适的工具。',
    ];
    final copy = [
      ...first.take(2),
      'AcademicPlanandCurriculumfor Students',
      first[3],
      'Thisprogrammesupportsteamprojects.' * 6,
      'Thisprogrammesupportsteamprojects.' * 4,
      'I.Background ofProgramApplicationsarewelcome.',
      ...first.skip(7),
    ];
    final parts = [
      '一、培养目标',
      ...first,
      '二、详细说明',
      ...copy,
      'II. Objectives',
      '独有的正文',
    ].map(PlanPart.text).toList();
    final plan = TrainingPlan.forReading([], parts);
    expect(plan.notes.map((n) => n.text), [
      '一、培养目标',
      ...first,
      '二、详细说明',
      'II. Objectives',
      '独有的正文',
    ]);
    final different = List.of(parts);
    different[different.length - 4] = const PlanPart.text('培养目标发生变化。');
    expect(TrainingPlan.forReading([], different).notes, different);
    final extra = [
      ...parts.take(parts.length - 3),
      const PlanPart.text('1. 能使用合适的工具。还有一行不同的说明。'),
    ];
    expect(TrainingPlan.forReading([], extra).notes.last.text, extra.last.text);
  });

  test('标题相同但内容不同、分隔附表、反复出现的小标题均原样保留', () {
    final intro = [
      const PlanPart.text('本科生培养方案'),
      const PlanPart.text('一、专业介绍'),
      PlanPart.text('国际交流与专业概况。' * 45),
      const PlanPart.text('二、培养目标'),
      PlanPart.text('实际目标的说明。' * 20),
    ];
    final appendix = PlanPart.grid(
      PlanTable(
        ['说明'],
        [
          ['文字'],
        ],
      ),
    );
    final modified = [...intro]..[2] = PlanPart.text('不同方向的介绍。' * 50);
    final changedYear = [...intro]..[0] = const PlanPart.text('2026 本科生培养方案');
    final changedGoal = [...intro]..[4] = PlanPart.text('另一项目。' * 35);
    for (final next in [
      [appendix, ...intro],
      modified,
      changedYear,
      changedGoal,
    ]) {
      final lines = [...intro, ...next, ...intro.skip(1)];
      final plan = TrainingPlan.forReading([], lines);
      expect(plan.notes, lines);
    }
    final repeated = [
      for (var i = 0; i < 12; i++) ...[
        const PlanPart.text('培养方案'),
        const PlanPart.text('一、专业介绍'),
        const PlanPart.text('二、培养目标'),
        const PlanPart.text('共同要求'),
      ],
    ];
    expect(TrainingPlan.forReading([], repeated).notes, repeated);
  });
  setUpAll(() async {
    await nativeData;
  });
  test(
    'Word tables use the most specific heading and keep prose and other grids',
    () {
      final plan = TrainingPlan.fromResult(planFixture());
      final grid = plan.courses.single;
      expect(grid.rows.length, 32);
      expect(grid.columns.skip(8), [
        '讲课学时',
        '实验学时',
        '上机学时',
        '课外实践',
        '总学时',
        '开设学期',
      ]);
      expect(grid.order.take(4).map((i) => grid.columns[i]), [
        '课程名称',
        '学分',
        '开设学期',
        '完成情况',
      ]);
      expect(grid.filter('demo-102', null).single[grid.name], '大学英语');
      expect(grid.filter('  高 等 数 学 ', '1').single[grid.code], 'DEMO-101');
      expect(grid.filter('高等数学', '2'), isEmpty);
      expect(grid.terms, ['1', '2', '3', '4', '5', '6', '7', '8']);
      expect(plan.notes.where((e) => e.table != null), hasLength(1));
      expect(plan.notes.any((e) => e.text.contains('课程设置总表')), isFalse);
      expect(plan.notes.last.text, contains('更多示例'));
    },
  );
  test('Word 导出缺少标签空格，附表仍保留空列和勾号的原始位置', () {
    final plan = TrainingPlan.fromResult(
      parseAcademicTrainingPlan('''
    <html><body><pstyle="font-family:Calibri">培养方案</p>
    <pstyle="font-family:Calibri">培养目标与毕业要求对应表</p>
    <tableclass="MsoNormalTable">
    <trstyle="height:20px"><td></td><tdwidth="80">培养目标1</td><td>培养目标2</td></tr>
    <tr><tdstyle="width:50px"><pstyle="font-size:14px">毕业要求1</p></td><td></td><td>√</td></tr>
    <tr><td>毕业要求2</td><td>√</td><td></td></tr>
    </table>
    <p>课程设置总表</p>
    <tableborder="1"><tr><td>课程编号</td><td>课程名称</td><td>学分</td><td>开设学期</td></tr>
    <tr><td>CS101</td><td>示例课</td><td>2</td><td>2</td></tr></table>
    <p>说明文字</p></body></html>'''),
    );
    final extra = plan.notes.singleWhere((b) => b.table != null).table!;
    expect(extra.rows[1], ['毕业要求1', '', '√']);
    expect(extra.rows[2], ['毕业要求2', '√', '']);
    expect(plan.courses.single.rows.single, ['CS101', '示例课', '2', '2']);
    expect(plan.notes.last.text, '说明文字');
    expect(plan.notes.any((b) => b.text == '√'), isFalse);
  });

  test(
    'a repaired Word mxh table stays a document with its additional grids',
    () {
      final result = parseAcademicTrainingPlan(academicMixedPlanFixture);
      final plan = TrainingPlan.fromResult(result);
      final table = plan.courses.single;
      expect(table.columns, ['课程编号', '课程名称', '学分', '讲课学时', '实验学时', '开设学期']);
      expect(table.rows.first, ['TEST01', '示例课程', '3', '32', '16', '1']);
      expect(table.summary(table.rows.last), isTrue);
      expect(table.filter('', '1'), hasLength(1));
      expect(plan.notes.where((e) => e.table != null).single.table!.rows.last, [
        '',
        '√',
      ]);
      expect(plan.notes.last.text, '总表后还有专业说明');
    },
  );

  test('legacy mxh resolves grouped, empty and repeated headings without losing data', () {
    const html = '''
      <table id="dataList"><caption>合成培养方案</caption><tr><td>
      <table id="mxh"><thead>
      <tr><th rowspan="2">课程编号</th><th rowspan="2">课程名称</th>
      <th rowspan="2">学分</th><th colspan="2">学时分类</th>
      <th rowspan="2">开设学期</th><th rowspan="2"></th>
      <th rowspan="2">备注</th><th rowspan="2">备注</th></tr>
      <tr><th>讲课学时</th><th>实验学时</th></tr></thead>
      <tbody>
      <tr><td>T01</td><td>甲课程</td><td>3</td><td>32</td><td>16</td><td>1,2</td><td>附录</td><td>上</td><td>下</td></tr>
      <tr><td>T02</td><td>乙课程</td><td>1</td><td>16</td><td>0</td><td>2</td><td></td><td></td><td></td></tr>
      <tr><td colspan="2">合计</td><td>4</td><td>48</td><td>16</td><td colspan="4"></td></tr>
      </tbody></table></td></tr></table>
    ''';
    final source = parseAcademicTrainingPlan(html);
    final table = TrainingPlan.fromResult(source).courses.single;
    expect(table.columns, [
      '课程编号',
      '课程名称',
      '学分',
      '讲课学时',
      '实验学时',
      '开设学期',
      '第 7 列',
      '备注',
      '备注 2',
    ]);
    expect(table.rows.first, [
      'T01',
      '甲课程',
      '3',
      '32',
      '16',
      '1,2',
      '附录',
      '上',
      '下',
    ]);
    expect(table.rows, hasLength(3));
    expect(table.summary(table.rows.last), isTrue);
    expect(table.terms, ['1', '2']);
    final filtered = TrainingPlan.fromResult(
      parseAcademicTrainingPlan(html, courseName: '甲', termID: '2'),
    );
    expect(filtered.courses.single.rows.single, table.rows.first);
    expect(
      () => parseAcademicTrainingPlan(
        html.replaceFirst('<td>3</td>', '<td>3?</td>'),
      ),
      throwsA(
        isA<AcademicParseException>().having(
          (e) => e.code,
          'code',
          'invalid_number',
        ),
      ),
    );
  });

  test('legacy rows keep all fields and rows with a multi-term course', () {
    final data = parseAcademicTrainingPlan(academicTrainingFixture());
    final table = TrainingPlan.fromResult(data).courses.single;
    expect(table.rows, hasLength(2));
    expect(table.columns, contains('类别'));
    expect(table.filter('乙', '2'), hasLength(1));
    final multi = PlanTable.parse([
      ['课程名称', '课程编号', '学分', '开设学期'],
      ['示例', '01', '1', '2，4、6'],
    ]);
    expect(multi.terms, ['2', '4', '6']);
    expect(multi.filter('', '4'), isNotEmpty);
    expect(
      TrainingPlan.fromResult({
        'blocks': [
          {
            'type': 'table',
            'grid': [
              [null],
              ['列', '值'],
            ],
          },
        ],
      }).notes.single.table!.rows,
      hasLength(2),
    );
  });
  testWidgets(
    'frozen header and first column survive drags, detail, search and switching sections',
    (t) async {
      t.view.physicalSize = const Size(360, 792);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TrainingPlanReader(TrainingPlan.fromResult(planFixture())),
          ),
        ),
      );
      await t.pumpAndSettle();
      Finder cell(int row, int col) =>
          find.byKey(ValueKey('plan-cell-$row-$col'));
      final first = t.getCenter(cell(1, 0)), head = t.getCenter(cell(0, 0));
      await t.drag(cell(2, 1), const Offset(-210, 0));
      await t.pumpAndSettle();
      expect(t.getCenter(cell(1, 0)), first);
      expect(cell(0, 4).hitTestable(), findsOneWidget);
      await t.drag(cell(2, 0), const Offset(0, -255));
      await t.pumpAndSettle();
      expect(t.getCenter(cell(0, 0)), head);
      final scrolled = t.getCenter(cell(9, 0));
      await t.tap(find.text('方案正文'));
      await t.pumpAndSettle();
      expect(find.text('一、培养目标'), findsOneWidget);
      await t.tap(find.text('附表 1'));
      await t.pumpAndSettle();
      expect(find.text('学分要求'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      await t.tap(find.text('课程设置总表'));
      await t.pumpAndSettle();
      expect(t.getCenter(cell(9, 0)), scrolled);
      await t.enterText(find.byKey(const ValueKey('plan-search')), 'DEMO-101');
      await t.pumpAndSettle();
      expect(find.text('高等数学'), findsOneWidget);
      await t.tap(cell(1, 0));
      await t.pumpAndSettle();
      expect(find.text('DEMO-101'), findsWidgets);
      expect(find.text('总学时'), findsWidgets);
      expect(t.takeException(), isNull);
    },
  );

  test('合并的小计只标注一次，不当作课程或学期，详情保留原始学期', () {
    final grid = PlanTable.parse([
      ['课程名称', '课程编号', '学分', '开设学期'],
      ['示例课', 'CS12', '2', '3,1,2,4,5,6,7,8'],
      ['小计', '小计', '2', '小计'],
    ]);
    expect(grid.terms, ['1', '2', '3', '4', '5', '6', '7', '8']);
    expect(grid.cell(grid.rows.first, 3), '1–8');
    expect(grid.value(grid.rows.first, 3), '3,1,2,4,5,6,7,8');
    expect(grid.filter('', null), hasLength(2));
    expect(grid.filter('小计', null), isEmpty);
    expect(grid.filter('', '1'), hasLength(1));
    expect(grid.cell(grid.rows.last, 1), isEmpty);
    expect(grid.cell(grid.rows.last, 2), '2');
  });

  testWidgets('表头缩放、双指缩放、拖动列宽、滚动锚点与还原', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 792);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TrainingPlanReader(TrainingPlan.fromResult(planFixture())),
        ),
      ),
    );
    await t.pumpAndSettle();
    Finder key(String name) => find.byKey(ValueKey('plan-$name'));
    Finder cell(int r, int c) => key('cell-$r-$c');
    String? scale() => t.widget<Semantics>(key('scale')).properties.value;
    Size painted(Finder node) => Size(
      t.getBottomRight(node).dx - t.getTopLeft(node).dx,
      t.getBottomRight(node).dy - t.getTopLeft(node).dy,
    );
    double pinned() => painted(cell(0, 0)).width;
    Future<void> select(String item) async {
      await t.tap(key('display'));
      await t.pumpAndSettle();
      await t.tap(key(item));
      await t.pumpAndSettle();
    }

    expect(find.textContaining('双指缩放'), findsNothing);
    expect(find.textContaining('共 32 门'), findsNothing);
    expect(find.text('100%'), findsNothing);
    final initial = pinned();
    expect(initial, closeTo(360 * .31, .5));
    final initialHeight = painted(cell(1, 1)).height;
    final header = t.getTopLeft(cell(0, 0));
    await t.drag(key('resize'), const Offset(-48, 0));
    await t.pumpAndSettle();
    expect(pinned(), lessThan(initial - 15));
    await select('zoom-reset');
    expect(pinned(), closeTo(initial, .01));
    await t.drag(cell(4, 0), const Offset(0, -256));
    await t.pumpAndSettle();
    final anchor = t.getTopLeft(cell(6, 0)).dy - t.getBottomLeft(cell(0, 0)).dy;
    await select('zoom-in');
    expect(scale(), '110%');
    expect(
      t.getTopLeft(cell(6, 0)).dy - t.getBottomLeft(cell(0, 0)).dy,
      closeTo(anchor * 1.1, 1),
    );
    expect(painted(cell(6, 0)).height, greaterThan(initialHeight));
    await select('zoom-out');
    expect(scale(), '100%');
    final center = t.getCenter(cell(10, 1));
    final a = await t.startGesture(center.translate(-48, 0), pointer: 21);
    final b = await t.startGesture(center.translate(48, 0), pointer: 22);
    await t.pump();
    for (int i = 0; i < 8; i++) {
      await a.moveBy(const Offset(-3, 0));
      await b.moveBy(const Offset(3, 0));
      await t.pump(const Duration(milliseconds: 16));
    }
    await a.up();
    await b.up();
    await t.pumpAndSettle();
    expect(scale(), '150%');
    expect(t.getTopLeft(cell(0, 0)), header);
    expect(t.getCenter(cell(10, 1)).dy, closeTo(center.dy, 3));
    expect(find.byType(BottomSheet), findsNothing);
    await t.tap(find.text('方案正文'));
    await t.pumpAndSettle();
    await t.tap(find.text('课程设置总表'));
    await t.pumpAndSettle();
    expect(scale(), '150%');
    await select('zoom-reset');
    expect(pinned(), closeTo(initial, .01));
    expect(painted(cell(10, 0)).height, closeTo(initialHeight, .01));
    await t.tap(cell(10, 0));
    await t.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  testWidgets('两指中点跟随、先拖再捏、缩到 10% 看全表、双击恢复及取消', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 792);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TrainingPlanReader(
            TrainingPlan.fromResult(planFixture(count: 62)),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    Finder key(String name) => find.byKey(ValueKey('plan-$name'));
    Finder cell(int r, int c) => key('cell-$r-$c');
    String? scale() => t.widget<Semantics>(key('scale')).properties.value;
    final header = t.getTopLeft(cell(0, 0));
    await t.drag(cell(3, 1), const Offset(-185, 0));
    await t.pumpAndSettle();
    await t.drag(cell(5, 0), const Offset(0, -256));
    await t.pumpAndSettle();
    final center = t.getCenter(cell(10, 4));
    final a = await t.startGesture(center.translate(-60, 0), pointer: 35);
    final b = await t.startGesture(center.translate(60, 0), pointer: 36);
    for (int i = 1; i <= 8; i++) {
      await a.moveBy(const Offset(-1, 2));
      await b.moveBy(const Offset(3, 2));
      await t.pump(const Duration(milliseconds: 16));
      expect(
        (t.getCenter(cell(10, 4)) - center.translate(i.toDouble(), i * 2.0))
            .distance,
        lessThan(.1),
      );
      expect(t.getTopLeft(cell(0, 0)), header);
    }
    await b.cancel();
    await a.up();
    await t.pumpAndSettle();
    expect(scale(), '127%');
    final c = await t.startGesture(const Offset(64, 490), pointer: 37);
    await c.moveBy(const Offset(0, -30));
    await c.moveBy(const Offset(0, -40));
    await t.pump();
    final d = await t.startGesture(const Offset(296, 420), pointer: 38);
    await c.moveTo(const Offset(176, 420));
    await d.moveTo(const Offset(184, 420));
    await t.pump();
    await c.up();
    await d.up();
    await t.pumpAndSettle();
    expect(scale(), '10%');
    expect(t.getTopLeft(cell(0, 0)), header);
    expect(t.getBottomRight(cell(62, 13)).dx, lessThan(360));
    expect(t.getBottomRight(cell(62, 13)).dy, lessThan(792));
    expect(find.byType(BottomSheet), findsNothing);
    Future<void> restore() async {
      await t.tapAt(const Offset(100, 240));
      await t.pump(const Duration(milliseconds: 80));
      await t.tapAt(const Offset(100, 240));
      await t.pumpAndSettle();
      expect(scale(), '100%');
      expect(find.byType(BottomSheet), findsNothing);
    }

    await restore();
    await t.tap(key('display'));
    await t.pumpAndSettle();
    await t.tap(key('fit'));
    await t.pumpAndSettle();
    expect(t.getBottomRight(cell(0, 13)).dx, closeTo(360, .1));
    await restore();
    await t.tap(cell(2, 1));
    await t.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('平板阅读正文时可随时看附表，单栏恢复原文顺序和滚动位置', (t) async {
    t.view.physicalSize = const Size(1280, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final example = TrainingPlan.fromResult(planFixture());
    final plan = TrainingPlan(example.courses, [
      ...example.notes,
      for (var i = 0; i < 60; i++) PlanPart.text('说明段落 $i'),
      const PlanPart.text('实践教学附表'),
      example.notes.firstWhere((part) => part.table != null),
    ]);
    await t.pumpWidget(
      MaterialApp(home: Scaffold(body: TrainingPlanReader(plan))),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('方案正文'));
    await t.pumpAndSettle();
    final list = find.byKey(const PageStorageKey('plan-prose'));
    final side = find.byKey(const PageStorageKey('plan-attachments'));
    final table = find.text('附表 1');
    expect(t.getRect(list).right, lessThanOrEqualTo(t.getRect(side).left));
    expect(find.text('实践教学附表'), findsOneWidget);
    expect(
      find.descendant(of: side, matching: find.text('实践课程')),
      findsNWidgets(2),
    );
    final offset = t.widget<ListView>(list).controller!;
    await t.drag(list, const Offset(0, -360));
    await t.pumpAndSettle();
    final saved = offset.offset;
    expect(saved, greaterThan(0));
    expect(table.hitTestable(), findsOneWidget);
    await t.tap(table);
    await t.pumpAndSettle();
    expect(find.text('学分要求'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(offset.offset, saved);
    t.view.physicalSize = const Size(600, 960);
    await t.pumpAndSettle();
    expect(side, findsNothing);
    expect(offset.offset, saved);
    offset.jumpTo(0);
    await t.pumpAndSettle();
    expect(
      t.getCenter(table).dy,
      greaterThan(t.getCenter(find.text('一、培养目标')).dy),
    );
    expect(
      t.getCenter(table).dy,
      lessThan(t.getCenter(find.text('四、毕业要求')).dy),
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('长中英文段落共享一个滚动区域，能滑到底、返回和连续切换', (t) async {
    t.view.physicalSize = const Size(1080, 2376);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final sample = TrainingPlan.fromResult(planFixture());
    final plan = TrainingPlan(sample.courses, [
      for (int i = 0; i < 6; i++) ...[
        PlanPart.text('第${i + 1}章 培养目标'),
        PlanPart.text('学生应能分析与设计，独立解决问题并参与实践。' * 11),
        PlanPart.text(
          'Learning outcomes and training objectives for this academic program. ' *
              11,
        ),
      ],
      ...sample.notes,
      const PlanPart.text('文末标记'),
    ]);
    await t.pumpWidget(
      MaterialApp(home: Scaffold(body: TrainingPlanReader(plan))),
    );
    await t.pumpAndSettle();
    final list = find.byKey(const PageStorageKey('plan-prose'));
    expect(
      find.byKey(const PageStorageKey('plan-prose'), skipOffstage: false),
      findsNothing,
    );
    final body = find.text('方案正文');
    final courses = find.text('课程设置总表');
    await t.tap(body);
    await t.pumpAndSettle();
    final scrollables = find.descendant(
      of: list,
      matching: find.byType(Scrollable),
    );
    expect(scrollables, findsOneWidget);
    expect(find.byType(SelectionArea), findsOneWidget);
    final p = t.state<ScrollableState>(scrollables).position;
    for (var i = 0; i < 6; i++) {
      final start = p.pixels;
      await t.dragFrom(const Offset(190, 640), const Offset(0, -410));
      await t.pumpAndSettle();
      expect(p.pixels, greaterThan(start));
    }
    final here = p.pixels;
    await t.tap(body);
    await t.pumpAndSettle();
    expect(p.pixels, here);
    await t.tap(courses);
    await t.pump(const Duration(milliseconds: 55));
    await t.tap(body);
    await t.pumpAndSettle();
    expect(p.pixels, here);
    await t.tap(courses);
    await t.pumpAndSettle();
    await t.tap(body);
    await t.pumpAndSettle();
    expect(t.state<ScrollableState>(scrollables).position, same(p));
    expect(p.pixels, here);
    await t.scrollUntilVisible(
      find.text('文末标记'),
      520,
      scrollable: scrollables,
      maxScrolls: 72,
    );
    await t.pumpAndSettle();
    expect(find.text('文末标记').hitTestable(), findsOneWidget);
    final end = p.pixels;
    await t.dragFrom(const Offset(190, 240), const Offset(0, 360));
    await t.pumpAndSettle();
    expect(p.pixels, lessThan(end));
    expect(t.takeException(), isNull);
  });

  for (final denied in [true, false]) {
    testWidgets(
      'personal plan opens first and directory always reachable (denied=$denied)',
      (t) async {
        final store = _Store()
          ..initialized = true
          ..unavailable = denied;
        await t.pumpWidget(
          const MaterialApp(home: Scaffold(body: Text('root'))),
        );
        unawaited(
          openNative(
            t.element(find.text('root')),
            store,
            '/study/status',
            '培养方案',
            selectTab: (_) {},
          ),
        );
        await t.pumpAndSettle();
        expect(store.calls, 1);
        expect(find.text('我的培养方案'), findsOneWidget);
        if (!denied) expect(find.text('课程设置总表'), findsOneWidget);
        await t.tap(find.text('所有培养方案'));
        await t.pumpAndSettle();
        expect(find.text('搜索专业或学院'), findsOneWidget);
        await t.pageBack();
        await t.pumpAndSettle();
        expect(store.calls, 1);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox.shrink());
        store.dispose();
      },
    );
  }
}
