import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/archive_motion.dart';
import 'package:wust_wiki/article_reader.dart';
import 'package:wust_wiki/blog_surface.dart';
import 'package:wust_wiki/campus_directory.dart';
import 'package:wust_wiki/main.dart';
import 'package:wust_wiki/motion_editor.dart';
import 'package:wust_wiki/motion_preview.dart';
import 'package:wust_wiki/wiki_glass.dart';
import 'package:wust_wiki/wiki_style.dart';

Finder key(String name) => find.byKey(ValueKey(name));
Finder tab(int i) => find.bySemanticsIdentifier('wiki-tab-$i');

Future<void> tap(WidgetTester t, Finder target) async {
  if (target.evaluate().isEmpty) {
    final page =
        find.byKey(const PageStorageKey('design-layout')).evaluate().isNotEmpty
        ? 'design-layout'
        : 'design-motion';
    await t.scrollUntilVisible(
      target,
      140,
      scrollable: find
          .descendant(
            of: find.byKey(PageStorageKey(page)),
            matching: find.byType(Scrollable),
          )
          .first,
    );
  }
  await t.ensureVisible(target.last);
  await t.pumpAndSettle();
  await t.tap(target.last);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

Future<void> scrollTo(WidgetTester t, Finder target, {bool up = false}) async {
  final list = find.byKey(const PageStorageKey('design-motion'));
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      target,
      up ? -170 : 170,
      scrollable: find
          .descendant(of: list, matching: find.byType(Scrollable))
          .first,
    );
  }
  await t.ensureVisible(target.last);
  await t.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('默认经典翻页，旧版跟随界面迁移，所有新选择可独立还原', () {
    expect(const WikiDesign().transitions.effect, PageEffect.turn);
    final migrated = WikiDesign.restore(
      '{"transitions":{"effect":"automatic","speed":1.5,"scenes":{"cards":"none"}}}',
    ).transitions;
    expect(migrated.effect, PageEffect.turn);
    expect(migrated.speed, 1.5);
    expect(migrated.forScene(MotionScene.cards), PageEffect.none);
    for (final effect in PageEffect.values) {
      final saved = WikiDesign(transitions: MotionPreferences(effect: effect));
      expect(WikiDesign.restore(saved.encode()).transitions.effect, effect);
      if (effect != PageEffect.automatic) {
        expect(
          MotionPreferences.restore({'effect': effect.name}).effect,
          effect,
        );
      }
    }
  });

  test('旧偏好中的场景覆盖和图案独立保存，损坏值安全回退', () {
    final old = WikiDesign.restore(
      '{"motion":"calm","seed":123,"density":"compact"}',
    );
    expect(old.transitions.effect, PageEffect.turn);
    expect(old.showCampusLeading(true), isFalse);
    expect(old.showCampusWatermark(true), isTrue);
    expect(old.showCampusLeading(false), isTrue);
    expect(old.showCampusWatermark(false), isFalse);
    final next = old.copyWith(
      campusLeading: false,
      campusWatermark: true,
      transitions: old.transitions
          .copyWith(
            effect: PageEffect.turn,
            speed: 1.5,
            bounce: .65,
            followDrag: false,
            menu: MenuEffect.simple,
          )
          .withScene(MotionScene.pages, PageEffect.stack)
          .withScene(MotionScene.cards, PageEffect.none)
          .withGlass(GlassArea.filters, false),
    );
    final restored = WikiDesign.restore(next.encode());
    expect(restored.encode(), next.encode());
    expect(restored.transitions.forScene(MotionScene.pages), PageEffect.stack);
    expect(restored.transitions.forScene(MotionScene.tabs), PageEffect.turn);
    expect(
      restored.transitions
          .withScene(MotionScene.pages, null)
          .forScene(MotionScene.pages),
      PageEffect.turn,
    );
    expect(
      restored.transitions.duration(const Duration(milliseconds: 300)),
      const Duration(milliseconds: 200),
    );
    expect(restored.copyWith(resetCampusIcons: true).campusWatermark, isNull);
    final invalid = WikiDesign.restore(
      '{"seed":42,"campusLeading":5,"campusWatermark":"no",'
      '"transitions":{"effect":"future","scenes":{"tabs":"none","pages":"oops"},'
      '"speed":-1,"bounce":9,"disabledGlass":["future","press"],"menu":123}}',
    );
    expect(invalid.seed, 42);
    expect(invalid.campusLeading, isNull);
    expect(invalid.campusWatermark, isNull);
    expect(invalid.transitions.effect, PageEffect.turn);
    expect(invalid.transitions.scenes, {MotionScene.tabs: PageEffect.none});
    expect(invalid.transitions.disabledGlass, {GlassArea.press});
    expect(invalid.transitions.speed, .5);
    expect(invalid.transitions.bounce, 1);
  });

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Map<String, dynamic> prefs;
  setUpAll(() async {
    await nativeData;
  });
  setUp(() {
    prefs = {'theme': 'light', 'liquidGlass': true};
    messenger.setMockMethodCallHandler(platform, (call) async {
      if (call.method == 'restore' || call.method == 'loadAppearance')
        return prefs;
      if (call.method == 'saveAppearance' || call.method == 'save') {
        prefs.addAll(Map<String, dynamic>.from(call.arguments as Map));
      }
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(platform, null));

  Future<void> start(
    WidgetTester t, {
    Size size = const Size(390, 844),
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

  Future<void> editor(WidgetTester t) async {
    await t.tapAt(t.getCenter(tab(3)));
    await t.pumpAndSettle();
    await tap(t, key('open-design'));
  }

  testWidgets('布局预览与校园卡片共用图标，动效预览可点击和分配，完成后重启仍生效', (t) async {
    await start(t);
    await editor(t);
    await tap(t, find.text('布局'));
    final leading = key('campus-leading-/campus/accommodation');
    final art = key('campus-watermark-/campus/accommodation');
    expect(leading, findsOneWidget);
    expect(art, findsNothing);
    await tap(t, find.text('右下角淡色图案'));
    expect(art, findsOneWidget);
    await tap(t, find.text('左侧图标'));
    expect(leading, findsNothing);
    await tap(t, key('campus-icons-reset'));
    expect(leading, findsOneWidget);
    expect(art, findsNothing);
    await tap(t, find.text('右下角淡色图案'));
    await tap(t, find.text('动效'));
    expect(find.byType(MotionPreview), findsOneWidget);
    for (final effect in PageEffect.values.skip(1)) {
      await tap(t, key('effect-${effect.name}'));
      final demo = t.widget<MotionPreview>(find.byType(MotionPreview));
      expect(demo.design.transitions.effect, effect);
      expect(prefs['wikiDesign'], isNull);
    }
    await tap(t, key('effect-turn'));
    await t.tapAt(t.getCenter(find.bySemanticsIdentifier('preview-slot-3')));
    await t.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(MotionPreview),
        matching: find.text('校园指南'),
      ),
      findsOneWidget,
    );
    await scrollTo(t, key('scene-pages'));
    await tap(t, key('scene-pages'));
    await tap(t, key('motion-choice-PageEffect.slide'));
    await tap(t, key('scene-cards'));
    await tap(t, key('motion-choice-PageEffect.fade'));
    await tap(t, key('scene-menu'));
    await tap(t, key('motion-choice-MenuEffect.simple'));
    await scrollTo(t, key('glass-filters'));
    await tap(t, key('glass-filters'));
    await tap(t, key('apply-design'));
    final d = WikiDesign.restore(prefs['wikiDesign']);
    expect(d.transitions.effect, PageEffect.turn);
    expect(d.transitions.scenes, {
      MotionScene.pages: PageEffect.slide,
      MotionScene.cards: PageEffect.fade,
    });
    expect(d.transitions.menu, MenuEffect.simple);
    expect(d.transitions.disabledGlass, {GlassArea.filters});
    expect(d.campusWatermark, isTrue);
    await start(t);
    await t.tapAt(t.getCenter(tab(2)));
    await t.pumpAndSettle();
    expect(art, findsOneWidget);
    expect(leading, findsOneWidget);
    expect(find.byType(WikiGlassSegments), findsNothing);
    expect(find.byType(WikiGlassDock), findsOneWidget);
    // This test has no Android renderer. Pop while its first frame is
    // outstanding, without waiting for an indeterminate loader to settle.
    await t.tap(find.text('住宿生活'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(ArticleReader), findsOneWidget);
    expect(find.byType(AndroidView), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byType(ArticleReader), findsNothing);
    expect(art, findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('平板校园搜索与左栏分类各自保留，变窄后恢复原导航入口', (t) async {
    await start(t, size: const Size(1280, 800));
    await t.tapAt(t.getCenter(tab(2)));
    await t.pumpAndSettle();
    final pane = key('campus-navigation');
    final field = find.descendant(of: pane, matching: find.byType(TextField));
    expect(t.getRect(field).left, greaterThan(640));
    Finder result(String label) => find.descendant(
      of: find.descendant(of: pane, matching: find.byType(ListTile)),
      matching: find.text(label),
    );
    await t.enterText(field, '座位预约');
    await t.pumpAndSettle();
    expect(result('座位预约'), findsOneWidget);
    expect(find.text('本科教务系统'), findsNothing);
    await tap(t, find.text('学习').first);
    expect(find.text('学业服务'), findsOneWidget);
    expect(t.widget<TextField>(field).controller!.text, '座位预约');
    await t.tapAt(t.getCenter(tab(3)));
    await t.pumpAndSettle();
    await t.tapAt(t.getCenter(tab(2)));
    await t.pumpAndSettle();
    expect(t.widget<TextField>(field).controller!.text, '座位预约');
    t.view.physicalSize = const Size(600, 960);
    await t.pumpAndSettle();
    expect(pane, findsNothing);
    expect(find.text('武科大导航'), findsOneWidget);
    await tap(t, find.text('武科大导航'));
    expect(find.text('搜索导航'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    t.view.physicalSize = const Size(1280, 800);
    await t.pumpAndSettle();
    expect(t.widget<TextField>(field).controller!.text, '座位预约');
    expect(find.text('学业服务'), findsOneWidget);
    await tap(t, find.byTooltip('清空搜索'));
    expect(find.text('本科教务系统'), findsOneWidget);
    await t.enterText(field, '查课表');
    await t.pumpAndSettle();
    await tap(t, result('查课表'));
    expect(find.byTooltip('课表设置'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('横屏个人页直接保存主题与旧版开关，转竖屏沿用同一份设置', (t) async {
    await start(t, size: const Size(1024, 768));
    await t.tapAt(t.getCenter(tab(3)));
    await t.pumpAndSettle();
    expect(find.text('设置'), findsNothing);
    expect(
      t.getCenter(key('open-design')).dx,
      lessThan(t.getCenter(key('profile-settings')).dx),
    );
    await tap(t, find.text('深色'));
    expect(prefs['theme'], 'dark');
    await tap(t, find.text('使用旧版界面'));
    expect(prefs['classicStyle'], isTrue);
    expect(key('profile-settings'), findsOneWidget);
    expect(key('wiki-glass-setting'), findsNothing);
    t.view.physicalSize = const Size(600, 960);
    await t.pumpAndSettle();
    expect(key('profile-settings'), findsNothing);
    await tap(t, find.text('设置'));
    expect(Theme.of(t.element(find.text('主题'))).brightness, Brightness.dark);
    await tap(t, find.text('使用旧版界面'));
    expect(prefs['classicStyle'], isFalse);
    expect(key('wiki-glass-setting'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('横屏样式五个分栏可操作，底栏预览唯一，动效改动可丢弃', (t) async {
    await start(t, size: const Size(1280, 800));
    await editor(t);
    final preview = key('design-overview');
    expect(t.getCenter(preview).dx, lessThan(640));
    await tap(t, key('sample-brightness'));
    expect(find.byTooltip('预览浅色'), findsOneWidget);
    for (final label in ['分区', '布局', '底栏']) {
      await tap(t, find.text(label));
      expect(preview, findsOneWidget);
      expect(
        find.descendant(of: preview, matching: find.text('大学英语')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: preview, matching: find.byType(WikiGlassDock)),
        findsOneWidget,
      );
    }
    await tap(t, key('dock-remove-wallet'));
    expect(key('dock-replace-wallet'), findsNothing);
    await tap(t, find.text('动效'));
    expect(key('motion-panes'), findsOneWidget);
    expect(t.getCenter(key('effect-slide')).dx, lessThan(640));
    expect(t.getCenter(key('scene-tabs')).dx, greaterThan(640));
    await tap(t, key('effect-slide'));
    await tap(t, key('scene-pages'));
    await tap(t, key('motion-choice-PageEffect.fade'));
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(prefs['wikiDesign'], isNull);
    await t.pumpWidget(const SizedBox.shrink());
  });

  for (final classic in [false, true]) {
    testWidgets('校园切换学习分类共享从左到右的显现，回到标签仍保留选择 classic=$classic', (t) async {
      prefs['classicStyle'] = classic;
      await start(t, size: const Size(1024, 768));
      await t.tapAt(t.getCenter(tab(2)));
      await t.pumpAndSettle();
      await t.tap(find.text('学习').first);
      await t.pump();
      await t.pump(const Duration(milliseconds: 90));
      ArchiveRevealRender clip(String title) =>
          t.renderObject<ArchiveRevealRender>(
            find.ancestor(
              of: find.text(title),
              matching: find.byType(ArchiveReveal),
            ),
          );
      final courses = clip('课程安排');
      final grades = clip('成绩与绩点');
      expect(grades.animation, same(courses.animation));
      expect(grades.viewport.height, grades.size.height);
      expect(grades.viewport.width, inExclusiveRange(0, grades.size.width));
      await t.pumpAndSettle();
      expect(grades.progress, 1);
      await t.tapAt(t.getCenter(tab(3)));
      await t.pumpAndSettle();
      expect(key('profile-columns'), findsOneWidget);
      await t.tapAt(t.getCenter(tab(2)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 90));
      expect(clip('成绩与绩点').progress, inExclusiveRange(0, 1));
      await t.pumpAndSettle();
      expect(find.text('学业服务'), findsOneWidget);
      expect(find.text('校园生活'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('校园四种组合只产生一个可用的飞行图标，窄屏大字号 classic=$classic', (t) async {
      prefs['classicStyle'] = classic;
      for (final lead in [true, false]) {
        for (final art in [true, false]) {
          prefs['wikiDesign'] = WikiDesign(
            campusLeading: lead,
            campusWatermark: art,
          ).encode();
          await start(t, size: const Size(320, 740), scale: 2);
          await t.tapAt(t.getCenter(tab(2)));
          await t.pumpAndSettle();
          final item = find.byWidgetPredicate(
            (w) =>
                w is CampusArticleCard &&
                w.entry.path == '/campus/accommodation',
          );
          expect(item, findsOneWidget);
          expect(
            key('campus-leading-/campus/accommodation'),
            lead ? findsOneWidget : findsNothing,
          );
          expect(
            key('campus-watermark-/campus/accommodation'),
            art ? findsOneWidget : findsNothing,
          );
          expect(
            find.descendant(of: item, matching: find.byType(WikiPageMark)),
            lead || art ? findsOneWidget : findsNothing,
          );
          expect(t.takeException(), isNull);
        }
      }
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  for (final size in [const Size(320, 690), const Size(740, 352)]) {
    testWidgets('小屏和横屏能切换动效、收放预览并丢弃草稿 $size', (t) async {
      await start(t, size: size, scale: size.width < 400 ? 2 : 1);
      await editor(t);
      await tap(t, find.text('动效'));
      expect(find.byType(MotionEditor), findsOneWidget);
      if (find.byTooltip('展开预览').evaluate().isNotEmpty) {
        await tap(t, find.byTooltip('展开预览'));
      }
      await tap(t, find.byTooltip('收起预览'));
      await tap(t, key('effect-fade'));
      await scrollTo(t, key('restore-classic-motion'));
      await tap(t, key('restore-classic-motion'));
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(
        WikiDesign.restore(prefs['wikiDesign']).transitions.effect,
        PageEffect.turn,
      );
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
}
