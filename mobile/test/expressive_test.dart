import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/app_update.dart';
import 'package:wust_wiki/expressive.dart';
import 'package:wust_wiki/main.dart';
import 'package:wust_wiki/wiki_settings.dart';

double contrast(Color a, Color b) {
  final first = a.computeLuminance() + .05;
  final second = b.computeLuminance() + .05;
  return first > second ? first / second : second / first;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUpAll(() async {
    await nativeData;
  });
  setUp(() {
    messenger.setMockMethodCallHandler(
      platform,
      (call) async => switch (call.method) {
        'restore' => {'localAvailable': true},
        'loadAppearance' => {'theme': 'dark', 'systemSeed': 0xff236758},
        _ => null,
      },
    );
  });
  tearDown(() => messenger.setMockMethodCallHandler(platform, null));

  for (final brightness in Brightness.values) {
    test(
      '${brightness.name} foregrounds work on tonal surfaces and course fills',
      () {
        for (final seed in [
          null,
          const Color(0xff236758),
          const Color(0xffdaba52),
        ]) {
          final theme = expressiveTheme(brightness, systemSeed: seed);
          final c = theme.colorScheme;
          for (final pair in [
            (c.onSurface, c.surface),
            (c.onSurfaceVariant, c.panel),
            (c.onPrimary, c.primary),
            (c.onPrimaryContainer, c.primaryContainer),
            (c.onSecondaryContainer, c.secondaryContainer),
            (c.onTertiaryContainer, c.tertiaryContainer),
            (c.primary, c.surface),
            (c.onSurfaceVariant, c.surfaceContainerHigh),
          ]) {
            expect(
              contrast(pair.$1, pair.$2),
              greaterThanOrEqualTo(4.5),
              reason: '$pair, seed $seed',
            );
          }
          for (var i = 0; i < 24; i++) {
            final tone = courseTone(c, i);
            expect(
              contrast(tone.text, tone.fill),
              greaterThanOrEqualTo(4.5),
              reason: '$i, $seed',
            );
          }
          final shape = theme.filledButtonTheme.style!.shape!;
          expect(
            shape.resolve({WidgetState.pressed}),
            isNot(shape.resolve({})),
          );
        }
      },
    );
  }

  testWidgets(
    'system accent is optional, persists and refreshes without changing saved preferences',
    (t) async {
      var prefs = <String, dynamic>{
        'theme': 'light',
        'openScheduleOnLaunch': true,
      };
      int seed = 0xff236758;
      messenger.setMockMethodCallHandler(platform, (call) async {
        if (call.method == 'saveAppearance')
          prefs = Map<String, dynamic>.from(call.arguments as Map);
        if (call.method == 'loadAppearance')
          return {...prefs, 'systemSeed': seed};
        return null;
      });
      final first = WikiAppearance();
      await first.restore();
      expect(first.hasSystemColor, isTrue);
      expect(first.seed, isNull);
      await first.change(systemColor: true);
      expect(first.seed, Color(seed));
      first.dispose();
      final restored = WikiAppearance();
      await restored.restore();
      expect(restored.seed, Color(seed));
      seed = 0xff6d3180;
      await restored.refreshSystemColor();
      expect(restored.seed, Color(seed));
      expect(restored.theme, ThemeMode.light);
      expect(restored.openScheduleOnLaunch, isTrue);
      await restored.change(systemColor: false);
      expect(restored.seed, isNull);
      restored.dispose();
    },
  );

  test(
    'preview package never fetches or records a production update',
    () async {
      final calls = <String>[];
      messenger.setMockMethodCallHandler(platform, (call) async {
        calls.add(call.method);
        return {
          'packageName': 'com.wustacm.wiki.preview',
          'versionName': '0.6.23-m3e',
          'autoCheckDue': true,
        };
      });
      var connections = 0;
      final updater = WikiUpdater(
        client: () {
          connections++;
          throw StateError('Preview must stay out of the update channel');
        },
      );
      addTearDown(updater.dispose);
      expect(await updater.checkAutomatically(), isFalse);
      expect(updater.installedName, '0.6.23-m3e');
      expect(await updater.check(), isFalse);
      expect(calls, ['wikiUpdateInfo']);
      expect(connections, 0);
    },
  );

  testWidgets('old Android uses Wiki colors and keeps its previous theme', (
    t,
  ) async {
    messenger.setMockMethodCallHandler(
      platform,
      (call) async => switch (call.method) {
        'loadAppearance' => {'theme': 'light'},
        'restore' => {'localAvailable': true},
        _ => null,
      },
    );
    await t.pumpWidget(const WikiApp());
    await t.pumpAndSettle();
    final context = t.element(find.byType(Dashboard));
    expect(Theme.of(context).brightness, Brightness.light);
    expect(Theme.of(context).colorScheme.primary, const Color(0xff2455ce));
    await t.tap(find.text('个人').last);
    await t.pumpAndSettle();
    await t.tap(find.text('设置'));
    await t.pumpAndSettle();
    expect(find.text('使用系统配色'), findsNothing);
    expect(find.text('低性能模式'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('loading reduces to a static accessible indicator', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(body: ExpressiveLoader()),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.hourglass_top_rounded), findsOneWidget);
    expect(find.bySemanticsLabel('正在加载'), findsOneWidget);
    expect(t.binding.hasScheduledFrame, isFalse);
  });

  for (final (size, scale) in [
    (const Size(320, 640), 1.6),
    (const Size(360, 780), 2.0),
    (const Size(390, 844), 1.0),
    (const Size(740, 350), 1.0),
    (const Size(1024, 760), 1.2),
  ]) {
    testWidgets('tabs and settings at $size with text scale $scale', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      Future<void> tap(Finder target) async {
        await t.ensureVisible(target);
        await t.pumpAndSettle();
        await t.tap(target);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }

      await t.pumpWidget(const WikiApp());
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.text('今日课表'), findsOneWidget);
      await tap(find.byKey(const ValueKey('schedule-link')));
      await tap(find.byTooltip('选择教学周'));
      await tap(find.byTooltip('选择教学周'));
      await tap(find.text('校园').last);
      await tap(find.widgetWithText(ChoiceChip, '关于'));
      expect(find.text('站点资料'), findsOneWidget);
      await tap(find.text('个人').last);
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
          maxScrolls: 6,
        );
      }
      await tap(find.text('设置'));
      await tap(find.text('使用系统配色'));
      await tap(find.text('浅色'));
      final context = t.element(find.text('主题'));
      expect(Theme.of(context).brightness, Brightness.light);
      expect(
        Theme.of(context).colorScheme.primary,
        isNot(expressiveTheme(Brightness.light).colorScheme.primary),
      );
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
}
