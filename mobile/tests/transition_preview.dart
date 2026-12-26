// Render the preview from production widgets with sample data and local fonts.
// Run explicitly via flutter test tests/transition_preview.dart.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/main.dart';
import 'package:wust_wiki/wiki_style.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get disableShadows => false;
}

Future<void> font(String family, String variable) async {
  final path = Platform.environment[variable];
  if (path == null) return;
  final loader = FontLoader(family)
    ..addFont(File(path).readAsBytes().then(ByteData.sublistView));
  await loader.load();
}

void main() {
  _Binding();
  final output = Directory(
    Platform.environment['WIKI_PREVIEW_OUTPUT'] ?? 'verification/transitions',
  );
  final captureMotion = Platform.environment['WIKI_CAPTURE_MOTION'] == 'true';
  setUpAll(() async {
    await output.create(recursive: true);
    await font('Roboto', 'WIKI_PREVIEW_FONT');
    await font('MaterialIcons', 'WIKI_PREVIEW_ICONS');
    await font('Noto Color Emoji', 'WIKI_PREVIEW_EMOJI');
    await nativeData;
  });
  for (final look in WikiLook.values) {
    for (final mode in ['light', 'dark']) {
      final record =
          captureMotion && mode == 'light' && look == WikiLook.liquid;
      testWidgets('Render motion and campus cards in $mode / ${look.name}', (
        t,
      ) async {
        t.view.physicalSize = const Size(390, 844);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        final prefs = <String, dynamic>{
          'theme': mode,
          'liquidGlass': look == WikiLook.liquid,
          'classicStyle': look == WikiLook.classic,
          'wikiDesign': const WikiDesign(
            transitions: MotionPreferences(effect: PageEffect.turn),
            campusLeading: true,
            campusWatermark: true,
          ).encode(),
        };
        messenger.setMockMethodCallHandler(platform, (call) async {
          if (call.method == 'restore' || call.method == 'loadAppearance')
            return prefs;
          if (call.method == 'save' || call.method == 'saveAppearance') {
            prefs.addAll(Map<String, dynamic>.from(call.arguments as Map));
          }
          return null;
        });
        addTearDown(() => messenger.setMockMethodCallHandler(platform, null));
        final key = GlobalKey();
        Future<void> render(String path, {double ratio = 1}) async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          await t.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: ratio);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            image.dispose();
            final file = File('${output.path}/$path.png');
            await file.parent.create(recursive: true);
            await file.writeAsBytes(bytes!.buffer.asUint8List());
          });
        }

        Future<void> snap(String name) async {
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
          final prefix = look == WikiLook.liquid ? '' : '${look.name}/';
          await render('$prefix$mode-$name', ratio: 2);
        }

        Future<void> tap(Finder target) async {
          await t.ensureVisible(target.last);
          await t.pumpAndSettle();
          await t.tap(target.last);
          await t.pumpAndSettle();
        }

        Finder slot(int index) => find.bySemanticsIdentifier('wiki-tab-$index');
        Future<void> select(int index) async {
          await t.tapAt(t.getCenter(slot(index)));
          await t.pumpAndSettle();
        }

        Finder id(String id) => find.byKey(ValueKey(id));
        var frame = 0;
        Future<void> frames(int count) async {
          for (var i = 0; i < count; i++) {
            await t.pump(const Duration(microseconds: 33333));
            await render(
              'frames/${(frame++).toString().padLeft(4, '0')}',
              ratio: 2,
            );
          }
        }

        await t.pumpWidget(RepaintBoundary(key: key, child: const WikiApp()));
        await t.pumpAndSettle();
        await select(2);
        await snap('campus');
        await select(3);
        await tap(find.text('设置'));
        await tap(id('open-design'));
        await tap(find.text('动效'));
        await snap('motion');
        if (record) {
          await frames(12);
          for (final effect in PageEffect.values.skip(1)) {
            await t.tap(id('effect-${effect.name}'));
            await t.pump();
            await frames(31);
          }
          await tap(id('effect-turn'));
          final home = t.getCenter(
            find.bySemanticsIdentifier('preview-slot-0'),
          );
          final campus = t.getCenter(
            find.bySemanticsIdentifier('preview-slot-2'),
          );
          await t.tapAt(home);
          await frames(18);
          final hand = await t.startGesture(home);
          await frames(4);
          for (var i = 1; i <= 32; i++) {
            await hand.moveTo(Offset.lerp(home, campus, i / 32)!);
            await frames(1);
          }
          await hand.up();
          await frames(22);
        }
        final scroll = find
            .descendant(
              of: find.byKey(const PageStorageKey('design-motion')),
              matching: find.byType(Scrollable),
            )
            .first;
        await t.scrollUntilVisible(id('scene-cards'), 155, scrollable: scroll);
        await tap(id('scene-cards'));
        await tap(id('motion-choice-PageEffect.spring'));
        await Scrollable.ensureVisible(
          t.element(id('scene-tabs')),
          alignment: .16,
        );
        await snap('scenes');
        await tap(find.text('布局'));
        final layout = find
            .descendant(
              of: find.byKey(const PageStorageKey('design-layout')),
              matching: find.byType(Scrollable),
            )
            .first;
        await t.scrollUntilVisible(
          id('campus-icons-reset'),
          160,
          scrollable: layout,
        );
        await snap('layout');
        await tap(find.text('左侧图标'));
        await snap('art');
        await tap(id('apply-design'));
        await t.state<NavigatorState>(find.byType(Navigator).first).maybePop();
        await t.pumpAndSettle();
        await select(2);
        await snap('watermark');
        await select(1);
        final menuStart = frame;
        if (record) await frames(8);
        await t.tap(
          look == WikiLook.liquid
              ? find.bySemanticsIdentifier('week-menu-trigger')
              : find.byTooltip('课表设置'),
        );
        await t.pump();
        if (record) await frames(33);
        await snap('week-menu');
        await t.state<NavigatorState>(find.byType(Navigator).first).maybePop();
        if (record) {
          await frames(28);
          await t.runAsync(() async {
            await File('${output.path}/frame-count.txt')
                .writeAsString('$frame');
            await File('${output.path}/menu-range.json')
                .writeAsString('[$menuStart,$frame]');
          });
        }
        await t.pumpAndSettle();
        await t.pumpWidget(const SizedBox.shrink());
      });
    }
  }
}
