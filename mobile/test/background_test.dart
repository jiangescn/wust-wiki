import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart' show nativeData, platform;
import 'package:wust_wiki/main.dart';
import 'package:wust_wiki/navigation_catalog.dart';
import 'package:wust_wiki/wiki_background.dart';
import 'package:wust_wiki/wiki_settings.dart';
import 'package:wust_wiki/wiki_style.dart';

// Two generated 2 x 2 images. No device files or school account required.
final first = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAFklEQVR4nGNgqP5fcec/Q/l/hjuuSgAwMAaHMsHyzQAAAABJRU5ErkJggg==',
);
final second = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAF0lEQVR4nGP4X/2/4s5/hvL//++4KgEAQR8IhXm1POYAAAAASUVORK5CYII=',
);

Finder key(String value) => find.byKey(ValueKey(value));

Iterable<DecorationImage> photos(WidgetTester t) => t
    .widgetList<DecoratedBox>(
      find.descendant(
        of: find.byType(WikiBackgroundSurface),
        matching: find.byType(DecoratedBox),
      ),
    )
    .map((box) => box.decoration)
    .whereType<BoxDecoration>()
    .map((d) => d.image)
    .whereType<DecorationImage>()
    .where((image) => image.image is MemoryImage);

Future<void> tap(WidgetTester t, String name) async {
  final target = key(name);
  if (target.hitTestable().evaluate().isEmpty) {
    await t.ensureVisible(target);
    await t.pumpAndSettle();
  }
  await t.tap(target);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

Future<void> select(WidgetTester t, WikiTab tab) async {
  final button = find.bySemanticsIdentifier('wiki-tab-${tab.index}');
  await t.tapAt(t.getCenter(button));
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

Future<void> start(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pumpWidget(const WikiApp());
  await t.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Map<String, dynamic> prefs;
  late List<Map<String, dynamic>> writes;
  Uint8List? selection;
  bool rejectSave = false;
  bool rejectPick = false;

  setUpAll(() async {
    await nativeData;
  });
  setUp(() {
    prefs = {'theme': 'light', 'systemSeed': 0xff2455ce, 'systemColor': true};
    selection = first;
    rejectSave = rejectPick = false;
    writes = [];
    messenger.setMockMethodCallHandler(platform, (call) async {
      switch (call.method) {
        case 'loadAppearance':
          return prefs;
        case 'pickBackground':
          if (rejectPick) throw PlatformException(code: 'invalid_image');
          return selection;
        case 'saveAppearance':
          if (rejectSave) throw PlatformException(code: 'save_failed');
          final args = Map<String, dynamic>.from(call.arguments as Map);
          writes.add(args);
          prefs.addAll(args);
          return null;
      }
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(platform, null));

  test(
    'old settings, missing photos and invalid opacity preserve other styles',
    () {
      const old = WikiDesign(seed: 0x18714b, showDate: false);
      expect(
        WikiDesign.restore(old.encode(), backgroundBytes: first).background,
        isNull,
      );
      final design = old.copyWith(background: WikiBackground(first));
      final data = jsonDecode(design.encode()) as Map<String, dynamic>;
      expect(data..remove('backgroundOpacity'), jsonDecode(old.encode()));
      expect(WikiDesign.restore(design.encode()).background, isNull);
      expect(design.copyWith(clearBackground: true).encode(), old.encode());
      for (final (value, expected) in [(-100, 5), (200, 40), ('bad', null)]) {
        final restored = WikiDesign.restore(
          jsonEncode({...data, 'backgroundOpacity': value}),
          backgroundBytes: first,
        );
        expect(restored.seed, old.seed);
        expect(restored.showDate, isFalse);
        expect(restored.background?.opacity, expected);
      }
    },
  );

  test(
    'only replacement and removal send image data to the native store',
    () async {
      final appearance = WikiAppearance();
      addTearDown(appearance.dispose);
      await appearance.restore();
      final background = WikiBackground(first);
      await appearance.saveDesign(
        appearance.design.copyWith(background: background),
      );
      expect(writes.single['backgroundBytes'], first);
      expect(appearance.systemColor, isTrue);
      await appearance.change(lowPerformance: true);
      await appearance.saveDesign(
        appearance.design.copyWith(background: background.withOpacity(12)),
      );
      expect(
        writes.skip(1).every((m) => !m.containsKey('backgroundBytes')),
        isTrue,
      );
      await appearance.saveDesign(
        appearance.design.copyWith(background: WikiBackground(second)),
      );
      expect(writes.last['backgroundBytes'], second);
      await appearance.saveDesign(
        appearance.design.copyWith(clearBackground: true),
      );
      expect(writes.last, containsPair('backgroundBytes', null));
    },
  );

  test('system color follows a seed edit only after the photo saves', () async {
    final appearance = WikiAppearance();
    addTearDown(appearance.dispose);
    await appearance.restore();
    final draft = WikiDesign(seed: 0x18714b, background: WikiBackground(first));
    rejectSave = true;
    await expectLater(
      appearance.saveDesign(draft),
      throwsA(isA<PlatformException>()),
    );
    expect(appearance.systemColor, isTrue);
    expect(appearance.design.background, isNull);
    rejectSave = false;
    await appearance.saveDesign(draft);
    expect(appearance.systemColor, isFalse);
    expect(writes.single['systemColor'], isFalse);
    expect(appearance.design, same(draft));
  });

  testWidgets('preview, cancel, save, restart and reset on all five tabs', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(412, 892);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await start(t);
    expect(photos(t), isEmpty);
    await select(t, WikiTab.profile);
    await tap(t, 'open-design');
    await tap(t, 'pick-background');
    expect(photos(t).single.fit, BoxFit.cover);
    expect(writes, isEmpty);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(writes, isEmpty);
    expect(photos(t), isEmpty);
    await tap(t, 'open-design');
    await tap(t, 'pick-background');
    final slider = t.getRect(key('background-opacity'));
    await t.tapAt(slider.centerRight - Offset(slider.width * .25, 0));
    await t.pumpAndSettle();
    final opacity = photos(t).single.opacity;
    expect(opacity, greaterThan(.25));
    await tap(t, 'sample-brightness');
    expect(photos(t).single.opacity, opacity);
    await tap(t, 'apply-design');
    expect(writes.single['backgroundBytes'], first);
    expect(prefs['theme'], 'light');
    await start(t);
    for (final tab in WikiTab.values) {
      if (tab != WikiTab.home) await select(t, tab);
      expect(photos(t).single.opacity, opacity, reason: tab.title);
    }
    await select(t, WikiTab.profile);
    await tap(t, 'open-design');
    selection = null;
    await tap(t, 'pick-background');
    expect(photos(t).single.opacity, opacity);
    await tap(t, 'clear-background');
    expect(photos(t), isEmpty);
    await tap(t, 'apply-design');
    expect(writes.last, containsPair('backgroundBytes', null));
    await start(t);
    expect(photos(t), isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('tablet keeps the saved photo until a full reset is confirmed', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1280, 800);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    prefs.addAll({
      'wikiDesign': WikiDesign(background: WikiBackground(first)).encode(),
      'backgroundBytes': first,
    });
    await start(t);
    await select(t, WikiTab.profile);
    await tap(t, 'open-design');
    selection = second;
    await tap(t, 'pick-background');
    expect((photos(t).single.image as MemoryImage).bytes, second);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect((photos(t).single.image as MemoryImage).bytes, first);
    expect(writes, isEmpty);
    await tap(t, 'open-design');
    await t.tap(find.byTooltip('恢复默认样式'));
    await t.pumpAndSettle();
    expect(photos(t), isEmpty);
    expect(writes, isEmpty);
    await tap(t, 'apply-design');
    expect(writes.single, containsPair('backgroundBytes', null));
    expect(writes.single['wikiDesign'], const WikiDesign().encode());
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('failed pick or save keeps the existing photo and allows retry', (
    t,
  ) async {
    prefs.addAll({
      'wikiDesign': WikiDesign(background: WikiBackground(first)).encode(),
      'backgroundBytes': first,
    });
    await start(t);
    await select(t, WikiTab.profile);
    await tap(t, 'open-design');
    rejectPick = true;
    await tap(t, 'pick-background');
    expect(find.textContaining('无法读取'), findsOneWidget);
    expect((photos(t).single.image as MemoryImage).bytes, first);
    rejectPick = false;
    selection = second;
    await tap(t, 'pick-background');
    rejectSave = true;
    await tap(t, 'apply-design');
    expect(prefs['backgroundBytes'], first);
    expect((photos(t).single.image as MemoryImage).bytes, second);
    rejectSave = false;
    await tap(t, 'apply-design');
    expect(prefs['backgroundBytes'], second);
    await t.pumpWidget(const SizedBox.shrink());
  });

  for (final look in WikiLook.values) {
    testWidgets(
      '${look.name} keeps the selected background across accessibility changes',
      (t) async {
        addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(320, 700);
        t.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        prefs.addAll({
          'theme': 'dark',
          'classicStyle': look == WikiLook.classic,
          'liquidGlass': look == WikiLook.liquid,
          'wikiDesign': WikiDesign(background: WikiBackground(first)).encode(),
          'backgroundBytes': first,
        });
        await start(t);
        expect(photos(t).single.opacity, .25);
        t.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(highContrast: true);
        await t.pumpAndSettle();
        expect(photos(t), isEmpty);
        t.platformDispatcher.clearAccessibilityFeaturesTestValue();
        await t.pumpAndSettle();
        expect(photos(t).single.opacity, .25);
        await select(t, WikiTab.profile);
        await tap(t, 'open-design');
        await tap(t, 'clear-background');
        await t.pumpWidget(const SizedBox.shrink());
        expect(writes, isEmpty);
      },
    );
  }
}
