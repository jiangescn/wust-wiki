import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;
import 'package:liquid_glass_widgets/widgets/shared/animated_glass_indicator.dart';
import 'package:liquid_glass_widgets/widgets/shared/glass_effect.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/dock_editor.dart';
import 'package:wust_wiki/home_layout.dart';
import 'package:wust_wiki/main.dart';
import 'package:wust_wiki/navigation_catalog.dart';
import 'package:wust_wiki/style_example.dart';
import 'package:wust_wiki/third_party/prism_elastic_press.dart';
import 'package:wust_wiki/third_party/prism_popup.dart' as popup;
import 'package:wust_wiki/timetable/week_axis.dart';
import 'package:wust_wiki/wiki_glass.dart';
import 'package:wust_wiki/wiki_motion.dart';
import 'package:wust_wiki/wiki_select.dart';
import 'package:wust_wiki/wiki_style.dart';

Finder _tab(int index) => find.bySemanticsIdentifier('wiki-tab-$index');
final _dock = find.byType(glass.GlassTabBar);
final _classic = find.byKey(const ValueKey('wiki-classic-setting'));
final _glass = find.byKey(const ValueKey('wiki-glass-setting'));

Future<void> _tap(WidgetTester t, Finder target) async {
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

Future<void> _select(WidgetTester t, int index) async {
  final target = _tab(index);
  expect(target, findsOneWidget);
  await t.tapAt(t.getCenter(target));
  await t.pumpAndSettle();
  expect(
    t.widget<glass.GlassTabBar>(_dock).selectedIndex,
    const DockOrder().indexOf(WikiTab.values[index]),
  );
  expect(t.takeException(), isNull);
}

Future<void> _openSettings(WidgetTester t) async {
  await _select(t, 3);
  if (find.text('设置').evaluate().isEmpty) {
    await t.scrollUntilVisible(
      find.text('设置'),
      120,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
      maxScrolls: 12,
    );
  }
  await _tap(t, find.text('设置'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Map<String, Object?> saved;
  late int restores;

  setUpAll(() async {
    await nativeData;
  });
  setUp(() {
    restores = 0;
    saved = {
      'theme': 'light',
      'systemSeed': 0xff146954,
      'liquidGlass': true,
      'classicStyle': false,
    };
    messenger.setMockMethodCallHandler(platform, (call) async {
      switch (call.method) {
        case 'loadAppearance':
          return saved;
        case 'saveAppearance':
          saved = {
            'systemSeed': 0xff146954,
            ...Map<String, Object?>.from(call.arguments as Map),
          };
          return null;
        case 'restore':
          restores++;
          return {'localAvailable': true};
        case 'wikiUpdateInfo':
          return {
            'packageName': 'com.wustacm.wiki.preview',
            'versionName': '0.6.23-m3e-touch',
          };
        default:
          return null;
      }
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(platform, null));

  Future<void> start(
    WidgetTester t, {
    Size size = const Size(412, 892),
    double scale = 1,
    double bottom = 0,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    t.view.viewPadding = FakeViewPadding(bottom: bottom);
    t.view.padding = FakeViewPadding(bottom: bottom);
    t.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPadding);
    addTearDown(t.view.resetViewPadding);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(const WikiApp());
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  testWidgets('课表延伸至悬浮底栏下，末节能完整滚到底栏上方', (t) async {
    await start(t, size: const Size(390, 760), bottom: 24);
    await _tap(t, find.text('课表').last);
    final grid = find.byKey(const ValueKey('week-grid'));
    final last = find.byType(WeekTimeRange).last;
    final bar = t.getRect(_dock);
    expect(t.getBottomLeft(grid).dy, greaterThanOrEqualTo(bar.bottom));
    expect(t.getBottomLeft(last).dy, greaterThan(bar.top));
    await t.dragFrom(
      t.getTopLeft(grid) + const Offset(60, 280),
      const Offset(0, -530),
    );
    await t.pumpAndSettle();
    expect(t.getBottomLeft(last).dy, lessThanOrEqualTo(bar.top));
    expect(t.getBottomLeft(last).dy, greaterThan(bar.top - 40));
  });

  testWidgets(
    'settings retain the active route, preferences and single session across looks',
    (t) async {
      await start(t);
      final state = t.state(find.byType(Dashboard));
      expect(_dock, findsOneWidget);
      expect(find.byType(glass.GlassContainer), findsNothing);
      expect(find.byType(ElasticPress), findsWidgets);
      expect(restores, 1);
      await _openSettings(t);
      await _tap(t, find.text('使用系统配色'));
      await _tap(t, find.text('深色'));
      await _tap(t, _classic);
      expect(saved['classicStyle'], isTrue);
      expect(saved['liquidGlass'], isTrue);
      expect(saved['systemColor'], isTrue);
      expect(find.byType(WikiSelect<ThemeMode>), findsOneWidget);
      expect(
        Theme.of(t.element(_classic)).colorScheme.primary,
        const Color(0xff51a2ff),
      );
      expect(_glass, findsNothing);
      await _tap(t, find.byType(BackButton).last);
      expect(_dock, findsNothing);
      expect(find.text('设置'), findsOneWidget);
      expect(t.state(find.byType(Dashboard)), same(state));
      await _tap(t, find.text('设置'));
      await _tap(t, _classic);
      expect(
        t
            .widget<glass.GlassSwitch>(
              find.descendant(
                of: _glass,
                matching: find.byType(glass.GlassSwitch),
              ),
            )
            .value,
        isTrue,
      );
      await _tap(t, _glass);
      await _tap(t, find.byType(BackButton).last);
      expect(_dock, findsNothing);
      expect(find.byType(ElasticPress), findsNothing);
      expect(
        WikiStyle.of(t.element(find.byType(Dashboard))),
        WikiLook.expressive,
      );
      expect(t.state(find.byType(Dashboard)), same(state));
      await _tap(t, find.text('设置'));
      await _tap(t, _glass);
      await _tap(t, find.text('启动时打开课表'));
      await _tap(t, find.byType(BackButton).last);
      expect(
        t.widget<glass.GlassTabBar>(_dock).selectedIndex,
        const DockOrder().indexOf(WikiTab.values[3]),
      );
      expect(restores, 1);

      await t.pumpWidget(const SizedBox.shrink());
      await start(t);
      expect(restores, 2);
      expect(
        t.widget<glass.GlassTabBar>(_dock).selectedIndex,
        const DockOrder().indexOf(WikiTab.values[1]),
      );
      expect(Theme.of(t.element(_dock)).brightness, Brightness.dark);
      await _openSettings(t);
      await _tap(t, _classic);
      await t.pumpWidget(const SizedBox.shrink());
      await start(t);
      expect(find.byTooltip('选择教学周'), findsOneWidget);
      expect(WikiStyle.of(t.element(find.byType(Dashboard))), WikiLook.classic);
      expect(find.byType(glass.GlassContainer), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'low performance pauses optics and motion without losing the choice',
    (t) async {
      await start(t);
      await _openSettings(t);
      await _tap(t, find.text('低性能模式'));
      expect(find.text('低性能模式下暂停'), findsOneWidget);
      expect(saved['liquidGlass'], isTrue);
      expect(MediaQuery.disableAnimationsOf(t.element(_glass)), isTrue);
      expect(find.byType(glass.GlassContainer), findsNothing);
      await _tap(t, find.byType(BackButton).last);
      expect(_dock, findsNothing);
      await _tap(t, find.text('设置'));
      await _tap(t, find.text('低性能模式'));
      await _tap(t, find.byType(BackButton).last);
      expect(
        t.widget<glass.GlassTabBar>(_dock).selectedIndex,
        const DockOrder().indexOf(WikiTab.values[3]),
      );
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Android accessibility changes pause effects in place and preserve tab',
    (t) async {
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await start(t);
      await _select(t, 2);
      for (final flag in [
        const FakeAccessibilityFeatures(disableAnimations: true),
        const FakeAccessibilityFeatures(highContrast: true),
      ]) {
        t.platformDispatcher.accessibilityFeaturesTestValue = flag;
        await t.pumpAndSettle();
        expect(_dock, findsNothing);
        expect(find.byType(ElasticPress), findsNothing);
        expect(find.text('校园指南'), findsOneWidget);
        expect(find.byType(glass.GlassSegmentedControl), findsNothing);
        t.platformDispatcher.clearAccessibilityFeaturesTestValue();
        await t.pumpAndSettle();
        expect(
          t.widget<glass.GlassTabBar>(_dock).selectedIndex,
          const DockOrder().indexOf(WikiTab.values[2]),
        );
      }
      expect(restores, 1);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Motor keeps both position and velocity on an in-flight reversal',
    (t) async {
      final spring = WikiPageSprings(t, 4, 0);
      addTearDown(spring.dispose);
      final entering = spring.controllers[1];
      spring.select(1);
      await t.pump();
      await t.pump(const Duration(milliseconds: 71));
      final before = (entering.value, entering.velocity);
      expect(before.$1, inExclusiveRange(0, 1));
      expect(before.$2, greaterThan(0));
      spring.select(0);
      expect(entering.value, closeTo(before.$1, 1e-6));
      expect(entering.velocity, closeTo(before.$2, 1e-6));
      await t.pumpAndSettle();
      expect(entering.value, closeTo(0, 1e-6));
      spring.select(2);
      await t.pump();
      await t.pump(const Duration(milliseconds: 37));
      spring.select(3, animate: false);
      expect(spring.controllers.map((c) => c.value), [0, 0, 0, 1]);
      expect(spring.controllers.any((c) => c.isAnimating), isFalse);
    },
  );

  testWidgets(
    'the pressed control lifts only its own optical indicator, then returns flat',
    (t) async {
      await start(t);
      final bar = t.widget<glass.GlassTabBar>(_dock);
      expect(bar.quality, WikiGlass.lensQuality);
      expect(bar.backgroundQuality, glass.GlassQuality.minimal);
      expect(bar.settings?.blur, 0);
      expect(bar.settings?.thickness, 0);
      expect(bar.indicatorLens, glass.IndicatorLensOptics.native);
      await _select(t, 2);
      final filter = find.byType(glass.GlassSegmentedControl);
      double lift(Finder scope) {
        final parts = t.widgetList<AnimatedGlassIndicator>(
          find.descendant(
            of: scope,
            matching: find.byType(AnimatedGlassIndicator),
          ),
        );
        return parts.fold<double>(
          0,
          (m, v) => v.thickness > m ? v.thickness : m,
        );
      }

      expect(lift(_dock), 0);
      expect(lift(filter), 0);
      final rect = t.getRect(filter);
      final hand = await t.startGesture(
        Offset(rect.left + rect.width / 12, rect.center.dy),
      );
      await t.pump();
      await t.pump(const Duration(milliseconds: 150));
      for (var i = 0; i < 6; i++) {
        await hand.moveBy(Offset(rect.width / 18, 0));
        await t.pump(const Duration(milliseconds: 18));
      }
      expect(lift(filter), greaterThan(0));
      expect(lift(_dock), 0);
      await hand.up();
      await t.pumpAndSettle();
      expect(lift(filter), 0);
      expect(find.text('学业服务'), findsOneWidget);
      final drag = await t.startGesture(t.getCenter(_tab(2)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      await drag.moveBy(const Offset(-25, 0));
      await t.pump(const Duration(milliseconds: 50));
      expect(lift(_dock), greaterThan(0));
      expect(lift(filter), 0);
      await drag.cancel();
      await t.pumpAndSettle();
      expect(lift(_dock), 0);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'drag the lens, change campus section and reverse tabs during flight',
    (t) async {
      await start(t, bottom: 32);
      expect(t.getBottomLeft(_tab(0)).dy, lessThanOrEqualTo(892 - 32));
      final origin = t.getCenter(_tab(0));
      final target = t.getCenter(_tab(2));
      final drag = await t.startGesture(origin);
      await t.pump(const Duration(milliseconds: 120));
      for (var i = 1; i <= 10; i++) {
        await drag.moveTo(Offset.lerp(origin, target, i / 10)!);
        await t.pump(const Duration(milliseconds: 16));
      }
      await drag.up();
      await t.pumpAndSettle();
      expect(
        t.widget<glass.GlassTabBar>(_dock).selectedIndex,
        const DockOrder().indexOf(WikiTab.values[2]),
      );
      final segments = find.byType(glass.GlassSegmentedControl);
      expect(segments, findsOneWidget);
      final rect = t.getRect(segments);
      await t.tapAt(Offset(rect.right - rect.width / 12, rect.center.dy));
      await t.pumpAndSettle();
      expect(find.text('站点资料'), findsOneWidget);
      for (final index in [1, 3, 0, 2]) {
        await t.tapAt(t.getCenter(_tab(index)));
        await t.pump();
        await t.pump(const Duration(milliseconds: 57));
      }
      await t.pumpAndSettle();
      expect(find.text('站点资料'), findsOneWidget);
      expect(
        t.widget<glass.GlassTabBar>(_dock).selectedIndex,
        const DockOrder().indexOf(WikiTab.values[2]),
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'elastic press cancels without firing and flat sheet returns a typed result',
    (t) async {
      int? action;
      await t.pumpWidget(
        MaterialApp(
          builder: (context, child) =>
              WikiStyle(look: WikiLook.liquid, child: child!),
          home: Scaffold(
            body: Center(
              child: Builder(
                builder: (context) => WikiElastic(
                  child: FilledButton(
                    onPressed: () async {
                      action = await showWikiSheet<int>(
                        context,
                        (inner) => TextButton(
                          onPressed: () => Navigator.of(inner).pop(7),
                          child: const Text('确认选择'),
                        ),
                      );
                    },
                    child: const Text('详情'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final trigger = find.text('详情');
      final box = t.renderObject<RenderBox>(trigger);
      final atRest = ElasticPress.paintBoundsOf(box).size.width;
      final hand = await t.startGesture(t.getCenter(trigger));
      await t.pump();
      await t.pump(const Duration(milliseconds: 115));
      expect(ElasticPress.paintBoundsOf(box).size.width, greaterThan(atRest));
      await hand.moveBy(const Offset(11, 3));
      await t.pump(const Duration(milliseconds: 16));
      await hand.cancel();
      await t.pumpAndSettle();
      expect(ElasticPress.paintBoundsOf(box).size.width, closeTo(atRest, .01));
      expect(find.byType(glass.GlassModalSheet), findsNothing);
      await _tap(t, trigger);
      expect(find.byType(glass.GlassModalSheet), findsNothing);
      expect(find.byType(BottomSheet), findsOneWidget);
      await _tap(t, find.text('确认选择'));
      expect(action, 7);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'scroll past the glass bar and retain the list when a route covers the dock',
    (t) async {
      await start(t, size: const Size(390, 710), bottom: 34);
      final list = find.byKey(const ValueKey('home-scroll'));
      final scroll = t.state<ScrollableState>(
        find.descendant(of: list, matching: find.byType(Scrollable)).first,
      );
      await t.drag(list, const Offset(0, -900));
      await t.pumpAndSettle();
      expect(scroll.position.pixels, greaterThan(0));
      expect(scroll.position.extentAfter, closeTo(0, .1));
      final offset = scroll.position.pixels;
      expect(find.text('校车').hitTestable(), findsOneWidget);
      expect(
        t.getBottomLeft(find.text('校车')).dy,
        lessThan(t.getTopLeft(_dock).dy),
      );
      final point = t.getCenter(_tab(1));
      await _openSettings(t);
      await t.tapAt(point);
      await t.pumpAndSettle();
      expect(_classic, findsOneWidget);
      await _tap(t, find.byType(BackButton).last);
      expect(
        t.widget<glass.GlassTabBar>(_dock).selectedIndex,
        const DockOrder().indexOf(WikiTab.values[3]),
      );
      await _select(t, 0);
      expect(scroll.position.pixels, closeTo(offset, .1));
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'a rapid theme and look change during a color tween stays on Settings',
    (t) async {
      await start(t);
      await _openSettings(t);
      await t.tap(find.text('深色'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 51));
      await t.tap(_classic);
      await t.pumpAndSettle();
      expect(saved['theme'], 'dark');
      expect(saved['classicStyle'], isTrue);
      expect(Theme.of(t.element(_classic)).brightness, Brightness.dark);
      expect(t.takeException(), isNull);
      await _tap(t, _classic);
      await _tap(t, find.byType(BackButton).last);
      expect(
        t.widget<glass.GlassTabBar>(_dock).selectedIndex,
        const DockOrder().indexOf(WikiTab.values[3]),
      );
      expect(restores, 1);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final (size, scale, bottom) in [
    (const Size(320, 640), 1.6, 24.0),
    (const Size(360, 780), 2.0, 32.0),
    (const Size(390, 844), 1.0, 36.0),
    (const Size(740, 350), 1.0, 12.0),
    (const Size(1024, 760), 1.2, 0.0),
  ]) {
    testWidgets(
      'glass, Material and classic tabs at $size scale $scale inset $bottom',
      (t) async {
        await start(t, size: size, scale: scale, bottom: bottom);
        void checkDock() {
          final dock = t.getRect(_dock);
          expect(dock.center.dx, closeTo(size.width / 2, 0.5));
          final slots = [
            for (final tab in WikiTab.values) t.getRect(_tab(tab.index)),
          ]..sort((a, b) => a.left.compareTo(b.left));
          expect(
            (slots.first.center.dx + slots.last.center.dx) / 2,
            closeTo(dock.center.dx, 0.5),
          );
          for (final slot in slots) {
            expect(slot.center.dy, closeTo(dock.center.dy, 0.5));
            expect(slot.width, closeTo(slots.first.width, 0.5));
          }
        }

        checkDock();
        await _select(t, 1);
        checkDock();
        await _select(t, 2);
        checkDock();
        await _openSettings(t);
        await _tap(t, _glass);
        await _tap(t, _classic);
        await _tap(t, find.byType(BackButton).last);
        expect(_dock, findsNothing);
        await _tap(t, find.text('校园').last);
        await _tap(t, find.text('课表').last);
        await _tap(t, find.text('首页').last);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'a toggle refracts while dragged, commits once and returns flat',
    (t) async {
      var value = false;
      var changes = 0;
      await t.pumpWidget(
        MaterialApp(
          home: WikiStyle(
            look: WikiLook.liquid,
            child: Scaffold(
              body: StatefulBuilder(
                builder: (context, update) => wikiSwitchTile(
                  context,
                  title: const Text('示例开关'),
                  value: value,
                  onChanged: (v) => update(() {
                    value = v;
                    changes++;
                  }),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final toggle = find.byType(glass.GlassSwitch);
      double intensity() => t
          .widgetList<GlassEffect>(
            find.descendant(of: toggle, matching: find.byType(GlassEffect)),
          )
          .fold<double>(
            0,
            (v, e) => e.interactionIntensity > v ? e.interactionIntensity : v,
          );
      expect(intensity(), 0);
      final r = t.getRect(toggle);
      final drag = await t.startGesture(Offset(r.left + 12, r.center.dy));
      await t.pump(const Duration(milliseconds: 170));
      await drag.moveBy(const Offset(12, 0));
      await t.pump(const Duration(milliseconds: 100));
      await drag.moveBy(const Offset(26, 0));
      await t.pump(const Duration(milliseconds: 50));
      expect(intensity(), greaterThan(0));
      await drag.up();
      await t.pumpAndSettle();
      expect(value, true);
      expect(changes, 1);
      expect(intensity(), 0);
      await _tap(t, find.text('示例开关'));
      expect(value, false);
      expect(changes, 2);
      await _tap(t, toggle);
      expect(value, true);
      expect(changes, 3);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'week settings morph from the trigger, Android back only dismisses the menu',
    (t) async {
      await start(t);
      await _select(t, 1);
      final button = find.byTooltip('课表设置');
      final menu = find.byType(popup.PopupMenu);
      expect(find.byType(popup.PopupAnchor), findsNWidgets(2));
      expect(menu, findsNothing);
      await t.tap(button);
      await t.pump();
      await t.pump(const Duration(milliseconds: 90));
      expect(menu, findsOneWidget);
      await t.pumpAndSettle();
      expect(find.text('青山校区作息'), findsNothing);
      await _tap(t, find.text('作息表'));
      expect(find.text('青山校区作息'), findsWidgets);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(menu, findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(menu, findsNothing);
      expect(find.text('青山校区作息'), findsNothing);
      expect(
        t.widget<glass.GlassTabBar>(_dock).selectedIndex,
        const DockOrder().indexOf(WikiTab.values[1]),
      );
      await _tap(t, button);
      await _tap(t, find.text('作息表'));
      await _tap(t, find.text('青山校区作息').last);
      expect(menu, findsNothing);
      expect(find.textContaining('青山作息'), findsWidgets);
      await _tap(t, button);
      await t.tapAt(const Offset(12, 510));
      await t.pumpAndSettle();
      expect(menu, findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('底栏预览的首末镜片使用同一坐标，按压中无额外光晕', (t) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    for (final dark in [false, true]) {
      for (final dense in [false, true]) {
        final slots = dense
            ? const DockOrder()
                  .remove('wallet')
                  .remove('profile')
                  .add('/tools/times')
                  .add('/study/status')
            : const DockOrder();
        final design = WikiDesign(dock: slots)
            .paint(
              WikiDesign.dockZone(slots.slots.first),
              const AreaStyle(accent: 0xd22e4a, mode: SurfaceMode.tint),
            )
            .paint(
              WikiDesign.dockZone(slots.slots.last),
              const AreaStyle(accent: 0x059071, mode: SurfaceMode.tint),
            );
        final theme = ThemeData(
          useMaterial3: true,
          brightness: dark ? Brightness.dark : Brightness.light,
        );
        final width = dense ? 320.0 : 393.0;
        t.view.physicalSize = Size(width, 780);
        for (final sample in [false, true]) {
          await t.pumpWidget(
            MaterialApp(
              theme: theme,
              home: WikiStyle(
                look: WikiLook.liquid,
                design: design,
                child: Scaffold(
                  body: sample
                      ? Center(
                          child: SizedBox(
                            width: width - 28,
                            child: StyleExample(
                              design: design,
                              theme: theme,
                              layout: const HomeLayout(),
                            ),
                          ),
                        )
                      : DockEditor(
                          design: design,
                          theme: theme,
                          onChanged: (_) {},
                        ),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          final bar = t.widget<glass.GlassTabBar>(_dock);
          expect(bar.tabs.length, dense ? 6 : 5);
          expect(bar.tabs.every((tab) => tab.glowColor == null), isTrue);
          expect(bar.interactionGlowColor, Colors.transparent);
          final sampleBounds = t.getRect(find.byType(DockSample));
          expect(
            find.ancestor(of: _dock, matching: find.byType(FittedBox)),
            findsNothing,
          );
          for (final index in [slots.slots.length - 1, 0]) {
            final tab = find.bySemanticsIdentifier('preview-slot-$index');
            final center = t.getCenter(tab);
            final pointer = await t.startGesture(center);
            await t.pump();
            for (var tick = 0; tick < 26; tick++) {
              await t.pump(const Duration(milliseconds: 16));
            }
            final lenses = t
                .widgetList<AnimatedGlassIndicator>(
                  find.descendant(
                    of: _dock,
                    matching: find.byType(AnimatedGlassIndicator),
                  ),
                )
                .where((v) => v.thickness > 0);
            expect(lenses, isNotEmpty);
            for (final lens in lenses) {
              final x = lens.alignment.resolve(TextDirection.ltr).x;
              expect(x, closeTo(index == 0 ? -1 : 1, .06));
            }
            final target = t.getRect(tab);
            expect(target.left - sampleBounds.left, greaterThan(6));
            expect(sampleBounds.right - target.right, greaterThan(6));
            expect(target.top - sampleBounds.top, greaterThan(4));
            expect(sampleBounds.bottom - target.bottom, greaterThan(4));
            await pointer.up();
            await t.pumpAndSettle();
            final current = t.widget<glass.GlassTabBar>(_dock);
            expect(current.selectedIndex, index);
            final style = design.style(WikiDesign.dockZone(slots.slots[index]));
            final palette = style.resolve(
              theme.colorScheme,
              fill: theme.colorScheme.primaryContainer,
            );
            expect(current.indicatorColor, palette.fill);
            expect(current.selectedIconColor, palette.emphasis);
          }
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox.shrink());
        }
      }
    }
  });
}
