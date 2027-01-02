import 'dart:ui' show ImageByteFormat, SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/bar_item_presence.dart' as prism;
import 'package:prism_ui/liquid_glass.dart' as prism;
import 'package:wust_wiki/main.dart' show WikiApp;
import 'package:wust_wiki/third_party/prism_popup.dart' as popup;
import 'package:wust_wiki/week_menu.dart';
import 'package:wust_wiki/wiki_popup_menu.dart';
import 'package:wust_wiki/wiki_style.dart';

final button = find.byTooltip('课表设置');
final dots = find.byType(prism.BarItemGlyph);
final pull = find.byType(popup.PopupAnchor);
final panel = find.text('导出原始课表');
final menu = find.byType(popup.PopupMenu);

popup.PopupMenuCard card(WidgetTester t) =>
    t.widget<popup.PopupMenuCard>(find.byType(popup.PopupMenuCard));
bool hostEnabled(WidgetTester t) =>
    t.widget<prism.LiquidGlassHost>(find.byType(prism.LiquidGlassHost)).enabled;
void expectFlat(WidgetTester t) {
  expect(prism.LiquidGlassDebug.lastCapture?.panes ?? [], isEmpty);
  expect(prism.LiquidGlassDebug.lastCapture?.snapshots ?? 0, 0);
  expect(prism.LiquidGlassDebug.heldCaptures, 0);
  expect(card(t).rim, isNull);
  expect(card(t).bare, isFalse);
  expect(card(t).fill.a, 1);
}

Future<void> openWeek(
  WidgetTester t,
  List<String> actions, {
  bool reduceMotion = false,
  bool highContrast = false,
  List<WikiMenuAction<String>> terms = const [],
  bool canClear = true,
  bool canExport = true,
  Brightness brightness = Brightness.light,
  GlobalKey? captureKey,
  Color? background,
  Size size = const Size(360, 792),
  double fontScale = 1,
}) async {
  await t.binding.setSurfaceSize(size);
  addTearDown(() => t.binding.setSurfaceSize(null));
  await t.pumpWidget(
    MaterialApp(
      theme: const WikiApp().theme(brightness),
      builder: (_, child) => MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: TextScaler.linear(fontScale),
          disableAnimations: reduceMotion,
          highContrast: highContrast,
        ),
        child: WikiStyle(
          look: WikiLook.liquid,
          child: RepaintBoundary(
            key: captureKey,
            child: WikiPopupHost(child: child!),
          ),
        ),
      ),
      home: Scaffold(
        backgroundColor: background,
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 28),
          child: Align(
            alignment: Alignment.topRight,
            child: WeekMenu(
              terms: terms,
              campus: 'qingshan',
              canClear: canClear,
              canExport: canExport,
              onSelected: actions.add,
            ),
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  for (final (scenario, brightness, background) in const [
    ('reference', Brightness.light, Color(0xffb1c8ee)),
    ('light', Brightness.light, null),
    ('dark', Brightness.dark, null),
  ]) {
    testWidgets('dots hand off to a visible drop on $scenario', (t) async {
      final key = GlobalKey();
      await openWeek(
        t,
        [],
        captureKey: key,
        size: const Size(360, 340),
        brightness: brightness,
        background: background,
      );
      final layer =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      // Count foreground in the actual composited pixels. A mounted (but hidden)
      // button or a mounted (but unpainted) overlay cannot satisfy this check.
      Future<({int ink, int contrast})> sample() async {
        final count = await t.runAsync(() async {
          final image = await layer.toImage();
          try {
            final bytes = (await image.toByteData(
              format: ImageByteFormat.rawRgba,
            ))!;
            final data = bytes.buffer.asUint8List(
              bytes.offsetInBytes,
              bytes.lengthInBytes,
            );
            // The top left pixel is the undisturbed page. Require visible
            // contrast, including the two ticks when the three dots fade out.
            var ink = 0;
            var contrast = 0;
            for (var i = 0; i < data.length; i += 4) {
              final r = (data[i] - data[0]).abs();
              final g = (data[i + 1] - data[1]).abs();
              final b = (data[i + 2] - data[2]).abs();
              if (r > 20 || g > 20 || b > 20) ink++;
              contrast += r + g + b;
            }
            return (ink: ink, contrast: contrast);
          } finally {
            image.dispose();
          }
        });
        return count!;
      }

      final frames = [await sample()];
      final hand = await t.startGesture(t.getCenter(button));
      await t.pump();
      for (var i = 0; i < 70; i++) {
        if (i == 4) await hand.up();
        if (i == 35) await t.tapAt(const Offset(18, 290));
        frames.add(await sample());
        await t.pump(const Duration(microseconds: 16667));
      }
      await t.pumpAndSettle();
      expect(frames.first.ink, inInclusiveRange(8, 450));
      expect(frames[34].ink, greaterThan(1000));
      if (background != null) {
        expect(
          frames[3].ink,
          greaterThan(500),
          reason: 'Lens missing as dots recede',
        );
      }
      expect(await sample(), frames.first);
      for (var i = 1; i < frames.length; i++) {
        expect(frames[i].ink, greaterThan(4), reason: 'Empty frame $i');
        // Use continuous contrast for jumps. A pale surface crossing a fixed
        // threshold otherwise changes its entire measured area in one tick.
        expect(
          (frames[i].contrast - frames[i - 1].contrast).abs(),
          lessThan(frames[34].contrast * .4),
          reason: 'Sudden change in panel contrast at frame $i',
        );
      }
    });
  }

  testWidgets('TalkBack activation follows the same menu lifecycle', (t) async {
    final actions = <String>[];
    await openWeek(t, actions);
    final node = t.getSemantics(
      find.bySemanticsIdentifier('week-menu-trigger'),
    );
    node.owner!.performAction(node.id, SemanticsAction.tap);
    await t.pumpAndSettle();
    expect(panel, findsOneWidget);
    expectFlat(t);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(menu, findsNothing);
    expect(hostEnabled(t), isFalse);
    expect(find.bySemanticsIdentifier('week-menu-trigger'), findsOneWidget);
    expect(actions, isEmpty);
  });
  testWidgets('Enter opens and Escape dismisses with a hardware keyboard', (
    t,
  ) async {
    final actions = <String>[];
    await openWeek(t, actions);
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(panel, findsOneWidget);
    expectFlat(t);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(menu, findsNothing);
    expect(actions, isEmpty);
  });
  testWidgets(
    'quick tap on button during the first frames does not strand a menu',
    (t) async {
      final actions = <String>[];
      await openWeek(t, actions);
      final anchor = t.getCenter(button);
      await t.tapAt(anchor);
      await t.pump();
      await t.pump(const Duration(milliseconds: 28));
      await t.tapAt(anchor);
      await t.pumpAndSettle();
      if (menu.evaluate().isNotEmpty) {
        expectFlat(t);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
      }
      expect(menu, findsNothing);
      expect(actions, isEmpty);
      expect(dots, findsOneWidget);
      expect(hostEnabled(t), isFalse);
      await t.tap(button);
      await t.pumpAndSettle();
      expectFlat(t);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(button, findsOneWidget);
      expect(menu, findsNothing);
    },
  );
  testWidgets('Prism morph retains solid menus without backdrop capture', (
    t,
  ) async {
    final actions = <String>[];
    await openWeek(t, actions);
    expect(pull, findsOneWidget);
    expect(dots, findsOneWidget);
    final center = t.getCenter(button);
    expect(hostEnabled(t), isFalse);
    final before = prism.LiquidGlassDebug.captures;
    final gesture = await t.startGesture(center);
    await t.pump();
    expect(menu, findsOneWidget);
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 16));
      expect(hostEnabled(t), isFalse);
      expect(card(t).glass, isNull);
    }
    expect(prism.LiquidGlassDebug.captures, before);
    await gesture.up();
    await t.pumpAndSettle();
    expect(panel, findsOneWidget);
    expect(actions, isEmpty);
    expectFlat(t);
    await t.binding.handlePopRoute();
    await t.pump();
    await t.pump(const Duration(milliseconds: 75));
    expect(hostEnabled(t), isFalse);
    expect(card(t).bare, isTrue);
    await t.pumpAndSettle();
    expect(panel, findsNothing);
    expect(menu, findsNothing);
    expect(hostEnabled(t), isFalse);
    expect(t.getCenter(button), center);
    expect(actions, isEmpty);
  });

  testWidgets('slide from the toolbar button to select exactly one menu item', (
    t,
  ) async {
    final actions = <String>[];
    await openWeek(t, actions);
    final finger = await t.startGesture(t.getCenter(button));
    await t.pumpAndSettle();
    await finger.moveTo(t.getCenter(panel));
    await t.pump(const Duration(milliseconds: 60));
    expect(actions, isEmpty);
    await finger.up();
    await t.pumpAndSettle();
    expect(actions, ['export']);
    expect(panel, findsNothing);
    expect(menu, findsNothing);
  });

  testWidgets('cancel an active drag, then press the button again', (t) async {
    final actions = <String>[];
    await openWeek(t, actions);
    final finger = await t.startGesture(t.getCenter(button));
    await t.pumpAndSettle();
    await finger.moveTo(t.getCenter(panel));
    await t.pump();
    await finger.cancel();
    await t.pumpAndSettle();
    expect(actions, isEmpty);
    expect(menu, findsNothing);
    await t.tap(button);
    await t.pumpAndSettle();
    await t.tap(find.text('作息表'));
    await t.pumpAndSettle();
    await t.tap(find.text('黄家湖校区作息'));
    await t.pumpAndSettle();
    expect(actions, ['huangjiahu']);
  });

  testWidgets('a rapid reopen during dismissal retains the back handler', (
    t,
  ) async {
    final actions = <String>[];
    await openWeek(t, actions);
    final anchor = t.getCenter(button);
    await t.tap(button);
    await t.pumpAndSettle();
    await t.tapAt(const Offset(15, 515));
    await t.pump();
    await t.pump(const Duration(milliseconds: 110));
    await t.tapAt(anchor);
    await t.pumpAndSettle();
    expect(panel, findsOneWidget);
    expectFlat(t);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(actions, isEmpty);
    expect(menu, findsNothing);
    expect(button, findsOneWidget);
  });
  testWidgets(
    'pressing an open row reuses Prism lift and releases the capture',
    (t) async {
      final actions = <String>[];
      await openWeek(t, actions);
      await t.tap(button);
      await t.pumpAndSettle();
      expectFlat(t);
      final finger = await t.startGesture(t.getCenter(panel));
      await t.pump();
      await t.pump(const Duration(milliseconds: 96));
      expect(card(t).glass, isNull);
      expect(card(t).bare, isFalse);
      expect(actions, isEmpty);
      await finger.cancel();
      await t.pumpAndSettle();
      expectFlat(t);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(hostEnabled(t), isFalse);
      expect(actions, isEmpty);
    },
  );

  testWidgets('sliding outside does not commit the last hovered action', (
    t,
  ) async {
    final actions = <String>[];
    await openWeek(t, actions);
    final finger = await t.startGesture(t.getCenter(button));
    await t.pumpAndSettle();
    await finger.moveTo(t.getCenter(panel));
    await t.pump(const Duration(milliseconds: 80));
    await finger.moveTo(const Offset(28, 530));
    await finger.up();
    await t.pumpAndSettle();
    expect(menu, findsNothing);
    expect(hostEnabled(t), isFalse);
    expect(actions, isEmpty);
  });

  testWidgets('back while opening and outside tap both consume only the menu', (
    t,
  ) async {
    final actions = <String>[];
    await openWeek(t, actions);
    await t.tap(button);
    await t.pump();
    await t.pump(const Duration(milliseconds: 24));
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(panel, findsNothing);
    await t.tap(button);
    await t.pumpAndSettle();
    await t.tapAt(const Offset(15, 95));
    await t.pumpAndSettle();
    expect(button, findsOneWidget);
    expect(panel, findsNothing);
    expect(actions, isEmpty);
  });

  testWidgets(
    'short screen with large text scrolls the actual four menu rows',
    (t) async {
      final actions = <String>[];
      await openWeek(t, actions, size: const Size(320, 320), fontScale: 2);
      await t.tap(button);
      await t.pumpAndSettle();
      expect(find.byType(SingleChildScrollView), findsWidgets);
      expect(t.getTopLeft(panel).dx, greaterThanOrEqualTo(8));
      await t.drag(
        find.byType(SingleChildScrollView).last,
        const Offset(0, -220),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('清除教务缓存'));
      await t.pumpAndSettle();
      expect(actions, ['clear']);
    },
  );

  testWidgets(
    'back consumes the drop even if a held finger subsequently lifts',
    (t) async {
      final actions = <String>[];
      await openWeek(t, actions);
      final finger = await t.startGesture(t.getCenter(button));
      await t.pumpAndSettle();
      await finger.moveTo(t.getCenter(panel));
      await t.pump(const Duration(milliseconds: 120));
      await t.binding.handlePopRoute();
      await t.pump();
      await t.pump(const Duration(milliseconds: 65));
      await finger.up();
      await t.pumpAndSettle();
      expect(button, findsOneWidget);
      expect(menu, findsNothing);
      expect(hostEnabled(t), isFalse);
      expect(actions, isEmpty);
    },
  );

  testWidgets('a choice runs once after the drop lands even if tapped again', (
    t,
  ) async {
    final actions = <String>[];
    await openWeek(t, actions);
    final p = t.getCenter(button);
    await t.tap(button);
    await t.pumpAndSettle();
    final entries = t.widget<popup.PopupMenu>(menu).items;
    expect(entries.first.label, '切换学期');
    expect(
      entries.map((e) => e.icon).whereType<IconData>().toSet(),
      hasLength(entries.length),
    );
    expect(entries[1].subItems.map((e) => e.checked), [false, true]);
    expect(entries.last.danger, isTrue);
    await t.tap(panel);
    await t.pump();
    await t.pump(const Duration(milliseconds: 98));
    await t.tapAt(p);
    expect(actions, isEmpty);
    await t.pumpAndSettle();
    expect(menu, findsNothing);
    expect(actions, ['export']);
    expect(hostEnabled(t), isFalse);
  });

  testWidgets(
    'dark resting surface matches the app and hides unavailable actions',
    (t) async {
      final actions = <String>[];
      await openWeek(
        t,
        actions,
        canClear: false,
        canExport: false,
        brightness: Brightness.dark,
      );
      final colors = Theme.of(t.element(button)).colorScheme;
      await t.tap(button);
      await t.pumpAndSettle();
      expectFlat(t);
      expect(card(t).fill, colors.surfaceContainerHigh);
      expect(panel, findsNothing);
      expect(find.text('清除教务缓存'), findsNothing);
      expect(t.widget<popup.PopupMenu>(menu).items, hasLength(3));
      expect(find.text('课表样式'), findsOneWidget);
      await t.tap(find.text('作息表'));
      await t.pumpAndSettle();
      await t.tap(find.text('黄家湖校区作息'));
      await t.pumpAndSettle();
      expect(actions, ['huangjiahu']);
    },
  );

  testWidgets('high contrast uses a flat menu with the same permissions', (
    t,
  ) async {
    final actions = <String>[];
    await openWeek(t, actions, highContrast: true, canExport: false);
    await t.tap(button);
    await t.pumpAndSettle();
    expect(pull, findsNothing);
    expect(hostEnabled(t), isFalse);
    expect(panel, findsNothing);
    expect(find.text('清除教务缓存'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(actions, isEmpty);
  });

  testWidgets('reduced motion uses the original flat system popup', (t) async {
    final actions = <String>[];
    await openWeek(t, actions, reduceMotion: true);
    await t.tap(button);
    await t.pumpAndSettle();
    expect(pull, findsNothing);
    expect(menu, findsNothing);
    expect(panel, findsOneWidget);
    await t.tap(find.text('作息表'));
    await t.pumpAndSettle();
    await t.tap(find.text('黄家湖校区作息'));
    await t.pumpAndSettle();
    expect(actions, ['huangjiahu']);
  });
  testWidgets('短屏在融合菜单中滚动选择往期课表', (t) async {
    final actions = <String>[];
    await openWeek(
      t,
      actions,
      size: const Size(320, 370),
      terms: [
        for (int n = 0; n < 12; n++)
          WikiMenuAction('第$n学期', 'term:$n', checked: n == 0),
      ],
    );
    await t.tap(button);
    await t.pumpAndSettle();
    await t.tap(find.text('切换学期'));
    await t.pumpAndSettle();
    expect(menu, findsOneWidget);
    await t.ensureVisible(find.text('第11学期').last);
    await t.pumpAndSettle();
    await t.tap(find.text('第11学期').last);
    await t.pumpAndSettle();
    expect(actions, ['term:11']);
    expect(menu, findsNothing);
  });
}
