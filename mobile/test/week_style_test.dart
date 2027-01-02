import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/week.dart';
import 'package:wust_wiki/wiki_settings.dart';
import 'package:wust_wiki/course_tile.dart';
import 'package:wust_wiki/course_style_editor.dart';
import 'package:wust_wiki/wiki_style.dart';

class _WeekStore extends AcademicStore {
  _WeekStore() {
    initialized = true;
    acceptCache({
      'schoolYear': '2026-2027',
      'semester': 1,
      'lessons': [
        {
          'name': '线性代数',
          'day': 1,
          'weeks': '1-15',
          'sections': '1-2',
          'teacher': '赵老师',
          'location': '教二楼501（黄家湖）',
        },
        {
          'name': '大学物理',
          'day': 2,
          'weeks': '1-8',
          'sections': '1-4',
          'location': '教一楼304',
        },
        {'name': '大学英语', 'day': 3, 'weeks': '2-8', 'sections': '1-2'},
        {'name': '数据结构', 'day': 4, 'weeks': '1-8', 'sections': '3'},
      ],
    }, DateTime.now().millisecondsSinceEpoch + 600000);
  }
  @override
  int? courseWeekOn(DateTime date) => 1;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => await nativeData);
  test('课表只省略末尾的黄家湖标记，保留原始地点、其他校区和房间说明', () {
    for (final entry in {
      '教三楼207(黄家湖)': '教三楼207',
      '教一楼 101 （ 黄家湖校区 ） ': '教一楼 101',
      '（黄家湖）': '',
      '黄家湖图书馆': '黄家湖图书馆',
      '教二楼502（青山）': '教二楼502（青山）',
      '报告厅（黄家湖）东门': '报告厅（黄家湖）东门',
      '体育馆（室内）(黄家湖)': '体育馆（室内）',
    }.entries) {
      final lesson = Lesson({'location': entry.key});
      expect(lesson.timetablePlace, entry.value);
      expect(lesson.place, entry.key);
    }
  });

  testWidgets('窄课程格五字课名按三二分行，优先保留教学楼与教室号', (t) async {
    for (final width in [37.0, 42.0]) {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: width,
              height: 112,
              child: CourseTile(
                course: Lesson({'name': '形势与政策', 'location': '教三楼207(黄家湖)'}),
                colorIndex: 0,
              ),
            ),
          ),
        ),
      );
      final name = t.renderObject<RenderParagraph>(find.text('形势与政策'));
      expect(name.didExceedMaxLines, isFalse);
      final tops = [
        for (var i = 0; i < 5; i++)
          name
              .getBoxesForSelection(
                TextSelection(baseOffset: i, extentOffset: i + 1),
              )
              .single
              .top,
      ];
      expect(tops.take(3).toSet(), hasLength(1));
      expect(tops.skip(3).toSet(), hasLength(1));
      expect(tops.last, greaterThan(tops.first));
      final room = find.textContaining(RegExp(r'^教三楼\u200b?207$'));
      expect(room, findsOneWidget);
      expect(t.renderObject<RenderParagraph>(room).didExceedMaxLines, isFalse);
      expect(find.textContaining('黄家湖'), findsNothing);
      expect(t.takeException(), isNull);
    }
  });

  late _WeekStore store;
  late WikiAppearance appearance;
  String? savedStyle;
  late String saved;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() {
    store = _WeekStore();
    appearance = WikiAppearance();
    savedStyle = null;
    saved = '';
    messenger.setMockMethodCallHandler(platform, (call) async {
      if (call.method == 'saveAppearance')
        savedStyle = call.arguments['wikiDesign'] as String;
      if (call.method == 'savePersonalSchedule')
        saved = call.arguments as String;
      return null;
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(platform, null);
    store.dispose();
    appearance.dispose();
  });

  Future<void> mount(
    WidgetTester t, {
    WikiLook look = WikiLook.expressive,
    WikiDesign design = const WikiDesign(),
    double scale = 1,
  }) async {
    appearance.design = design;
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 850);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: ListenableBuilder(
            listenable: appearance,
            builder: (_, _) =>
                WikiStyle(look: look, design: appearance.design, child: child!),
          ),
        ),
        home: Scaffold(body: WeekPage(store, onDesign: appearance.saveDesign)),
      ),
    );
    await t.pumpAndSettle();
  }

  Rect column(WidgetTester t, int day) =>
      t.getRect(find.byKey(ValueKey('week-empty-$day')));
  Future<void> addAt(WidgetTester t, int day, int section) async {
    final rect = column(t, day);
    await t.longPressAt(
      Offset(rect.center.dx, rect.top + (section - .5) * rect.height / 10),
    );
    await t.pumpAndSettle();
  }

  testWidgets('下拉速览，点击连续切周并保留展开状态，横滑切周与上推收起互不影响', (t) async {
    await mount(t);
    final grid = find.byKey(const ValueKey('week-grid'));
    final first = find.byKey(const ValueKey('week-mini-1'));
    expect(first, findsNothing);
    await t.drag(grid, const Offset(0, 105));
    await t.pumpAndSettle();
    expect(first, findsOneWidget);
    final mini = t.getSize(first);
    expect(mini.height / 5, greaterThan(mini.width / 7));
    for (final n in [2, 2, 3]) {
      await t.tap(find.byKey(ValueKey('week-mini-$n')));
      await t.pumpAndSettle();
      expect(find.text('第 $n 周'), findsNWidgets(2));
      expect(first, findsOneWidget);
    }
    await t.drag(grid, const Offset(-165, 0));
    await t.pumpAndSettle();
    expect(find.text('第 4 周'), findsNWidgets(2));
    await t.drag(first, const Offset(0, -105));
    await t.pumpAndSettle();
    expect(first, findsNothing);
    expect(find.text('第 4 周'), findsOneWidget);
    await t.drag(find.text('周五'), const Offset(0, 95));
    await t.pumpAndSettle();
    expect(first, findsOneWidget);
    ScrollPosition position() => t
        .state<ScrollableState>(
          find.descendant(of: grid, matching: find.byType(Scrollable)).first,
        )
        .position;
    final offset = position().pixels;
    await t.drag(grid, const Offset(0, -105));
    await t.pump(const Duration(milliseconds: 60));
    expect(position().pixels, offset);
    await t.pumpAndSettle();
    expect(position().pixels, offset);
    expect(first, findsNothing);
  });

  testWidgets('收速览的手势和惯性由速览消耗，下一次上推才能滚动课表', (t) async {
    await mount(t, scale: 1.6);
    final grid = find.byKey(const ValueKey('week-grid'));
    final first = find.byKey(const ValueKey('week-mini-1'));
    double y() => column(t, 1).top;
    final resting = y();
    await t.tap(find.byTooltip('选择教学周'));
    await t.pumpAndSettle();
    expect(first, findsOneWidget);
    final hand = await t.startGesture(t.getCenter(grid));
    await hand.moveBy(const Offset(0, -90));
    await t.pump();
    await hand.moveBy(const Offset(0, -90));
    await t.pumpAndSettle();
    expect(first, findsNothing);
    expect(y(), closeTo(resting, .1));
    await hand.moveBy(const Offset(0, -60));
    await hand.up();
    await t.pumpAndSettle();
    expect(y(), closeTo(resting, .1));
    await t.drag(grid, const Offset(0, -160));
    await t.pumpAndSettle();
    expect(y(), lessThan(resting - 30));
  });

  testWidgets('回滚到课表中段不会触发展开，速览横滑不切换主课表', (t) async {
    await mount(t, scale: 1.6);
    final grid = find.byKey(const ValueKey('week-grid'));
    final first = find.byKey(const ValueKey('week-mini-1'));
    await t.drag(grid, const Offset(0, -260));
    await t.pumpAndSettle();
    await t.drag(grid, const Offset(0, 85));
    await t.pumpAndSettle();
    expect(first, findsNothing);
    await t.tap(find.byTooltip('选择教学周'));
    await t.pumpAndSettle();
    await t.drag(
      find.byKey(const ValueKey('week-mini-4')),
      const Offset(-192, 0),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('week-mini-7')), findsOneWidget);
    await t.tap(find.byTooltip('选择教学周'));
    await t.pumpAndSettle();
    expect(find.text('第 1 周'), findsOneWidget);
  });

  for (final look in WikiLook.values) {
    testWidgets('统一小圆角，保留星期详情并移除说明 ${look.name}', (t) async {
      await mount(t, look: look, design: const WikiDesign(radius: 34));
      expect(find.textContaining('点星期看全天'), findsNothing);
      expect(find.textContaining('灰色为其他周'), findsNothing);
      for (final name in ['大学英语', '大学物理', '线性代数', '数据结构']) {
        final card = find
            .ancestor(of: find.text(name), matching: find.byType(Material))
            .first;
        expect(t.widget<Material>(card).borderRadius, BorderRadius.circular(8));
      }
      await t.tap(find.text('周一'));
      await t.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('线性代数'),
        ),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('两小节任一空白点均按当前星期和大节预填，保存仍走本地课程', (t) async {
    await mount(t);
    final times = (await nativeData)['times']['huangjiahu'] as List;
    for (final section in [1, 2, 9, 10, 6]) {
      await addAt(t, 5, section);
      final first = (section - 1) ~/ 2 * 2;
      expect(find.text('添加课程'), findsOneWidget);
      expect(find.text('仅第 1 周'), findsOneWidget);
      expect(
        find.text('${times[first][0]}–${times[first + 1][1]}'),
        findsOneWidget,
      );
      if (section != 6) {
        await t.pageBack();
        await t.pumpAndSettle();
      }
    }
    await t.enterText(find.byType(TextFormField).first, '素描课');
    await t.tap(find.text('保存'));
    await t.pumpAndSettle();
    expect(find.text('素描课'), findsOneWidget);
    final event = (jsonDecode(saved)['courses'] as List).single['times'].single;
    expect(
      [event['day'], event['first'], event['last'], event['weeks']],
      [
        5,
        5,
        6,
        [1],
      ],
    );
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('半节已有课程时不覆盖已有内容，仍提示冲突', (t) async {
    await mount(t);
    await addAt(t, 4, 4);
    await t.enterText(find.byType(TextFormField).first, '读书会');
    await t.tap(find.text('保存'));
    await t.pumpAndSettle();
    expect(find.text('上课时间有重叠'), findsOneWidget);
    expect(saved, isEmpty);
    await t.tap(find.text('返回修改'));
    await t.pumpAndSettle();
    expect(find.text('读书会'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
  Future<void> tapControl(WidgetTester t, Finder finder) async {
    final target = finder.last;
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await t.pumpAndSettle();
  }

  test('课表显示偏好独立持久化、损坏字段只恢复自身，预设字色保证可读', () {
    const courses = CoursePreferences(
      palette: CoursePalette.custom,
      swatches: [
        0x192234,
        0x2f5570,
        0x4f9933,
        0x999999,
        0x050505,
        0xeeeebb,
        0x2255dd,
        0xfaeef3,
      ],
      wrap: CourseWrap.separate,
      ink: CourseInk.tonal,
      sections: true,
      otherWeeks: false,
    );
    final design = const WikiDesign(seed: 0x1ababa, courses: courses).paint(
      WikiDesign.course('数学'),
      const AreaStyle(
        mode: SurfaceMode.custom,
        background: 0xefaaee,
        accent: 0x087373,
      ),
    );
    final edited = design.copyWith(
      showTeachers: true,
      courses: courses.named('数学', '微分\n方程'),
    );
    final reloaded = WikiDesign.restore(edited.encode());
    expect(reloaded.encode(), edited.encode());
    expect(reloaded.courses.aliases['数学'], '微分\n方程');
    expect(reloaded.courses.swatches, courses.swatches);
    for (final scheme in [
      const ColorScheme.light(),
      const ColorScheme.dark(),
    ]) {
      for (final palette in CoursePalette.values) {
        for (final ink in CourseInk.values) {
          final theme = edited.copyWith(
            courses: courses.copyWith(palette: palette, ink: ink),
          );
          for (int index = 0; index < 8; index++) {
            final colors = courseCellColors(
              theme,
              scheme,
              index == 3 ? '数学' : '英语',
              index,
              classic: false,
            );
            final fg = courseLetterColor(colors, theme.courses, label: true);
            expect(
              contrastRatio(colors.fill, fg),
              greaterThanOrEqualTo(4.49),
              reason: '$index ${palette.name}/${ink.name}',
            );
          }
        }
      }
    }
    final damaged = WikiDesign.restore(
      '{"seed":1234,"teachers":true,"courseStyle":{"palette":"custom","wrap":"old","ink":"color","swatches":[-1,null],"aliases":{"a":1}}}',
    );
    expect(damaged.courses.palette, CoursePalette.original);
    expect(damaged.courses.wrap, CourseWrap.balanced);
    expect(damaged.courses.ink, CourseInk.color);
    expect(damaged.courses.aliases, isEmpty);
    expect(damaged.seed, 1234);
    expect(damaged.showTeachers, isTrue);
  });

  testWidgets('课表菜单预览真实格子，关闭不改动，保存后保留主题和单科覆盖', (t) async {
    final start = const WikiDesign(seed: 0x123456).paint(
      WikiDesign.course('线性代数'),
      const AreaStyle(mode: SurfaceMode.custom, background: 0xffdcaa),
    );
    await mount(t, design: start);
    Future<void> openStyle() async {
      await t.tap(find.byTooltip('课表设置'));
      await t.pumpAndSettle();
      await tapControl(t, find.text('课表样式'));
      expect(find.byType(CourseStyleEditor), findsOneWidget);
      expect(find.byKey(const ValueKey('course-sample-0')), findsOneWidget);
    }

    await openStyle();
    await tapControl(t, find.text('暮色'));
    await t.pageBack();
    await t.pumpAndSettle();
    expect(appearance.design, same(start));
    expect(savedStyle, isNull);
    await openStyle();
    await tapControl(t, find.text('晴海'));
    await tapControl(t, find.text('跟随底色'));
    await tapControl(t, find.text('逐项分行'));
    await tapControl(t, find.text('教师'));
    await tapControl(t, find.text('节次'));
    await tapControl(t, find.text('其他周课程'));
    await tapControl(t, find.text('保存'));
    final updated = WikiDesign.restore(savedStyle);
    expect(updated.seed, start.seed);
    expect(updated.courses.palette, CoursePalette.ocean);
    expect(updated.courses.ink, CourseInk.tonal);
    expect(updated.courses.wrap, CourseWrap.separate);
    expect(updated.courses.sections, isTrue);
    expect(updated.courses.otherWeeks, isFalse);
    expect(updated.showTeachers, isTrue);
    expect(updated.style(WikiDesign.course('线性代数')).background, 0xffdcaa);
    expect(find.text('大学英语'), findsNothing);
    expect(find.text('赵老师'), findsOneWidget);
    expect(find.text('1–2节'), findsWidgets);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('长按已有课独立更改底色与手动断行，点按仍显示完整教务记录', (t) async {
    await mount(t, look: WikiLook.liquid);
    await t.longPress(find.text('线性代数'));
    await t.pumpAndSettle();
    expect(find.text('添加课程'), findsNothing);
    expect(find.text('添加上课时间'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('course-alias')), '线性\n代数');
    await tapControl(t, find.byKey(const ValueKey('course-swatch-4')));
    await tapControl(t, find.text('保存'));
    final updated = WikiDesign.restore(savedStyle);
    final custom = updated.style(WikiDesign.course('线性代数'));
    expect(custom.mode, SurfaceMode.custom);
    final expected = coursePaletteTone(
      Theme.of(t.element(find.byType(WeekPage))).colorScheme,
      4,
      const CoursePreferences(),
      classic: false,
    ).fill;
    expect(custom.background, expected.toARGB32() & 0xffffff);
    expect(updated.style(WikiDesign.course('大学英语')).empty, isTrue);
    expect(find.text('线性\n代数'), findsOneWidget);
    final material = t.widget<Material>(
      find
          .ancestor(of: find.text('线性\n代数'), matching: find.byType(Material))
          .first,
    );
    expect(material.color, opaque(custom.background!));
    expect(saved, isEmpty);
    await t.tap(find.text('线性\n代数'));
    await t.pumpAndSettle();
    expect(find.text('线性代数'), findsOneWidget);
    expect(find.text('教二楼501'), findsWidgets);
    expect(find.textContaining('（黄家湖）'), findsNothing);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('两倍字体下可以编辑整套色板，切换预设后仍保留自定义', (t) async {
    await mount(t, scale: 2);
    await t.tap(find.byTooltip('课表设置'));
    await t.pumpAndSettle();
    await tapControl(t, find.text('课表样式'));
    await tapControl(t, find.text('自定义'));
    await tapControl(t, find.byKey(const ValueKey('course-swatch-2')));
    await t.enterText(find.byType(TextField).last, '#C3AAD9');
    await tapControl(t, find.byKey(const ValueKey('apply-rgb')));
    await tapControl(t, find.text('青苔'));
    await tapControl(t, find.text('自定义'));
    await tapControl(t, find.text('保存'));
    final updated = WikiDesign.restore(savedStyle);
    expect(updated.courses.palette, CoursePalette.custom);
    expect(updated.courses.swatches[2], 0xc3aad9);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('换周并滚动到底后长按下半节，按显示周新增并长按编辑自建课程', (t) async {
    await mount(t, look: WikiLook.liquid, scale: 1.6);
    await t.dragFrom(
      column(t, 6).topCenter + const Offset(0, 76),
      const Offset(-162, 0),
    );
    await t.pumpAndSettle();
    expect(find.text('第 2 周'), findsOneWidget);
    await t.dragFrom(
      column(t, 6).topCenter + const Offset(0, 512),
      const Offset(0, -430),
    );
    await t.pumpAndSettle();
    await addAt(t, 6, 10);
    expect(find.text('仅第 2 周'), findsOneWidget);
    final times = (await nativeData)['times']['huangjiahu'] as List;
    expect(find.text('${times[8][0]}–${times[9][1]}'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).first, '乐理');
    await tapControl(t, find.text('保存'));
    final period = jsonDecode(saved)['courses'].single['times'].single;
    expect(
      [period['day'], period['first'], period['last'], period['weeks']],
      [
        6,
        9,
        10,
        [2],
      ],
    );
    expect(find.text('第 2 周'), findsOneWidget);
    await t.longPress(find.text('乐理'));
    await t.pumpAndSettle();
    expect(find.text('编辑上课时间'), findsOneWidget);
    await tapControl(t, find.text('编辑上课时间'));
    expect(find.byType(TextFormField), findsWidgets);
    expect(find.text('乐理'), findsOneWidget);
    expect(savedStyle, isNull);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('长按教务课取消草稿不修改颜色，进入补录保留原课程', (t) async {
    await mount(t, look: WikiLook.classic);
    await t.longPress(find.text('大学物理'));
    await t.pumpAndSettle();
    await tapControl(t, find.byKey(const ValueKey('course-swatch-2')));
    Navigator.of(t.element(find.byType(BottomSheet))).pop();
    await t.pumpAndSettle();
    expect(savedStyle, isNull);
    await t.longPress(find.text('大学物理'));
    await t.pumpAndSettle();
    await tapControl(t, find.text('添加上课时间'));
    expect(find.text('大学物理'), findsWidgets);
    expect(find.text('上课周次'), findsOneWidget);
    expect(savedStyle, isNull);
    expect(saved, isEmpty);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
