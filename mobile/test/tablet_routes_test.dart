import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/course_editor.dart';
import 'package:wust_wiki/course_grade_stats_page.dart';
import 'package:wust_wiki/course_style_editor.dart';
import 'package:wust_wiki/foundation_service_page.dart';
import 'package:wust_wiki/grade_results.dart';
import 'package:wust_wiki/grade_selection.dart';
import 'package:wust_wiki/local_academic.dart';
import 'package:wust_wiki/native_pages.dart';
import 'package:wust_wiki/responsive_layout.dart';
import 'package:wust_wiki/wiki_design.dart';
import 'package:wust_wiki/wiki_select.dart';

import 'tablet_examples.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => await nativeData);
  const horizontal = Size(1280, 800);
  const vertical = Size(600, 960);
  late TabletSampleStore store;
  setUp(() {
    store = TabletSampleStore();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(platform, (_) async => null);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(platform, null);
    store.dispose();
  });

  Future<void> show(
    WidgetTester t,
    Widget page, {
    Size size = horizontal,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetViewInsets);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(MaterialApp(home: page));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  Future<void> resize(
    WidgetTester t,
    Size size, {
    double scale = 1,
    double keyboard = 0,
  }) async {
    t.view.physicalSize = size;
    t.view.viewInsets = FakeViewPadding(bottom: keyboard);
    t.platformDispatcher.textScaleFactorTestValue = scale;
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  void paired(WidgetTester t, Finder left, Finder right) {
    final a = t.getRect(left), b = t.getRect(right);
    expect(a.right, lessThan(b.left));
    expect((a.center.dy - b.center.dy).abs(), lessThan(42));
  }

  Future<void> hit(WidgetTester t, Finder target) async {
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  Widget tool(String path) => NativePage(store, path, '工具', selectTab: (_) {});
  Widget service(String name) =>
      FoundationServicePage(store: store, resource: name, title: name);

  testWidgets('周边地图点选侧边地点，窄窗自动沿用同一地点，放宽后高亮不丢', (t) async {
    await show(t, tool('/life/nearby'));
    final place = find.byKey(const ValueKey('nearby-place-1'));
    await hit(t, place);
    expect(t.widget<ListTile>(place).selected, isTrue);
    await resize(t, vertical);
    expect(place, findsNothing);
    expect(
      t.widget<WikiSelect<String>>(find.byType(WikiSelect<String>)).value,
      '1',
    );
    await resize(t, const Size(390, 844), scale: 2);
    expect(place, findsNothing);
    await resize(t, horizontal);
    expect(t.widget<ListTile>(place).selected, isTrue);
    await t.pumpWidget(const SizedBox.shrink());
  });

  for (final path in [
    '成绩',
    '/tools/contests',
    '/study/status',
    '/navigation',
    '/tools/dorm',
  ]) {
    testWidgets('$path 横屏低窗口弹出软键盘时仍可搜索或输入', (t) async {
      await show(
        t,
        path == '成绩'
            ? Scaffold(
                appBar: AppBar(),
                body: GradeResults(
                  store.gradeCourses!,
                  currentTerm: tabletTerm,
                ),
              )
            : tool(path),
      );
      final field = find.byType(TextField).first;
      await t.enterText(field, '1');
      await resize(t, const Size(844, 390), scale: 1.15, keyboard: 210);
      expect(t.getRect(field).center.dy, lessThan(180));
      expect(
        t
            .widget<EditableText>(find.byType(EditableText).first)
            .focusNode
            .hasFocus,
        isTrue,
      );
      await resize(t, const Size(680, 344), scale: 1.3, keyboard: 200);
      expect(t.getRect(field).center.dy, lessThan(144));
      await resize(t, horizontal);
      expect(
        t.widget<EditableText>(find.byType(EditableText).first).controller.text,
        '1',
      );
    });
  }

  testWidgets('成绩按行成对，筛选、课程展开和大字号退回保持正确课程', (t) async {
    await show(
      t,
      Scaffold(
        body: GradeResults(store.gradeCourses!, currentTerm: tabletTerm),
      ),
    );
    final first = find.text('高等数学'), second = find.text('大学物理');
    paired(t, first, second);
    await hit(t, second);
    expect(find.textContaining('DEMO-2'), findsOneWidget);
    await resize(t, vertical);
    expect(t.getCenter(first).dy, lessThan(t.getCenter(second).dy));
    expect(find.textContaining('DEMO-2'), findsOneWidget);
    await resize(t, horizontal);
    await t.enterText(find.byType(TextField), '英语');
    await t.pumpAndSettle();
    expect(find.text('大学英语'), findsOneWidget);
    expect(find.text('1 门课程'), findsOneWidget);
    await resize(t, horizontal, keyboard: 310);
    await resize(t, horizontal, scale: 2);
    expect(find.text('英语'), findsOneWidget);
    await hit(t, find.byTooltip('清空搜索'));
    expect(t.getCenter(first).dy, lessThan(t.getCenter(second).dy));
    await resize(t, const Size(900, 560));
    paired(t, first, second);
    await hit(t, find.byType(WikiSelect<String>));
    await hit(t, find.text('全部学期').last);
    expect(find.text('9 门课程'), findsOneWidget);
  });
  testWidgets('绩点单行勾选只更新目标课程，奇数末行在放大和旋转后仍可操作', (t) async {
    await show(t, GradeSelection(store.gradeCourses!));
    paired(t, find.text('高等数学'), find.text('大学物理'));
    await hit(t, find.text('大学物理'));
    expect(find.textContaining('选中 8 门'), findsOneWidget);
    await resize(t, vertical);
    expect(t.widget<Checkbox>(find.byType(Checkbox).at(1)).value, isFalse);
    await resize(t, horizontal, scale: 1.25);
    await hit(t, find.text('软件工程'));
    expect(find.textContaining('选中 7 门'), findsOneWidget);
  });
  testWidgets('手动绩点输入可连续增删，转向和键盘变化不丢字段及焦点', (t) async {
    await show(t, tool('/tools/gpa'));
    expect(t.getCenter(find.text('加权平均绩点')).dx, lessThan(600));
    final field = find.byType(TextFormField);
    await t.enterText(field.first, '3');
    await t.enterText(field.last, '3.5');
    await resize(t, horizontal, keyboard: 320);
    expect(
      t.widget<EditableText>(find.byType(EditableText).last).focusNode.hasFocus,
      isTrue,
    );
    await resize(t, vertical);
    expect(find.text('3.50'), findsOneWidget);
    await hit(t, find.text('添加课程'));
    await resize(t, horizontal);
    await t.enterText(field.at(2), '4');
    await t.enterText(field.last, '4');
    await hit(t, find.byTooltip('移除课程').first);
    expect(find.text('4.00'), findsOneWidget);
  });
  testWidgets('平均分两个标签及搜索词在平板和手机之间往返保留', (t) async {
    await show(
      t,
      CourseGradeStatsPage(store: store, service: SampleStatistics()),
    );
    await t.enterText(find.byType(TextField), '示例教师');
    await t.pumpAndSettle();
    await hit(t, find.text('查找课程'));
    paired(t, find.text('高等数学'), find.text('大学物理'));
    await hit(t, find.text('我的课程'));
    paired(t, find.text('课表学期'), find.text('统计学期'));
    await resize(t, vertical);
    await hit(t, find.text('搜索课程'));
    expect(find.text('示例教师'), findsOneWidget);
    await resize(t, horizontal);
    paired(t, find.text('高等数学'), find.text('大学物理'));
  });
  testWidgets('两校区作息可并排对照，平板选择同步到大字号单栏', (t) async {
    await show(t, tool('/tools/times'));
    paired(t, find.text('上午').first, find.text('上午').last);
    paired(t, find.text('08:20 — 09:05'), find.text('08:00 — 08:45'));
    await hit(t, find.text('青山校区'));
    expect(store.campus, 'qingshan');
    await resize(t, horizontal, scale: 2);
    expect(find.text('上午'), findsOneWidget);
    expect(find.text('08:00 — 08:45'), findsOneWidget);
    expect(find.text('08:20 — 09:05'), findsNothing);
    expect(
      t.getCenter(find.text('上午')).dy,
      lessThan(t.getCenter(find.text('下午')).dy),
    );
  });

  testWidgets('主修明细切换不重查，横竖屏变化触发明细自身的布局', (t) async {
    await show(t, service('credits'));
    expect(t.getCenter(find.text('已修学分')).dx, lessThan(640));
    expect(t.getCenter(find.text('查看明细')).dx, greaterThan(640));
    await hit(t, find.text('课程统计'));
    paired(t, find.text('统计学期'), find.text('已修门数'));
    await resize(t, vertical);
    expect(
      t.getCenter(find.text('统计学期')).dy,
      lessThan(t.getCenter(find.text('已修门数')).dy),
    );
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await resize(t, horizontal);
    for (final label in ['毕业学分完成情况', '通识选修类别', '培养方案课程明细']) {
      await hit(t, find.text(label));
      expect(find.text(label), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
    }
    expect(store.calls, ['credits']);
  });
  testWidgets('横屏阅读通知、借阅切换和空闲设备筛选保留对应内容', (t) async {
    await show(t, service('notices'));
    paired(t, find.text('示例 · 图书馆开放时间调整'), find.text('示例 · 校内交通提示'));
    await hit(t, find.text('示例 · 校内交通提示'));
    final prose = find.byType(SelectableText);
    expect(find.text('通知详情'), findsOneWidget);
    await resize(t, const Size(390, 844));
    expect(find.text('示例 · 校内交通提示'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('示例 · 校内交通提示'),
      ),
      findsNothing,
    );
    await resize(t, horizontal);
    expect(
      t.getSize(prose.first).width,
      lessThanOrEqualTo(WikiPageWidth.reading),
    );
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpWidget(MaterialApp(home: service('library')));
    await t.pumpAndSettle();
    await hit(t, find.text('即将到期 1'));
    await resize(t, vertical);
    expect(find.textContaining('高等数学'), findsOneWidget);
    expect(find.textContaining('大学物理'), findsNothing);
    await resize(t, horizontal);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpWidget(MaterialApp(home: service('laundry-devices')));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '南4-');
    await t.pumpAndSettle();
    expect(find.text('12 台空闲'), findsOneWidget);
    await resize(t, vertical);
    await resize(t, horizontal, scale: 1.3);
    expect(find.text('12 台空闲'), findsOneWidget);
    expect(store.calls, [
      'notices',
      'notice-detail',
      'library',
      'laundry-devices',
    ]);
  });
  testWidgets('竞赛和培养方案列表保持检索词，点第二列只展开该方案', (t) async {
    await show(t, tool('/tools/contests'));
    await t.enterText(find.byType(TextField), '创新');
    await resize(t, vertical);
    await resize(t, horizontal);
    expect(find.text('创新'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpWidget(MaterialApp(home: tool('/study/status')));
    await t.pumpAndSettle();
    final tiles = find.byType(ExpansionTile);
    paired(t, tiles.first, tiles.at(1));
    final height = t.getSize(tiles.at(1)).height;
    await hit(t, tiles.at(1));
    expect(t.getSize(tiles.at(1)).height, greaterThan(height));
    expect(t.getSize(tiles.first).height, lessThanOrEqualTo(height + 2));
    await resize(t, vertical);
    await resize(t, horizontal);
    expect(t.getSize(tiles.at(1)).height, greaterThan(height));
  });
  testWidgets('滚过目录后反向滑动可找回筛选栏，改关键词后从第一项开始看', (t) async {
    await show(t, tool('/tools/contests'), size: const Size(900, 620));
    final results = find.byType(CustomScrollView);
    final field = find.byType(TextField);
    final position = t.widget<CustomScrollView>(results).controller!;
    await t.drag(results, const Offset(0, -440));
    await t.pumpAndSettle();
    expect(position.offset, greaterThan(200));
    await t.drag(results, const Offset(0, 180));
    await t.pumpAndSettle();
    expect(field.hitTestable(), findsOneWidget);
    await t.enterText(field, '创新');
    await t.pumpAndSettle();
    expect(position.offset, 0);
    expect(find.byType(ListTile).first.hitTestable(), findsOneWidget);
  });

  testWidgets('平板课程草稿实时检查时间重叠，改选和旋转不写课表', (t) async {
    await show(t, const Scaffold(body: Text('课程编辑测试')));
    final original = store.displayedLessons.length;
    final popped = openCourseEditor(
      t.element(find.text('课程编辑测试')),
      store,
      3,
      slot: (day: 1, first: 1, last: 2),
    );
    await t.pumpAndSettle();
    expect(find.text('时段预览'), findsOneWidget);
    expect(find.text('上课时间有重叠'), findsOneWidget);
    expect(find.textContaining('高等数学 · 周一'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).first, '课程草稿');
    await hit(t, find.byType(WikiSelect<int>).first);
    await hit(t, find.text('周日').last);
    expect(find.text('未发现时间冲突'), findsOneWidget);
    await resize(t, vertical);
    expect(find.text('时段预览'), findsNothing);
    expect(find.text('课程草稿'), findsOneWidget);
    await resize(t, horizontal);
    expect(find.text('未发现时间冲突'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await hit(t, find.text('放弃更改'));
    await popped;
    expect(store.displayedLessons, hasLength(original));
  });

  testWidgets('课表样式分栏，变窄后保留已选配色和课程显示选项', (t) async {
    await show(
      t,
      CourseStyleEditor(initial: const WikiDesign(), lessons: store.lessons),
    );
    expect(t.getCenter(find.text('课程配色')).dx, lessThan(640));
    expect(t.getCenter(find.text('课程格内容')).dx, greaterThan(640));
    await hit(t, find.text('晴海'));
    await resize(t, vertical);
    await resize(t, horizontal);
    expect(find.byKey(const ValueKey('course-sample-0')), findsOneWidget);
    await hit(t, find.byKey(const ValueKey('course-sample-0')));
    expect(find.byKey(const ValueKey('course-swatch-3')), findsOneWidget);
    await resize(t, horizontal, scale: 1.3);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('课程格内容'), findsOneWidget);
  });
  testWidgets('学校登录仅在大屏并排，键盘和旋转下账号输入不丢失', (t) async {
    await show(t, LocalAcademicLogin(store, onLegacy: () {}));
    final field = find.byType(TextField);
    expect(
      t.getRect(field.first).right,
      lessThan(t.getRect(find.text('学校网页 / 微信登录')).left),
    );
    await t.enterText(field.first, '0000000');
    await resize(t, horizontal, keyboard: 390);
    expect(find.text('0000000'), findsOneWidget);
    await resize(t, vertical);
    expect(find.text('0000000'), findsOneWidget);
    expect(find.text('其他登录方式'), findsNothing);
    await resize(t, const Size(844, 390), keyboard: 180);
    await hit(t, find.byTooltip('显示密码'));
    expect(find.byTooltip('隐藏密码'), findsOneWidget);
    expect(store.calls, isEmpty);
  });
}
