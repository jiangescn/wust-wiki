// Render the real Flutter screens with test-only data and a local CJK font.
// See README for the font inputs. Neither fonts nor samples go into the APK.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/blog_surface.dart';
import 'package:wust_wiki/main.dart';
import 'package:wust_wiki/exam_schedule.dart';
import 'package:wust_wiki/laundry_follow.dart';
import 'package:wust_wiki/native_pages.dart';
import 'package:wust_wiki/wiki_glass.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;

import '../test/plan_fixture.dart';
import 'tablet_routes.dart';

class _SampleStore extends AcademicStore {
  @override
  bool get loggedIn => true;

  @override
  String get courseTerm => '2026-2027-1';

  @override
  Future<void> init() async {}

  @override
  Future<void> ensureExamSchedule({
    bool resume = false,
    bool force = false,
  }) async {}

  @override
  Future<Json> queryService(String resource, {Json options = const {}}) async {
    return switch (resource) {
      'shuttle' => {
        'rows': <Json>[],
        'message': '预览示例 · 班次以学校信息门户为准',
        'schedule': {
          'departures': [
            for (final time in ['07:25', '12:40', '17:30'])
              {
                'origin': '示例甲校区',
                'destination': '示例乙校区',
                'departureTime': time,
                'operatingDays': '工作日',
                'route': '沿途停靠示例站',
              },
            {
              'origin': '示例乙校区',
              'destination': '',
              'departureTime': '18:00',
              'operatingDays': '周末',
              'route': '示例线路',
            },
          ],
        },
      },
      'training-plan' => planFixture(),
      'laundry-orders' => {'rows': <Json>[]},
      'laundry-devices' => {
        'availableDevices': [
          for (final number in [1, 2, 4, 5, 6]) {'name': '南楼4-$number'},
          for (final number in [2, 3]) {'name': '北楼5-$number'},
        ],
      },
      _ => throw StateError('Unexpected demo service $resource'),
    };
  }
}

Future<void> _font(String family, String path) async {
  final loader = FontLoader(family)
    ..addFont(
      File(path).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
    );
  await loader.load();
}

Map<String, Object?> _cache() {
  final now = DateTime.now().millisecondsSinceEpoch;
  final today = chinaDay().weekday;
  final courses = [
    ('高等数学', '教一楼 301'),
    ('大学英语', '教二楼 205'),
    ('数据结构', '教三楼 402'),
    ('工程制图', '教一楼 106'),
    ('线性代数', '教四楼 303'),
    ('形势与政策', '教三楼208(黄家湖)'),
    ('体育', '体育馆'),
    ('程序设计', '实验楼 302'),
  ];
  final slots = <(int, int, int)>[
    for (final (day, periods) in [
      [0, 2, -1, 3],
      [1, -1, 4],
      [5, 6, 0],
      [-1, 2, -1, 7],
      [4, 1, 5],
    ].indexed)
      if (day + 1 != today)
        for (final (period, course) in periods.indexed)
          if (course >= 0) (day + 1, period, course),
    (today, 0, 0),
    (today, 2, 2),
    (today, 4, 1),
  ];
  return {
    'localAvailable': true,
    'snapshot': jsonEncode({
      'fetchedAt': now,
      'expiresAt': now + const Duration(days: 7).inMilliseconds,
      'result': {
        'provider': 'wust',
        'schoolYear': '2026-2027',
        'semester': 1,
        'lessons': [
          for (final (day, slot, course) in slots)
            {
              'name': courses[course].$1,
              'location': courses[course].$2,
              'day': day,
              'sections': '${slot * 2 + 1}-${slot * 2 + 2}',
              'weeks': '1-20',
            },
        ],
      },
    }),
  };
}

// Record the real widget tree at a fixed simulation cadence. There is no
// interpolation between screenshots. Each PNG comes from a Flutter frame.
Future<void> _record(
  WidgetTester tester,
  GlobalKey boundaryKey,
  Directory output,
) async {
  final dir = Directory('${output.path}/frames');
  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() => dir.create(recursive: true));
  var frame = 0;
  final dryRun = Platform.environment['WIKI_MOTION_DRY_RUN'] == 'true';
  // Gesture timings are expressed in 1/30 s units. Sample the real in-between
  // Flutter frame as well, especially the hand-off between the dots and popup.
  const fps = 60;
  Future<void> draw([int count = 1]) async {
    for (var n = 0; n < count * 2; n++) {
      await tester.pump(const Duration(microseconds: 16667));
      expect(tester.takeException(), isNull);
      if (dryRun) {
        frame++;
        continue;
      }
      final file = File('${dir.path}/${frame.toString().padLeft(4, '0')}.png');
      await tester.runAsync(() async {
        final picture = await boundary.toImage(pixelRatio: 1.5);
        final buffer = await picture.toByteData(format: ui.ImageByteFormat.png);
        picture.dispose();
        await file.writeAsBytes(buffer!.buffer.asUint8List());
      });
      frame++;
    }
  }

  Future<void> press(Offset point, {int hold = 4, int rest = 19}) async {
    final hand = await tester.startGesture(point);
    await draw(hold);
    await hand.up();
    await draw(rest);
  }

  Future<void> pull(
    Offset start,
    Offset end, {
    int hold = 5,
    int steps = 15,
    int rest = 20,
  }) async {
    final hand = await tester.startGesture(start);
    await draw(hold);
    for (var i = 1; i <= steps; i++) {
      await hand.moveTo(
        Offset.lerp(start, end, Curves.easeInOut.transform(i / steps))!,
      );
      await draw();
    }
    await hand.up();
    await draw(rest);
  }

  Offset tab(int i) =>
      tester.getCenter(find.bySemanticsIdentifier('wiki-tab-$i'));
  Offset target(String text) =>
      tester.getCenter(find.text(text).hitTestable().first);
  Offset control(String id) =>
      tester.getCenter(find.byKey(ValueKey(id)).hitTestable().last);
  Future<void> reveal(Finder finder) async {
    if (finder.hitTestable().evaluate().isNotEmpty) return;
    final scroll = Scrollable.ensureVisible(
      tester.element(finder.last),
      alignment: .55,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeInOutCubic,
    );
    await draw(12);
    await scroll;
  }

  Future<void> byId(String name, {int rest = 18}) async {
    await reveal(find.byKey(ValueKey(name)));
    await press(control(name), rest: rest);
  }

  Future<void> close() async {
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await draw(20);
  }

  await draw(16);
  await press(tester.getCenter(find.byTooltip('编辑首页')), rest: 22);
  await byId('edit-schedule');
  await press(control('clock-picker'), rest: 24);
  await byId('clock-progress', rest: 12);
  await reveal(find.byKey(const ValueKey('sample-time')));
  final slider = tester.getRect(find.byKey(const ValueKey('sample-time')));
  await pull(
    Offset(slider.left + slider.width * .70, slider.center.dy),
    Offset(slider.left + slider.width * .34, slider.center.dy),
    steps: 18,
    rest: 8,
  );
  await press(control('apply-clock'), rest: 20);
  final clock = control('drag-clock');
  await pull(clock, Offset(78, clock.dy), steps: 18, rest: 14);
  await byId('apply-area');
  await byId('edit-exams');
  await press(target('一周'), rest: 12);
  await press(target('手动选择'), rest: 14);
  await reveal(find.byType(CheckboxListTile).last);
  await press(tester.getCenter(find.byType(CheckboxListTile).last), rest: 14);
  await byId('apply-exams');
  await reveal(find.byKey(const ValueKey('drag-/study/grades')));
  await pull(
    control('drag-/study/grades'),
    control('tool-/tools/gpa'),
    hold: 17,
    steps: 17,
    rest: 14,
  );
  await press(target('完成'), rest: 24);
  expect(find.text('自选考试'), findsOneWidget);
  await pull(tab(0), tab(1));
  final menuStart = frame;
  await draw(6);
  final anchor = tester.getCenter(find.byTooltip('课表设置'));
  await press(anchor, rest: 29);
  expect(find.text('作息表'), findsOneWidget);
  await close();
  await draw(5);
  final finger = await tester.startGesture(anchor);
  await draw(16);
  final choice = tester.getCenter(find.text('作息表'));
  for (var step = 1; step <= 9; step++) {
    await finger.moveTo(Offset.lerp(anchor, choice, step / 9)!);
    await draw();
  }
  await draw(6);
  await finger.up();
  await draw(30);
  await press(tester.getCenter(find.text('青山校区作息')));
  await draw(23);
  expect(find.text('青山校区作息'), findsNothing);
  expect(find.textContaining('青山作息'), findsWidgets);
  final menuEnd = frame;
  await press(tab(2));
  final controls = tester.getRect(find.byType(WikiGlassSegments));
  await pull(
    Offset(controls.left + controls.width / 12, controls.center.dy),
    Offset(controls.left + controls.width * 5 / 12, controls.center.dy),
    rest: 13,
  );
  await press(tab(3), rest: 21);
  await reveal(find.text('设置'));
  await press(target('设置'));
  final toggle = find.descendant(
    of: find.byKey(const ValueKey('wiki-classic-setting')),
    matching: find.byType(glass.GlassSwitch),
  );
  await reveal(toggle);
  final sliderRect = tester.getRect(toggle);
  final knob = Offset(sliderRect.left + 13, sliderRect.center.dy);
  final hand = await tester.startGesture(knob);
  await draw(6);
  for (int i = 0; i < 23; i++) {
    final delta = (i <= 12 ? i : 24 - i) * 2.1;
    await hand.moveTo(knob.translate(delta, 0));
    await draw();
  }
  await hand.cancel();
  await draw(11);
  await close();
  await byId('open-design');
  await byId('swatch-${0x007b7e}', rest: 13);
  await press(target('分区'));
  await byId('color-exams', rest: 21);
  await byId('custom-accent');
  await byId('swatch-${0xb43979}', rest: 13);
  await byId('apply-rgb', rest: 26);
  await byId('apply-area');
  await press(target('底栏'));
  await byId('dock-remove-wallet', rest: 17);
  await byId('dock-add', rest: 21);
  await byId('dock-option-/study/status', rest: 23);
  await byId('dock-remove-campus', rest: 17);
  await reveal(find.byKey(const ValueKey('dock-drag-/study/status')));
  await pull(
    control('dock-drag-/study/status'),
    control('dock-drag-schedule').translate(0, -29),
    steps: 20,
    rest: 22,
  );
  await byId('apply-design', rest: 23);
  await press(tab(0), rest: 24);
  await press(
    tester.getCenter(find.bySemanticsIdentifier('wiki-entry-pages')),
    rest: 21,
  );
  await close();

  final store = _SampleStore()..initialized = true;
  final plan = openNative(
    tester.element(find.byType(Dashboard)),
    store,
    '/study/status',
    '培养方案',
    selectTab: (_) {},
  );
  await draw(30);
  final split = control('plan-resize');
  await pull(split, split.translate(-54, 0), rest: 14);
  Future<void> resetTable() async {
    final handle = control('plan-resize');
    await press(handle, hold: 2, rest: 4);
    await press(handle, hold: 2, rest: 14);
  }

  await resetTable();
  final focus = control('plan-cell-5-2');
  final a = await tester.startGesture(focus.translate(-66, 0));
  final b = await tester.startGesture(focus.translate(66, 0));
  await draw(4);
  for (int n = 1; n <= 22; n++) {
    final dx = 66 - 17 * Curves.easeInOut.transform(n / 22);
    await a.moveTo(focus.translate(-dx, 0));
    await b.moveTo(focus.translate(dx, 0));
    await draw();
  }
  await a.up();
  await b.up();
  await draw(18);
  expect(
    tester
        .widget<Semantics>(find.byKey(const ValueKey('plan-scale')))
        .properties
        .value,
    '74%',
  );
  await resetTable();
  final start = control('plan-cell-2-1');
  await pull(start, start.translate(-220, 0), steps: 18, rest: 15);
  final vertical = control('plan-cell-5-0');
  await pull(vertical, vertical.translate(0, -190), steps: 19, rest: 13);
  await byId('plan-cell-6-0', rest: 28);
  await close();
  await press(target('方案正文'), rest: 24);
  await press(target('课程设置总表'), rest: 19);
  await close();
  await plan;
  store.dispose();
  if (dryRun) return;
  await tester.runAsync(
    () => File('${output.path}/frame-count.txt').writeAsString('$frame\n'),
  );
  await tester.runAsync(
    () =>
        File('${output.path}/menu-range.json')
            .writeAsString(jsonEncode([menuStart, menuEnd])),
  );
  await tester.runAsync(
    () => File('${output.path}/frame-rate.txt').writeAsString('$fps\n'),
  );
  debugPrint('Recorded $frame Flutter frames at $fps fps');
}

// Golden tests normally replace Material elevation with a solid debug
// outline. These screenshots and videos need the same shadows as the app.
class _PreviewBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get disableShadows => false;
}

void main() {
  _PreviewBinding();
  final look = Platform.environment['WIKI_PREVIEW_LOOK'] ?? 'expressive';
  final output = Directory(
    Platform.environment['WIKI_PREVIEW_OUTPUT'] ?? 'verification/expressive',
  );
  setUpAll(() async {
    await output.create(recursive: true);
    await _font('Roboto', Platform.environment['WIKI_PREVIEW_FONT']!);
    await _font('MaterialIcons', Platform.environment['WIKI_PREVIEW_ICONS']!);
    if (Platform.environment['WIKI_PREVIEW_EMOJI'] case final String emoji) {
      await _font('Noto Color Emoji', emoji);
    }
    await nativeData;
  });
  final audit = Platform.environment['WIKI_PREVIEW_AUDIT'] == 'true';
  final responsive = Platform.environment['WIKI_PREVIEW_RESPONSIVE'];
  final cases = responsive != null
      ? [
          for (final mode in [ThemeMode.light, ThemeMode.dark]) ...[
            (mode, const Size(1280, 800), 1.0),
            if (responsive == 'routes-all') ...[
              (mode, const Size(900, 620), 1.0),
              (mode, const Size(1024, 768), 1.0),
              (mode, const Size(1366, 768), 1.3),
              (mode, const Size(1280, 800), 2.0),
              (mode, const Size(600, 960), 1.0),
              (mode, const Size(844, 390), 1.15),
              (mode, const Size(390, 844), 1.0),
            ],
            if (responsive == 'all') ...[
              (mode, const Size(1024, 768), 1.0),
              (mode, const Size(1600, 1000), 1.0),
              (mode, const Size(1280, 720), 1.0),
              (mode, const Size(1100, 720), 1.25),
              (mode, const Size(1366, 768), 1.3),
              (mode, const Size(1138, 640), 1.6),
              (mode, const Size(1280, 800), 2.0),
              (mode, const Size(900, 620), 1.0),
              (mode, const Size(600, 960), 1.0),
              (mode, const Size(844, 390), 1.15),
              (mode, const Size(390, 844), 1.0),
            ],
          ],
        ]
      : audit
      ? [
          for (final (width, scale) in [
            (320, 1.0),
            (360, 1.0),
            (390, 1.0),
            (412, 1.0),
            (360, 1.25),
            (320, 1.6),
            (360, 2.0),
            (320, 2.0),
            (393, 1.15),
            (430, 1.3),
            (480, 1.5),
          ])
            (ThemeMode.light, Size(width.toDouble(), 1450), scale),
        ]
      : [
          for (final mode in [ThemeMode.dark, ThemeMode.light])
            (mode, const Size(412, 892), 1.0),
        ];
  for (final (mode, size, scale) in cases) {
    testWidgets('Render ${mode.name} ${size.width} at $scale', (tester) async {
      final failures = <String>{};
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var cache = _cache();
      final today = chinaDay();
      final monday = today.subtract(Duration(days: today.weekday - 1 + 16 * 7));
      final now = DateTime.now();
      messenger.setMockMethodCallHandler(
        platform,
        (call) async => switch (call.method) {
          'loadAppearance' => {
            'theme': mode.name,
            'systemSeed': 0xff287563,
            'classicStyle': look == 'classic',
            'liquidGlass': look == 'liquid',
          },
          'restore' => cache,
          'loadPersonalSchedule' => jsonEncode({
            'mondays': {'2026-2027-1': monday.toIso8601String()},
          }),
          'loadCountdowns' => jsonEncode([
            for (final (title, offset, place) in [
              ('大学英语', 3, '教三楼 206'),
              ('高等数学', 6, '教一楼 301'),
              ('数据结构', 8, '教二楼 203'),
            ])
              {
                'name': title,
                'note': place,
                'startsAt': DateTime(
                  now.year,
                  now.month,
                  now.day + offset,
                  9,
                ).millisecondsSinceEpoch,
              },
          ]),
          'wikiUpdateInfo' => {
            'packageName': 'com.wustacm.wiki.preview',
            'versionName': '0.6.34-campus-card.8',
          },
          _ => null,
        },
      );
      addTearDown(() => messenger.setMockMethodCallHandler(platform, null));
      final boundaryKey = GlobalKey();
      Future<void> show(Widget app) async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(RepaintBoundary(key: boundaryKey, child: app));
        await tester.pumpAndSettle();
      }

      Future<void> capture(String name, {bool settle = true}) async {
        if (settle) await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        if (Platform.environment['WIKI_MOTION_DRY_RUN'] == 'true') return;
        if (audit) {
          // Inspect actual shaped paragraphs using the CJK font above. Course
          // cells can truncate long records, but the supplied fixture must fit.
          for (final element in find.byType(RichText).evaluate()) {
            final r = element.renderObject;
            if (r is! RenderParagraph || !r.hasSize || r.size.isEmpty) continue;
            final text = r.text.toPlainText();
            if (text.length < 2 || text.length > 120 || text.contains('\n'))
              continue;
            if (r.didExceedMaxLines && text.length < 35)
              failures.add('CLIP|$name|$text');
            final end = text.length;
            final last = r.getBoxesForSelection(
              TextSelection(baseOffset: end - 1, extentOffset: end),
            );
            final before = r.getBoxesForSelection(
              TextSelection(baseOffset: end - 2, extentOffset: end - 1),
            );
            if (last.isNotEmpty &&
                before.isNotEmpty &&
                last.last.top > before.last.top + 2) {
              failures.add('WRAP|$name|$text');
            }
          }
          return;
        }
        final boundary =
            boundaryKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        await tester.runAsync(() async {
          for (final ratio in [1.0, if (responsive == null) 2.0]) {
            final dir = ratio == 1
                ? Directory('${output.path}/inline')
                : output;
            await dir.create(recursive: true);
            final image = await boundary.toImage(pixelRatio: ratio);
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            image.dispose();
            final prefix = responsive == null
                ? mode.name
                : '$look-${mode.name}-${size.width.toInt()}-${size.height.toInt()}-$scale';
            await File('${dir.path}/$prefix-$name.png')
                .writeAsBytes(data!.buffer.asUint8List());
          }
        });
      }

      Future<void> tap(String label) async {
        final tab = ['首页', '课表', '校园', '个人'].indexOf(label);
        if (tab >= 0 && (look == 'liquid' || responsive != null)) {
          final button = find.bySemanticsIdentifier('wiki-tab-$tab');
          expect(button, findsOneWidget);
          await tester.tapAt(tester.getCenter(button));
          await tester.pumpAndSettle();
          return;
        }
        final target = find.text(label).last;
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      Future<void> pressKey(String key) async {
        final target = find.byKey(ValueKey(key)).last;
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await show(const WikiApp());
      if (responsive == 'routes' || responsive == 'routes-all') {
        await renderTabletRoutes(tester, capture, tap, pressKey);
        expect(failures, isEmpty, reason: failures.join('\n'));
        return;
      }
      if (responsive == 'editors') {
        Future<void> dismiss() async {
          tester.state<NavigatorState>(find.byType(Navigator).first).pop();
          await tester.pumpAndSettle();
        }

        await tap('个人');
        await pressKey('open-design');
        await tap('分区');
        await pressKey('color-schedule');
        await capture('area-sample');
        await pressKey('custom-accent');
        await capture('area-rgb');
        await dismiss();
        await dismiss();
        await tap('底栏');
        await pressKey('dock-remove-wallet');
        await pressKey('dock-add');
        await capture('dock-choice');
        await dismiss();
        await tap('动效');
        await pressKey('scene-menu');
        await capture('menu-choice');
        await dismiss();
        await tester.pumpWidget(const SizedBox.shrink());
        expect(failures, isEmpty, reason: failures.join('\n'));
        return;
      }
      await capture('home');
      if (responsive != null) {
        Future<void> back() async {
          await tester
              .state<NavigatorState>(find.byType(Navigator).first)
              .maybePop();
          await tester.pumpAndSettle();
        }

        final tablet =
            size.width > size.height &&
            size.width >= 900 &&
            size.height >= 560 &&
            scale * 16 * 54 <= size.width.clamp(0, 1360);
        final wide =
            size.width >= 840 &&
            (size.width > size.height || size.width >= 1000) &&
            scale * 16 * 44 <= size.width.clamp(0, 1360);
        expect(
          find.byKey(const ValueKey('home-columns')),
          wide ? findsOneWidget : findsNothing,
        );
        expect(
          find.byKey(const ValueKey('home-week-strip')),
          tablet ? findsOneWidget : findsNothing,
        );
        if (tablet) {
          await pressKey('home-day-${today.weekday % 7 + 1}');
          expect(find.text('明日课表'), findsOneWidget);
          await capture('tomorrow');
          await pressKey('home-day-${today.weekday}');
          expect(find.text('今日课表'), findsOneWidget);
        }
        await tester.tap(find.byTooltip('编辑首页'));
        await capture('home-edit');
        expect(
          find.byKey(const ValueKey('home-draft-preview')),
          tablet ? findsOneWidget : findsNothing,
        );
        await back();
        await tap('课表');
        await capture('week');
        await tap('校园');
        await capture('campus');
        expect(
          find.byKey(const ValueKey('campus-navigation')),
          tablet ? findsOneWidget : findsNothing,
        );
        final study = find.text('学习').first;
        await tester.ensureVisible(study);
        await tester.pumpAndSettle();
        await tester.tap(study);
        await tester.pump();
        if (responsive == 'frames') {
          // Capture the live Flutter scene. The elapsed time is fixed in
          // the test binding and independent of PNG encoder speed.
          for (var i = 0; i <= 22; i++) {
            if (i != 0) await tester.pump(const Duration(milliseconds: 20));
            await capture(
              'study-frame-${i.toString().padLeft(2, '0')}',
              settle: false,
            );
          }
        } else {
          await tester.pump(const Duration(milliseconds: 80));
          await capture('study-transition', settle: false);
        }
        await capture('study');
        await tap('个人');
        await capture('profile');
        expect(
          find.byKey(const ValueKey('profile-columns')),
          wide ? findsOneWidget : findsNothing,
        );
        if (find.text('配色与样式').evaluate().isEmpty) {
          await tester.drag(find.byType(ListView).first, const Offset(0, -220));
          await tester.pumpAndSettle();
        }
        await tap('配色与样式');
        await capture('design');
        await tap('分区');
        await capture('areas');
        await tap('布局');
        await capture('layout');
        await tap('底栏');
        await capture('dock');
        await tap('动效');
        await capture('motion');
        await back();

        expect(
          find.byKey(const ValueKey('profile-settings')),
          tablet ? findsOneWidget : findsNothing,
        );
        if (!tablet) await tap('设置');
        expect(
          find.byKey(const ValueKey('wiki-classic-setting')),
          findsOneWidget,
        );
        await capture('settings');
        if (!tablet) await back();
        await tap('首页');
        await capture('home-return');
        await tester.pumpWidget(const SizedBox.shrink());
        return;
      }
      if (!audit &&
          look == 'liquid' &&
          mode == ThemeMode.light &&
          Platform.environment['WIKI_PREVIEW_MOTION'] == 'true') {
        await _record(tester, boundaryKey, output);
        await show(const WikiApp());
      }
      await tap('课表');
      await capture('week');
      await tester.tap(find.byTooltip('课表设置'));
      await capture('week-menu');
      await tap('课表样式');
      await tester.tap(find.text('晴海'));
      await tester.pumpAndSettle();
      await capture('course-style');
      await pressKey('course-sample-0');
      await pressKey('course-swatch-3');
      expect(find.textContaining('#000003'), findsNothing);
      await capture('course-edit');
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      expect(find.text('青山校区作息'), findsNothing);

      await tester.tap(find.text('高等数学').hitTestable().first);
      await capture('detail');
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('添加课程'));
      await capture('edit');
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('选择教学周'));
      await capture('weeks');
      await tap('校园');
      await capture('campus');
      await tap('武科大导航');
      await capture('navigation');
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      await tap('个人');
      await capture('profile');
      await tap('设置');
      await capture('settings');
      final toggle = find.descendant(
        of: find.byKey(const ValueKey('wiki-classic-setting')),
        matching: find.byType(look == 'liquid' ? glass.GlassSwitch : Switch),
      );
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      final rr = tester.getRect(toggle);
      final hand = await tester.startGesture(
        Offset(rr.left + 13, rr.center.dy),
      );
      await tester.pump(const Duration(milliseconds: 180));
      await hand.moveBy(Offset(look == 'classic' ? -10 : 10, 0));
      await tester.pump(const Duration(milliseconds: 120));
      await hand.moveBy(Offset(look == 'classic' ? -6 : 6, 0));
      await capture('switch');
      await hand.cancel();
      await tester.pumpAndSettle();
      await show(const WikiApp());
      await tap('个人');
      await tap('设置');
      if (look != 'classic') await tap('使用系统配色');
      await tester.tap(find.byType(BackButton).last);
      await tester.pumpAndSettle();
      await tap('首页');
      if (look != 'classic') await capture('system');
      await show(const WikiApp());
      await tap('个人');
      await tap('学校统一认证');
      await capture('login');
      cache = {'localAvailable': true};
      await show(const WikiApp());
      await capture('empty');
      cache = _cache();
      await show(const WikiApp());
      await tester.tap(find.byTooltip('编辑首页'));
      await capture('tools');
      await tester.tap(find.byKey(const ValueKey('edit-exams')));
      await capture('exams');
      await tap('手动选择');
      await tester.ensureVisible(find.byType(CheckboxListTile).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CheckboxListTile).last);
      await capture('select-exams');
      await tester.tap(find.byKey(const ValueKey('apply-exams')));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const ValueKey('home-scroll')),
        const Offset(0, 720),
      );
      await tester.pumpAndSettle();
      await pressKey('edit-schedule');
      await tester.tap(find.byKey(const ValueKey('clock-picker')));
      await capture('clocks');
      final style = find.byKey(const ValueKey('clock-progress'));
      await tester.ensureVisible(style);
      await tester.tap(style);
      await tester.pumpAndSettle();
      await capture('progress');
      await tester.tap(find.byKey(const ValueKey('apply-clock')));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const ValueKey('drag-clock')),
        const Offset(-210, 0),
      );
      await tester.pumpAndSettle();
      await pressKey('apply-area');
      await tap('完成');
      await capture('custom');
      await tap('个人');
      await pressKey('open-design');
      await capture('theme');
      await pressKey('swatch-${0x007b7e}');
      await tap('分区');
      await capture('areas');
      await pressKey('color-schedule');
      await pressKey('custom-accent');
      await capture('rgb');
      await pressKey('swatch-${0x8751ae}');
      await pressKey('apply-rgb');
      await pressKey('surface-tint');
      await capture('color');
      await pressKey('apply-area');
      await pressKey('color-exams');
      await pressKey('custom-accent');
      await pressKey('swatch-${0xb43979}');
      await pressKey('apply-rgb');
      await capture('exam-palette');
      await pressKey('apply-area');
      await tap('布局');
      await tap('紧凑');
      await capture('layout');
      await tap('底栏');
      await capture('dock');
      await pressKey('dock-remove-wallet');
      await pressKey('dock-add');
      await capture('dock-add');
      await pressKey('dock-option-/study/status');
      await pressKey('dock-remove-campus');
      final handle = find.byKey(const ValueKey('dock-drag-/study/status'));
      final dest = find.byKey(const ValueKey('dock-drag-schedule'));
      await tester.ensureVisible(handle);
      await tester.pumpAndSettle();
      final begin = tester.getCenter(handle);
      final end = tester.getCenter(dest).translate(0, -29);
      final drag = await tester.startGesture(begin);
      await tester.pump();
      for (var i = 1; i <= 16; i++) {
        await drag.moveTo(Offset.lerp(begin, end, i / 16)!);
        await tester.pump(const Duration(milliseconds: 30));
      }
      await drag.up();
      await tester.pumpAndSettle();
      await capture('dock-sorted');
      await pressKey('apply-design');
      await tap('首页');
      await capture('painted');
      await tester.tapAt(
        tester.getCenter(find.bySemanticsIdentifier('wiki-entry-pages')),
      );
      await capture('dock-pages');
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();

      final entries = <Json>[
        for (final (name, score, credit, point) in [
          ('高等数学', 95, 5, 4.0),
          ('大学物理', 87, 3, 3.7),
          ('数据结构', 92, 4, 4.0),
          ('大学英语', 81, 3, 3.0),
          ('工程制图', 89, 2, 3.7),
        ])
          {
            'name': name,
            'score': '$score',
            'point': '$point',
            'credit': '$credit',
            'term': '2026-2027-1',
            'nature': '必修',
            'assessment': '考试',
          },
      ];
      final store = _SampleStore()
        ..gradeCourses = entries
        ..token = 'local'
        ..examSchedule = [
          ScheduledExam.fromRow({
            'title': '计算机科学与技术综合实践',
            'fields': [
              {
                'name': '时间',
                'value':
                    '${now.add(const Duration(days: 2)).toIso8601String().split("T").first} 09:00–11:00',
              },
              {'name': '场地', 'value': '教一楼 203'},
            ],
          }),
          ScheduledExam.fromRow({
            'title': '工程制图',
            'fields': [
              {
                'name': '时间',
                'value':
                    '${now.subtract(const Duration(days: 1)).toIso8601String().split("T").first} 14:00–16:00',
              },
              {'name': '场地', 'value': '教二楼 501'},
            ],
          }),
        ]
        ..initialized = true;
      for (final building in ['南4-', '北5-']) {
        await store.addLaundryFollow(
          LaundryFollow(shopId: 'demo', shopName: '示例洗衣点', filter: building),
        );
      }
      await show(const WikiApp());
      for (final (name, path, label, icon) in [
        (
          'laundry',
          '/services/laundry',
          '洗衣机',
          Icons.local_laundry_service_outlined,
        ),
        ('grades', '/study/grades', '成绩查询', Icons.bar_chart_outlined),
        ('gpa', '/tools/gpa', '绩点计算', Icons.calculate_outlined),
        ('countdown', '/tools/countdown', '考试倒计时', Icons.timer_outlined),
        ('shuttle', '/services/shuttle', '校车', Icons.directions_bus_outlined),
        ('dorm', '/tools/dorm', '宿舍查询', Icons.apartment_outlined),
        ('times', '/tools/times', '作息时间', Icons.schedule_rounded),
      ]) {
        unawaited(
          openNative(
            tester.element(find.byType(Dashboard)),
            store,
            path,
            label,
            selectTab: (_) {},
            mark: WikiPageMark(path, icon),
          ),
        );
        if (name == 'countdown') {
          await tester.pumpAndSettle();
          await tap('已开考 1 门');
        }
        await capture(name);
        if (name == 'laundry') {
          expect(find.text('南4楼'), findsOneWidget);
          expect(find.textContaining('5 台空闲'), findsOneWidget);
        }
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await tester.pumpAndSettle();
      }
      unawaited(
        openNative(
          tester.element(find.byType(Dashboard)),
          store,
          '/study/status',
          '培养方案',
          selectTab: (_) {},
        ),
      );
      await capture('plan');
      for (int i = 0; i < 3; i++) {
        await pressKey('plan-display');
        await pressKey('plan-zoom-out');
      }
      await capture('plan-zoom');
      await pressKey('plan-display');
      await pressKey('plan-zoom-reset');
      final nameCell = find.byKey(const ValueKey('plan-cell-2-0'));
      await tester.tap(nameCell);
      await capture('plan-detail');
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const ValueKey('plan-cell-2-1')),
        const Offset(-305, 0),
      );
      await tester.pumpAndSettle();
      await tester.drag(nameCell, const Offset(0, -185));
      await capture('plan-scroll');
      await tap('方案正文');
      await capture('plan-prose');
      await tap('所有培养方案');
      await capture('all-plans');
      await tester.pumpWidget(const SizedBox.shrink());
      store.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
      expect(failures, isEmpty, reason: failures.join('\n'));
    });
  }
}
