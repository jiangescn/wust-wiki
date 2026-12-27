import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ClipPathLayer;
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/archive_motion.dart';
import 'package:wust_wiki/page_effect.dart';
import 'package:wust_wiki/tab_deck.dart';
import 'package:wust_wiki/wiki_dock.dart';
import 'package:wust_wiki/wiki_motion.dart';
import 'package:wust_wiki/wiki_page.dart';
import 'package:wust_wiki/wiki_style.dart';

class _Host extends StatefulWidget {
  const _Host({required this.design, this.look = WikiLook.expressive});
  final WikiDesign design;
  final WikiLook look;
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  final deck = GlobalKey<WikiTabDeckState>();
  var selected = WikiTab.home;
  final choices = <int>[];
  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: ThemeData(pageTransitionsTheme: wikiTransitionsFor(widget.design)),
    builder: (_, child) =>
        WikiStyle(look: widget.look, design: widget.design, child: child!),
    home: Scaffold(
      body: WikiTabDeck(
        key: deck,
        selected: selected,
        page: (page) => ListView.builder(
          key: PageStorageKey(page.name),
          itemCount: 60,
          itemBuilder: (_, i) =>
              SizedBox(height: 60, child: Text('${page.title} $i')),
        ),
      ),
      bottomNavigationBar: WikiDock(
        index: widget.design.dock.indexOf(selected),
        onScrub: (p) => deck.currentState!.scrub(p),
        onScrubEnd: (i, v) => deck.currentState!.finish(i, v),
        onSelected: (i) {
          choices.add(i);
          final to = widget.design.dock.slots[i].tab;
          if (to != null) setState(() => selected = to);
        },
      ),
    ),
  );
}

Finder slot(int i) => find.bySemanticsIdentifier('wiki-tab-$i');
Finder page(WikiTab tab) => find.byKey(PageStorageKey(tab.name));
PagePlane plane(WidgetTester t, WikiTab tab) => t.widget<PagePlane>(
  find.ancestor(of: page(tab), matching: find.byType(PagePlane)).first,
);

Future<void> show(
  WidgetTester t,
  WikiDesign design, {
  WikiLook look = WikiLook.expressive,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(400, 760);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(_Host(design: design, look: look));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('经典翻页的两层透明卡片只在交接边缘相接，不叠印文字', (t) async {
    final expanded = ValueNotifier(false);
    addTearDown(expanded.dispose);
    await t.pumpWidget(
      MaterialApp(
        home: Center(
          child: RepaintBoundary(
            child: ValueListenableBuilder(
              valueListenable: expanded,
              builder: (_, open, _) => WikiSwap(
                showSecond: open,
                first: const SizedBox(
                  width: 340,
                  height: 80,
                  child: Text('考试摘要'),
                ),
                second: const SizedBox(
                  width: 340,
                  height: 300,
                  child: Text('考试详情'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    for (final next in [true, false]) {
      expanded.value = next;
      await t.pump();
      await t.pump(const Duration(milliseconds: 62));
      final masks = t
          .layerListOf(find.byType(WikiSwap))
          .whereType<ClipPathLayer>()
          .map((layer) => layer.clipPath!)
          .toList();
      expect(masks, hasLength(2));
      for (final y in [1.0, 30.0, 75.0]) {
        for (var x = 5.0; x < 340; x += 10) {
          final point = Offset(x, y);
          expect(masks[0].contains(point), isNot(masks[1].contains(point)));
        }
      }
      await t.pumpAndSettle();
      expect(
        t.layerListOf(find.byType(WikiSwap)).whereType<ClipPathLayer>(),
        isEmpty,
      );
    }
  });

  for (final look in WikiLook.values) {
    testWidgets('$look 从首页按住校园不动就切换，松手不重复，仍能继续拖动', (t) async {
      await show(t, const WikiDesign(), look: look);
      final host = t.state<_HostState>(find.byType(_Host));
      final campus = t.getCenter(slot(2));
      final home = t.getCenter(slot(0));
      final index = host.widget.design.dock.indexOf(WikiTab.campus);
      final hand = await t.startGesture(campus);
      await t.pump(const Duration(milliseconds: 115));
      expect(host.selected, WikiTab.campus);
      expect(host.choices, [index]);
      await t.pump(const Duration(milliseconds: 65));
      expect(plane(t, WikiTab.campus).effect, PageEffect.turn);
      expect(plane(t, WikiTab.campus).enter, greaterThan(0));
      await t.pump(const Duration(milliseconds: 700));
      await hand.up();
      await t.pumpAndSettle();
      expect(host.choices, [index]);
      expect(page(WikiTab.campus), findsOneWidget);
      await t.tapAt(home);
      await t.pumpAndSettle();
      expect(host.choices, [index, 0]);
      final drag = await t.startGesture(campus);
      await t.pump(const Duration(milliseconds: 140));
      await drag.moveTo(Offset.lerp(campus, home, .4)!);
      await t.pump();
      await drag.moveTo(home);
      await drag.up();
      await t.pumpAndSettle();
      expect(host.choices, [index, 0, index, 0]);
      expect(host.selected, WikiTab.home);
      await t.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('$look 只提前选中页面，快捷入口与切换菜单仍等松手，取消不误开', (t) async {
      final order = DockOrder.restore([
        'home',
        '/tools/times',
        'campus',
        'schedule',
      ]);
      await show(t, WikiDesign(dock: order), look: look);
      final host = t.state<_HostState>(find.byType(_Host));
      final shortcut = find.bySemanticsIdentifier('wiki-entry-/tools/times');
      final switcher = find.bySemanticsIdentifier('wiki-entry-pages');
      for (final item in [shortcut, switcher]) {
        final hold = await t.startGesture(t.getCenter(item));
        await t.pump(const Duration(milliseconds: 600));
        expect(host.choices, isEmpty);
        await hold.cancel();
        await t.pumpAndSettle();
        expect(host.choices, isEmpty);
      }
      final activate = await t.startGesture(t.getCenter(shortcut));
      await t.pump(const Duration(milliseconds: 500));
      expect(host.choices, isEmpty);
      await activate.up();
      await t.pumpAndSettle();
      expect(host.choices, [1]);
      final toCampus = await t.startGesture(t.getCenter(shortcut));
      await t.pump(const Duration(milliseconds: 500));
      await toCampus.moveBy(const Offset(24, 0));
      await toCampus.moveTo(t.getCenter(slot(2)));
      await toCampus.up();
      await t.pumpAndSettle();
      expect(host.choices, [1, 2]);
      expect(host.selected, WikiTab.campus);
      await t.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('真实底栏 $look 拖动翻页、松开、取消和保留滚动位置', (t) async {
      await show(
        t,
        const WikiDesign(
          transitions: MotionPreferences(effect: PageEffect.turn),
        ),
        look: look,
      );
      final host = t.state<_HostState>(find.byType(_Host));
      final scroll = t.state<ScrollableState>(
        find.descendant(
          of: page(WikiTab.home),
          matching: find.byType(Scrollable),
        ),
      );
      await t.drag(page(WikiTab.home), const Offset(0, -310));
      await t.pumpAndSettle();
      final offset = scroll.position.pixels;
      final home = t.getCenter(slot(0)), wallet = t.getCenter(slot(4));
      final g = await t.startGesture(home);
      await g.moveTo(Offset.lerp(home, wallet, .33)!);
      await t.pump();
      await g.moveTo(Offset.lerp(home, wallet, .58)!);
      await t.pump();
      expect(host.choices, isEmpty);
      expect(host.selected, WikiTab.home);
      expect(plane(t, WikiTab.wallet).enter, closeTo(.58, .02));
      final render = t.renderObject<ArchivePlaneRender>(
        find
            .ancestor(
              of: page(WikiTab.wallet),
              matching: find.byType(ArchivePlaneTransition),
            )
            .first,
      );
      expect(render.progress, closeTo(.58, .02));
      await g.moveTo(Offset.lerp(home, wallet, .24)!);
      await t.pump(const Duration(milliseconds: 20));
      expect(render.progress, closeTo(.24, .02));
      await g.cancel();
      await t.pumpAndSettle();
      expect(host.choices, isEmpty);
      expect(page(WikiTab.wallet), findsNothing);
      expect(scroll.position.pixels, offset);

      final forward = await t.startGesture(home);
      await forward.moveTo(Offset.lerp(home, wallet, .45)!);
      await t.pump(const Duration(milliseconds: 35));
      await forward.moveTo(Offset.lerp(home, wallet, .77)!);
      await t.pump(const Duration(milliseconds: 35));
      final before = plane(t, WikiTab.wallet).enter;
      await forward.up();
      await t.pump();
      expect(plane(t, WikiTab.wallet).enter, closeTo(before, .02));
      await t.pumpAndSettle();
      expect(host.choices, [1]);
      expect(host.selected, WikiTab.wallet);
      await t.tapAt(home);
      await t.pumpAndSettle();
      expect(scroll.mounted, isTrue);
      expect(scroll.position.pixels, offset);
      expect(host.choices, [1, 0]);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  for (final effect in PageEffect.values.skip(1)) {
    testWidgets('转场 $effect 中途反向保持合成顺序，快速切三页最终只显示选中页', (t) async {
      await show(t, WikiDesign(transitions: MotionPreferences(effect: effect)));
      final home = t.getCenter(slot(0)), week = t.getCenter(slot(1));
      await t.tapAt(week);
      await t.pump();
      await t.pump(const Duration(milliseconds: 65));
      expect(plane(t, WikiTab.schedule).effect, effect);
      if (effect == PageEffect.none) {
        expect(page(WikiTab.home), findsNothing);
      } else {
        final before = plane(t, WikiTab.schedule).enter;
        expect(before, inExclusiveRange(0.0, 1.0));
        expect(plane(t, WikiTab.home).cover, closeTo(before, .001));
        if (effect == PageEffect.slide) {
          expect(
            t.getTopRight(page(WikiTab.home)).dx,
            closeTo(t.getTopLeft(page(WikiTab.schedule)).dx, .1),
          );
        }
        await t.tapAt(home);
        await t.pump();
        expect(plane(t, WikiTab.schedule).enter, closeTo(before, .001));
      }
      await t.tapAt(t.getCenter(slot(2)));
      await t.pump(const Duration(milliseconds: 44));
      await t.tapAt(t.getCenter(slot(3)));
      await t.pumpAndSettle();
      expect(find.byType(ListView), findsOneWidget);
      expect(page(WikiTab.profile), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('自排顺序与快捷入口不误开，关掉跟手仍可拖动选页', (t) async {
    final order = DockOrder.restore([
      'campus',
      '/tools/times',
      'home',
      'schedule',
    ]);
    final design = WikiDesign(
      dock: order,
      transitions: const MotionPreferences(effect: PageEffect.slide),
    );
    await show(t, design);
    final host = t.state<_HostState>(find.byType(_Host));
    final home = t.getCenter(slot(0)), campus = t.getCenter(slot(2));
    final g = await t.startGesture(home);
    await g.moveTo(Offset.lerp(home, campus, .35)!);
    await t.pump();
    await g.moveTo(Offset.lerp(home, campus, .5)!);
    await t.pump();
    expect(host.choices, isEmpty);
    expect(plane(t, WikiTab.campus).enter, closeTo(.5, .01));
    expect(plane(t, WikiTab.campus).direction, -1);
    await g.moveTo(campus);
    await g.up();
    await t.pumpAndSettle();
    expect(host.choices, [0]);
    await t.pumpWidget(
      _Host(
        design: design.copyWith(
          transitions: design.transitions.copyWith(followDrag: false),
        ),
      ),
    );
    await t.pumpAndSettle();
    final back = await t.startGesture(campus);
    await back.moveTo(Offset.lerp(campus, home, .25)!);
    await t.pump();
    await back.moveTo(Offset.lerp(campus, home, .84)!);
    await t.pump();
    expect(page(WikiTab.home), findsNothing);
    await back.up();
    await t.pumpAndSettle();
    expect(host.choices, [0, 2]);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('子页、卡片、弹层和底栏分别遵循自己的选择和速度', (t) async {
    const design = WikiDesign(
      transitions: MotionPreferences(
        effect: PageEffect.fade,
        speed: 2,
        scenes: {
          MotionScene.pages: PageEffect.turn,
          MotionScene.cards: PageEffect.slide,
        },
        menu: MenuEffect.none,
      ),
    );
    await show(t, design);
    final context = t.element(page(WikiTab.home));
    expect(pageEffectOf(context, MotionScene.tabs), PageEffect.fade);
    expect(WikiMotion.menuStyle(context), AnimationStyle.noAnimation);
    final route = WikiRoute(
      const Scaffold(body: Center(child: Text('子页面'))),
      false,
    );
    Navigator.of(context).push(route);
    await t.pump();
    expect(route.transitionDuration, const Duration(milliseconds: 210));
    await t.pump(const Duration(milliseconds: 54));
    final p = t.widget<PagePlane>(
      find
          .ancestor(of: find.text('子页面'), matching: find.byType(PagePlane))
          .first,
    );
    expect(p.effect, PageEffect.turn);
    expect(p.enter, inExclusiveRange(0, 1));
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(page(WikiTab.home), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
    var second = false;
    late StateSetter edit;
    await t.pumpWidget(
      MaterialApp(
        home: WikiStyle(
          look: WikiLook.expressive,
          design: design,
          child: Scaffold(
            body: StatefulBuilder(
              builder: (c, changed) {
                edit = changed;
                return WikiSwap(
                  showSecond: second,
                  first: const SizedBox(height: 60, child: Text('收起')),
                  second: const SizedBox(height: 160, child: Text('展开')),
                );
              },
            ),
          ),
        ),
      ),
    );
    edit(() => second = true);
    await t.pump();
    await t.pump(const Duration(milliseconds: 32));
    final card = t.widget<PagePlane>(
      find
          .ancestor(of: find.text('展开'), matching: find.byType(PagePlane))
          .first,
    );
    expect(card.effect, PageEffect.slide);
    expect(card.enter, inExclusiveRange(0, 1));
    expect(t.getSize(find.byType(WikiSwap)).height, inExclusiveRange(60, 160));
    await t.pumpAndSettle();
    expect(find.text('收起'), findsNothing);
  });
}
