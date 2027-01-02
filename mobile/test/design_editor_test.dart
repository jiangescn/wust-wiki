import 'package:wust_wiki/blog_surface.dart';
import 'package:wust_wiki/countdown.dart';
import 'package:wust_wiki/style_example.dart';
import 'package:wust_wiki/navigation_catalog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/home_layout.dart';
import 'package:wust_wiki/home_tools.dart';
import 'package:wust_wiki/main.dart';
import 'package:wust_wiki/wiki_glass.dart';
import 'package:wust_wiki/wiki_style.dart';

Finder key(String name) => find.byKey(ValueKey(name));
Finder tab(int index) => find.bySemanticsIdentifier('wiki-tab-$index');
Future<void> tap(WidgetTester t, Finder target) async {
  await t.ensureVisible(target.last);
  await t.pumpAndSettle();
  await t.tap(target.last);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

Future<void> select(WidgetTester t, int index) async {
  await t.tapAt(t.getCenter(tab(index)));
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('custom fills stay readable in both themes, inherited and reset independently', () {
    final tool = WikiDesign.tool('/study/grades');
    const group = AreaStyle(mode: SurfaceMode.tint, accent: 0x007b7e);
    const other = AreaStyle(
      mode: SurfaceMode.custom,
      accent: 0x2468af,
      background: 0xffefed,
    );
    final local = const WikiDesign(
      seed: 0x818192,
      radius: 13,
      density: ViewDensity.compact,
      navLabels: false,
      showRooms: false,
      showTeachers: true,
      motion: MotionChoice.calm,
      coloredIcons: false,
      showCampusDescriptions: false,
      showDate: false,
    ).paint(ColorZone.study, group).paint(tool, other);
    final restored = WikiDesign.restore(local.encode());
    expect(restored.encode(), local.encode());
    expect(restored.style(tool, parent: ColorZone.study).background, 0xffefed);
    expect(
      restored
          .paint(tool, const AreaStyle())
          .style(tool, parent: ColorZone.study)
          .accent,
      group.accent,
    );
    expect(WikiDesign.restore('broken').areas, isEmpty);
    expect(
      WikiDesign.restore('{"seed":-1,"areas":{"a":1},"motion":true}').seed,
      isNull,
    );
    for (final brightness in Brightness.values) {
      final c = ColorScheme.fromSeed(
        seedColor: Colors.teal,
        brightness: brightness,
      );
      for (final rgb in [
        ...paletteSeeds,
        0xffffff,
        0,
        0x7f7f7f,
        0xffff00,
        0x800040,
      ]) {
        for (final mode in SurfaceMode.values) {
          final tones = AreaStyle(
            mode: mode,
            accent: rgb,
            background: rgb,
          ).resolve(c, fill: c.surface);
          for (final pair in [
            (tones.fill, tones.ink),
            (tones.fill, tones.muted),
            (tones.accent, tones.onAccent),
            (tones.tint, tones.onTint),
          ]) {
            expect(contrastRatio(pair.$1, pair.$2), greaterThanOrEqualTo(4.5));
          }
        }
      }
    }
  });

  test(
    'switching away from tint preserves the chosen icon tint after a restart',
    () {
      final c = ColorScheme.fromSeed(seedColor: Colors.blue);
      for (final mode in SurfaceMode.values) {
        final style = AreaStyle(
          mode: mode,
          accent: 0x8c6929,
          background: 0x223344,
          strength: 53,
        );
        final original = style.resolve(c, fill: c.surface);
        final stored = const WikiDesign()
            .paint(ColorZone.study, style)
            .encode();
        final saved = WikiDesign.restore(stored)
            .resolve(ColorZone.study, c, fill: c.surface);
        expect(saved.fill, original.fill);
        expect(saved.tint, original.tint);
        expect(saved.accent, original.accent);
      }
    },
  );

  test('glass switches to two-pass optics only on supporting renderers', () {
    expect(WikiGlass.qualityFor(true), glass.GlassQuality.premium);
    expect(WikiGlass.qualityFor(false), glass.GlassQuality.standard);
    final track = WikiGlass.track(const ColorScheme.light());
    expect(track.thickness, 0);
    expect(track.blur, 0);
    expect(track.glassColor.a, 1);
  });

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Map<String, dynamic> prefs;
  setUpAll(() async {
    await nativeData;
  });
  setUp(() {
    prefs = {'theme': 'light', 'systemSeed': 0xff246809, 'liquidGlass': true};
    messenger.setMockMethodCallHandler(platform, (call) async {
      if (call.method == 'restore') return prefs;
      if (call.method == 'loadAppearance') return prefs;
      if (call.method == 'saveAppearance' || call.method == 'save') {
        prefs.addAll(Map<String, dynamic>.from(call.arguments as Map));
      }
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(platform, null));

  Future<void> start(
    WidgetTester t, {
    Size size = const Size(412, 892),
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

  Future<void> settings(WidgetTester t) async {
    await select(t, 3);
    await tap(t, key('open-design'));
  }

  test(
    'separate tool and group channels survive serialization in either order',
    () {
      const brand = 0x007b7e;
      const paper = 0xf5efde;
      final key = WikiDesign.tool('/study/grades');
      for (final rootColor in [true, false]) {
        const tint = AreaStyle(accent: brand);
        const surface = AreaStyle(mode: SurfaceMode.custom, background: paper);
        final d = const WikiDesign()
            .paint(ColorZone.study, rootColor ? tint : surface)
            .paint(key, rootColor ? surface : tint);
        final pref = WikiDesign.restore(d.encode());
        final area = pref.style(key, parent: ColorZone.study);
        expect(area.accent, brand);
        expect(area.background, paper);
        for (final brightness in Brightness.values) {
          final c = ColorScheme.fromSeed(
            seedColor: Colors.blue,
            brightness: brightness,
          );
          final custom = area.resolve(c, fill: c.surface);
          expect(custom.fill, opaque(paper));
          expect(custom.accent, opaque(brand));
          final onlyAccent = tint.resolve(c, fill: c.surface);
          expect(onlyAccent.fill, c.surface);
          expect(onlyAccent.fillChanged, isFalse);
          final onlyPaper = surface.resolve(
            c,
            fill: c.surface,
            fallbackAccent: c.tertiary,
          );
          expect(onlyPaper.accent, c.tertiary);
          expect(onlyPaper.accentChanged, isFalse);
          expect(
            contrastRatio(custom.emphasis, custom.fill),
            greaterThanOrEqualTo(4.5),
          );
        }
      }
    },
  );

  testWidgets(
    'exam picker previews independent badge, date and card, and saves both',
    (t) async {
      await start(t);
      await settings(t);
      await tap(t, find.text('分区'));
      await tap(t, key('color-exams'));
      final badge = find.descendant(
        of: find.byType(StyleExample),
        matching: find.byType(ExamTimeBadge),
      );
      final panel = find.ancestor(of: badge, matching: find.byType(BlogPanel));
      Color? card() => t
          .widget<Material>(
            find.descendant(of: panel, matching: find.byType(Material)).first,
          )
          .color;
      Color? chip() =>
          (t
                      .widget<DecoratedBox>(
                        find
                            .descendant(
                              of: badge,
                              matching: find.byType(DecoratedBox),
                            )
                            .first,
                      )
                      .decoration
                  as BoxDecoration)
              .color;
      Color? date() => t.widget<Text>(find.text('12月27日 09:00')).style!.color;
      final original = card();
      final normalChip = chip();
      expect(
        normalChip,
        Theme.of(t.element(badge)).colorScheme.tertiaryContainer,
      );
      expect(find.text('用于考试时间和倒计时'), findsOneWidget);
      await tap(t, key('custom-accent'));
      await tap(t, key('swatch-${0x007b7e}'));
      await tap(t, key('apply-rgb'));
      expect(card(), original);
      expect(chip(), opaque(0x007b7e));
      expect(date(), readableAccent(original!, opaque(0x007b7e)));
      await tap(t, key('surface-custom'));
      await tap(t, key('swatch-${0xb43979}'));
      await tap(t, key('apply-rgb'));
      expect(card(), opaque(0xb43979));
      expect(chip(), opaque(0x007b7e));
      expect(contrastRatio(date()!, card()!), greaterThanOrEqualTo(4.5));
      await tap(t, find.widgetWithText(ChoiceChip, '默认强调色'));
      expect(chip(), normalChip);
      expect(card(), opaque(0xb43979));
      await tap(t, key('custom-accent'));
      await tap(t, key('swatch-${0x007b7e}'));
      await tap(t, key('apply-rgb'));
      await tap(t, key('apply-area'));
      await tap(t, key('apply-design'));
      final stored = WikiDesign.restore(prefs['wikiDesign']);
      expect(stored.style(ColorZone.exams).accent, 0x007b7e);
      expect(stored.style(ColorZone.exams).background, 0xb43979);
      expect(stored.style(ColorZone.countdown).empty, isTrue);
      await start(t);
      await settings(t);
      await tap(t, find.text('分区'));
      await tap(t, key('color-exams'));
      expect(card(), opaque(0xb43979));
      expect(chip(), opaque(0x007b7e));
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('首页平均分与主修进度等高，主题色更新考试与紫色图标，分区强调色优先', (t) async {
    Future<void> home(
      WikiDesign design, {
      double width = 360,
      bool classic = false,
    }) async {
      prefs['classicStyle'] = classic;
      prefs['wikiDesign'] = design.encode();
      await start(t, size: Size(width, 1120));
      final stats = key('tool-/study/course-grade-stats');
      final adjacent = key('tool-/study/credits');
      expect(t.getSize(stats).height, t.getSize(adjacent).height);
      expect(t.getTopLeft(stats).dy, t.getTopLeft(adjacent).dy);
      final label = find.descendant(of: stats, matching: find.byType(Text));
      expect(t.widget<Text>(label).maxLines, 1);
      expect(t.widget<Text>(label).data, '平均分');
      expect(t.takeException(), isNull);
    }

    Color? icon(Finder tile, IconData data) => t
        .widget<Icon>(
          find.descendant(of: tile, matching: find.byIcon(data)).first,
        )
        .color;
    Color? examIcon() => icon(key('exams-link'), Icons.assignment_outlined);
    Color? statsIcon() =>
        icon(key('tool-/tools/gpa'), Icons.calculate_outlined);
    for (final classic in [false, true]) {
      await home(const WikiDesign(), classic: classic);
      final original = examIcon(), purple = statsIcon();
      const personal = WikiDesign(seed: 0x007b7e);
      await home(personal, classic: classic);
      expect(examIcon(), isNot(original));
      expect(statsIcon(), isNot(purple));
      const custom = AreaStyle(accent: 0xb43979);
      await home(personal.paint(ColorZone.exams, custom), classic: classic);
      final theme = Theme.of(t.element(key('tool-/tools/gpa')));
      expect(
        examIcon(),
        custom
            .resolve(theme.colorScheme, fill: theme.colorScheme.surface)
            .onTint,
      );
      await home(personal, classic: classic, width: 320);
    }
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets(
    'apply HEX to a single block, keep theme, restart and discard another edit',
    (t) async {
      await start(t);
      await settings(t);
      await tap(t, key('swatch-${0x007b7e}'));
      await tap(t, find.text('分区'));
      await tap(t, key('color-schedule'));
      await tap(t, key('surface-custom'));
      await t.enterText(key('rgb-input'), '#abc');
      await t.pumpAndSettle();
      expect(t.widget<FilledButton>(key('apply-rgb')).onPressed, isNull);
      await t.enterText(key('rgb-input'), '#391245');
      await t.pumpAndSettle();
      await tap(t, key('apply-rgb'));
      await tap(t, key('apply-area'));
      await tap(t, find.text('布局'));
      await tap(t, find.text('紧凑'));
      await tap(t, find.text('课程显示教师'));
      await tap(t, find.text('底栏'));
      await tap(t, find.text('底栏显示文字'));
      await tap(t, key('apply-design'));
      final saved = WikiDesign.restore(prefs['wikiDesign']);
      expect(saved.seed, 0x007b7e);
      expect(saved.style(ColorZone.schedule).background, 0x391245);
      expect(saved.showTeachers, isTrue);
      expect(saved.density, ViewDensity.compact);
      expect(saved.navLabels, isFalse);
      await start(t);
      expect(
        t
            .widget<glass.GlassTabBar>(find.byType(glass.GlassTabBar))
            .tabs
            .every((e) => e.label == null),
        isTrue,
      );
      final card = find
          .ancestor(of: key('schedule-link'), matching: find.byType(Material))
          .first;
      expect(t.widget<Material>(card).color, const Color(0xff391245));
      await settings(t);
      await tap(t, find.byTooltip('恢复默认样式'));
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(prefs['wikiDesign'], saved.encode());
      await tap(t, key('open-design'));
      await tap(t, find.byTooltip('恢复默认样式'));
      await tap(t, key('apply-design'));
      expect(prefs['wikiDesign'], const WikiDesign().encode());
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'all areas, overrides and icons-only remain navigable at 320 dp',
    (t) async {
      var style = const WikiDesign(
        navLabels: false,
        radius: 0,
        showCampusDescriptions: false,
        showDate: false,
        showTeachers: true,
        showRooms: false,
        coloredIcons: false,
      );
      for (final zone in ColorZone.values) {
        style = style.paint(
          zone,
          const AreaStyle(
            mode: SurfaceMode.custom,
            background: 0x102438,
            accent: 0xfdab41,
          ),
        );
      }
      style = style.paint(
        WikiDesign.tool('/study/grades'),
        const AreaStyle(mode: SurfaceMode.custom, background: 0xeafcd1),
      );
      prefs['wikiDesign'] = style.encode();
      prefs.addAll(
        const HomeLayout(columns: {HomePanel.study: 4, HomePanel.life: 3})
            .preferences,
      );
      await start(t, size: const Size(320, 800));
      expect(
        t
            .widget<glass.GlassTabBar>(find.byType(glass.GlassTabBar))
            .settings
            ?.glassColor,
        const Color(0xff102438),
      );
      final material = find
          .descendant(
            of: key('tool-/study/grades'),
            matching: find.byType(Material),
          )
          .first;
      expect(t.widget<Material>(material).color, const Color(0xffeafcd1));
      await select(t, 1);
      await select(t, 2);
      expect(find.byType(WikiGlassSegments), findsOneWidget);
      final filter = t.widget<glass.GlassSegmentedControl>(
        find.byType(glass.GlassSegmentedControl),
      );
      expect(filter.quality, WikiGlass.lensQuality);
      expect(filter.indicatorLens, glass.IndicatorLensOptics.segmentedControl);
      expect(filter.backgroundColor, const Color(0xff102438));
      expect(find.text('宿舍信息、环境配置、缴费'), findsNothing);
      await select(t, 3);
      await select(t, 0);
      expect(find.byType(HomeToolGroup), findsWidgets);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final classic in [false, true]) {
    testWidgets(
      'icons-only semantics, large text and reduced motion in classic=$classic',
      (t) async {
        prefs['classicStyle'] = classic;
        prefs['wikiDesign'] = const WikiDesign(
          motion: MotionChoice.off,
          navLabels: false,
          density: ViewDensity.compact,
          radius: 36,
          showDate: false,
        ).encode();
        prefs.addAll(
          const HomeLayout(
            face: ClockFace.progress,
            columns: {HomePanel.study: 4},
          ).preferences,
        );
        await start(t, size: const Size(320, 720), scale: 2);
        expect(find.byType(glass.GlassTabBar), findsNothing);
        expect(
          MediaQuery.disableAnimationsOf(t.element(find.byType(Dashboard))),
          isTrue,
        );
        for (final label in ['校园', '课表', '个人', '首页']) {
          final target = find.bySemanticsLabel(label).last;
          await t.tapAt(t.getCenter(target));
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
        }
        await tap(t, find.byTooltip('编辑首页'));
        await tap(t, key('edit-schedule'));
        await tap(t, key('clock-picker'));
        await tap(t, key('clock-cardinal'));
        await tap(t, key('apply-clock'));
        await tap(t, key('apply-area'));
        await tap(t, find.text('完成'));
        expect(
          HomeLayout.restore(prefs['homeLayout'], null).face,
          ClockFace.cardinal,
        );
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'inline color changes commit with the home layout, or cancel with it',
    (t) async {
      await start(t);
      await tap(t, find.byTooltip('编辑首页'));
      await tap(t, key('edit-schedule'));
      await tap(t, key('surface-strong'));
      await tap(t, key('apply-area'));
      await tap(t, key('toggle-exams'));
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(prefs['wikiDesign'], isNull);
      expect(prefs['homeLayout'], isNull);
      await tap(t, find.byTooltip('编辑首页'));
      await tap(t, key('edit-schedule'));
      await tap(t, key('surface-strong'));
      await tap(t, key('apply-area'));
      await tap(t, key('edit-schedule'));
      await tap(t, key('clock-picker'));
      await tap(t, find.byTooltip('时钟配色'));
      await tap(t, key('custom-accent'));
      await tap(t, key('swatch-${0xb43979}'));
      await tap(t, key('apply-rgb'));
      await tap(t, key('apply-area'));
      await tap(t, key('apply-clock'));
      await tap(t, key('apply-area'));
      final tool = key('edit-/study/grades');
      await t.ensureVisible(tool);
      await t.pumpAndSettle();
      await t.tap(tool);
      await t.pumpAndSettle();
      await tap(t, key('surface-tint'));
      await tap(t, key('apply-area'));
      await t.drag(key('home-scroll'), const Offset(0, 540));
      await t.pumpAndSettle();
      await tap(t, key('toggle-exams'));
      await tap(t, find.text('完成'));
      await start(t);
      final saved = WikiDesign.restore(prefs['wikiDesign']);
      expect(saved.style(ColorZone.schedule).mode, SurfaceMode.strong);
      expect(saved.style(ColorZone.clock).accent, 0xb43979);
      expect(
        saved.style(WikiDesign.tool('/study/grades')).mode,
        SurfaceMode.tint,
      );
      expect(find.text('近两周考试'), findsNothing);
      expect(find.text('成绩查询'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  test(
    'dock order validates old preferences and keeps color and page identities',
    () {
      const original = DockOrder();
      expect(DockOrder.catalog.length, 22);
      expect(DockOrder.catalog[countdownEntry.path]?.label, '考试倒计时');
      expect(original.hidden, isEmpty);
      expect(original.ids, ['home', 'wallet', 'schedule', 'campus', 'profile']);
      final old = original.remove('wallet');
      expect(
        WikiDesign.restore('{"dock":["home","schedule","campus","profile"]}')
            .dock
            .ids,
        original.ids,
      );
      expect(
        WikiDesign.restore('{"dock":["campus","schedule","home","profile"]}')
            .dock
            .ids,
        ['campus', 'schedule', 'home', 'profile'],
      );
      expect(
        WikiDesign.restore(WikiDesign(dock: old).encode()).dock.ids,
        old.ids,
      );
      expect(DockOrder.catalog['wallet']?.tab, WikiTab.wallet);
      expect(WikiDesign.dockZone(original.slots[1]), ColorZone.dockWallet);
      expect(old.add('wallet').ids, original.ids);
      const card = '/services/campus-card';
      expect(DockOrder.catalog[card]?.label, '一卡通');
      final migrated = WikiDesign.restore(
        '{"dock":["/services/electricity","/services/campus-card","home"],'
        '"areas":{"dock:/services/electricity":{"accent":111},'
        '"tool:/services/electricity":{"accent":222}}}',
      );
      expect(migrated.dock.ids, [card, 'home']);
      expect(
        migrated.style(WikiDesign.dockZone(migrated.dock.slots.first)).accent,
        111,
      );
      expect(migrated.style(WikiDesign.tool(card)).accent, 222);
      expect(WikiDesign.restore('{"seed":42}').dock.ids, original.ids);
      expect(DockOrder.restore([null, 42, 'broken']).ids, original.ids);
      final order = DockOrder.restore([
        'profile',
        'profile',
        null,
        'bad',
        '/tools/times',
        'campus',
        'schedule',
        '/tools/gpa',
        'home',
      ]);
      expect(order.ids, [
        'profile',
        '/tools/times',
        'campus',
        'schedule',
        '/tools/gpa',
      ]);
      expect(order.slots.last.switcher, isTrue);
      expect(order.hidden, [WikiTab.home]);
      expect(order.indexOf(WikiTab.home), 5);
      expect(order.add('home'), same(order));
      expect(order.replace(1, 'profile'), same(order));
      expect(DockOrder.restore(['schedule']).remove('schedule').ids, [
        'schedule',
      ]);
      final design = WikiDesign(dock: order)
          .paint(
            WikiDesign.dockZone(order.slots.first),
            const AreaStyle(accent: 0x123456),
          )
          .paint(
            WikiDesign.dockZone(order.slots[1]),
            const AreaStyle(accent: 0x234567),
          );
      final back = WikiDesign.restore(
        design.copyWith(dock: order.move(0, 4)).encode(),
      );
      expect(
        back.style(WikiDesign.dockZone(back.dock.slots[4])).accent,
        0x123456,
      );
      expect(
        back.style(WikiDesign.dockZone(back.dock.slots.first)).accent,
        0x234567,
      );
    },
  );
  testWidgets(
    'style previews use draft colors, switch brightness locally and cancel',
    (t) async {
      await start(t);
      await settings(t);
      final sample = key('schedule-preview');
      final before = Theme.of(t.element(sample)).colorScheme.primary;
      await tap(t, key('swatch-${0x007b7e}'));
      expect(Theme.of(t.element(sample)).colorScheme.primary, isNot(before));
      await t.tap(key('sample-brightness'));
      await t.pumpAndSettle();
      expect(Theme.of(t.element(sample)).brightness, Brightness.dark);
      expect(
        Theme.of(t.element(key('apply-design'))).brightness,
        Brightness.light,
      );
      await tap(t, find.text('布局'));
      expect(find.textContaining('陈老师'), findsNothing);
      await tap(t, find.text('课程显示教师'));
      expect(find.textContaining('陈老师'), findsOneWidget);
      await tap(t, find.text('底栏'));
      await tap(t, key('dock-remove-profile'));
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(
        WikiDesign.restore(prefs['wikiDesign']).dock.ids,
        const DockOrder().ids,
      );
      expect(WikiDesign.restore(prefs['wikiDesign']).seed, isNull);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('个人页添加钱包，底栏切换后可回到上一页，替换为一卡通仍是独立入口', (t) async {
    prefs['wikiDesign'] = WikiDesign(dock: const DockOrder().remove('wallet'))
        .encode();
    await start(t);
    expect(tab(4), findsNothing);
    await settings(t);
    await tap(t, find.text('底栏'));
    await tap(t, key('dock-add'));
    await tap(t, key('dock-option-wallet'));
    await tap(t, key('apply-design'));
    expect(
      WikiDesign.restore(prefs['wikiDesign']).dock.ids,
      const DockOrder().ids,
    );
    await select(t, 4);
    expect(find.text('登录学校账号'), findsOneWidget);
    expect(
      t.widget<glass.GlassTabBar>(find.byType(glass.GlassTabBar)).selectedIndex,
      1,
    );
    await select(t, 0);
    await settings(t);
    await tap(t, find.text('底栏'));
    await tap(t, key('dock-replace-wallet'));
    await tap(t, key('dock-option-/services/campus-card'));
    await tap(t, key('apply-design'));
    expect(tab(4), findsNothing);
    await tap(
      t,
      find.bySemanticsIdentifier('wiki-entry-/services/campus-card'),
    );
    expect(find.text('登录学校账号'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(key('open-design'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'dock editor adds, replaces, drags, tries a shortcut, and persists on finish',
    (t) async {
      await start(t);
      await settings(t);
      await tap(t, find.text('底栏'));
      await tap(t, key('dock-remove-wallet'));
      await tap(t, key('dock-add'));
      await tap(t, key('dock-option-/study/status'));
      expect(key('dock-item-/study/status'), findsOneWidget);
      await tap(t, key('dock-replace-/study/status'));
      await tap(t, key('dock-option-/tools/times'));
      final handle = key('dock-drag-/tools/times');
      final to = t.getCenter(key('dock-drag-home'));
      final startPoint = t.getCenter(handle);
      final drag = await t.startGesture(startPoint);
      await t.pump();
      for (var i = 1; i <= 16; i++) {
        await drag.moveTo(
          Offset.lerp(startPoint, to.translate(0, -34), i / 16)!,
        );
        await t.pump(const Duration(milliseconds: 30));
      }
      await t.pump(const Duration(milliseconds: 360));
      await drag.up();
      await t.pumpAndSettle();
      expect(
        t.getTopLeft(handle).dy,
        lessThan(t.getTopLeft(key('dock-drag-home')).dy),
      );
      await t.tapAt(t.getCenter(find.bySemanticsIdentifier('preview-slot-0')));
      await t.pumpAndSettle();
      expect(key('apply-design'), findsOneWidget);
      expect(find.text('08:20 — 09:05'), findsNothing);
      await tap(t, key('dock-remove-profile'));
      await tap(t, key('apply-design'));
      final order = WikiDesign.restore(prefs['wikiDesign']).dock;
      expect(order.ids, ['/tools/times', 'home', 'schedule', 'campus']);
      await start(t);
      expect(find.byType(glass.GlassTabBar), findsOneWidget);
      expect(
        t
            .widget<glass.GlassTabBar>(find.byType(glass.GlassTabBar))
            .selectedIndex,
        1,
      );
      await tap(t, find.bySemanticsIdentifier('wiki-entry-pages'));
      await tap(t, find.text('个人'));
      expect(find.text('设置'), findsWidgets);
      expect(
        t
            .widget<glass.GlassTabBar>(find.byType(glass.GlassTabBar))
            .selectedIndex,
        4,
      );
      await tap(t, find.bySemanticsIdentifier('wiki-entry-/tools/times'));
      expect(find.text('08:20 — 09:05'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('设置'), findsWidgets);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final look in WikiLook.values) {
    testWidgets(
      'six slots and hidden pages at 320px 200 percent in ${look.name}',
      (t) async {
        prefs.addAll({
          'liquidGlass': look == WikiLook.liquid,
          'classicStyle': look == WikiLook.classic,
          'wikiDesign': WikiDesign(
            dock: DockOrder.restore([
              '/services/library',
              '/tools/countdown',
              '/settings',
              'campus',
              '/study/status',
            ]),
          ).encode(),
        });
        await start(t, size: const Size(320, 700), scale: 2);
        // The tab's semantic boundary can sit above a separate gesture layer.
        final pages = find.bySemanticsIdentifier('wiki-entry-pages');
        expect(pages, findsOneWidget);
        await t.tapAt(t.getCenter(pages));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(find.text('个人'), findsOneWidget);
        await tap(t, find.text('课表'));
        expect(find.byTooltip('选择教学周'), findsOneWidget);
        await tap(t, find.bySemanticsIdentifier('wiki-entry-/settings'));
        expect(key('open-design'), findsNothing);
        expect(key('wiki-classic-setting'), findsOneWidget);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        await t.tapAt(t.getCenter(pages));
        await t.pumpAndSettle();
        await tap(t, find.text('个人'));
        expect(key('open-design'), findsOneWidget);
        await tap(t, key('open-design'));
        await tap(t, find.text('底栏'));
        await tap(t, key('dock-reset'));
        await tap(t, key('apply-design'));
        expect(
          WikiDesign.restore(prefs['wikiDesign']).dock.ids,
          const DockOrder().ids,
        );
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
  testWidgets('glass shortcut waits for release and ignores a cancelled drag', (
    t,
  ) async {
    prefs['wikiDesign'] = WikiDesign(
      dock: const DockOrder().replace(1, '/tools/times'),
    ).encode();
    await start(t);
    final times = find.bySemanticsIdentifier('wiki-entry-/tools/times');
    final hand = await t.startGesture(t.getCenter(times));
    await t.pump(const Duration(milliseconds: 230));
    expect(find.text('08:20 — 09:05'), findsNothing);
    await hand.cancel();
    await t.pumpAndSettle();
    expect(find.text('08:20 — 09:05'), findsNothing);
    await tap(t, times);
    expect(find.text('08:20 — 09:05'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
