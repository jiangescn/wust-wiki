import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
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

  test('旧偏好跟随界面，场景覆盖和图案独立保存，损坏值安全回退', () {
    final old = WikiDesign.restore(
      '{"motion":"calm","seed":123,"density":"compact"}',
    );
    expect(old.transitions.effect, PageEffect.automatic);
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
    expect(invalid.transitions.effect, PageEffect.automatic);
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
    await tap(t, find.text('设置'));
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
    await t.tapAt(t.getCenter(find.bySemanticsIdentifier('preview-slot-2')));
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
    await tap(t, find.text('住宿生活'));
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(art, findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });

  for (final classic in [false, true]) {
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
        PageEffect.automatic,
      );
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
}
