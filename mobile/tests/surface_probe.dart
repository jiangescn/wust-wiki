// Deterministic, offline interaction workload. Counts builds, not GPU frames.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/main.dart';
import 'package:wust_wiki/home_agenda.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await nativeData;
  });
  testWidgets('Dashboard switches, home editing and exam expansion', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    // Use Flutter's simulated time for the clock as well as its timers.
    // Otherwise a wall-clock minute can tick halfway through exam-reopen.
    final anchor = DateTime(2026, 12, 29, 14);
    final start = t.binding.clock.now();
    DateTime now() => anchor.add(t.binding.clock.now().difference(start));
    var restores = 0;
    messenger.setMockMethodCallHandler(platform, (call) async {
      switch (call.method) {
        case 'loadAppearance':
          return {'theme': 'light', 'liquidGlass': true};
        case 'restore':
          restores++;
          return {'localAvailable': true};
        case 'loadCountdowns':
          return jsonEncode([
            for (int n in [1, 3, 7, 8])
              {
                'name': '模拟考试$n',
                'note': '教学楼$n',
                'startsAt': anchor
                    .add(Duration(days: n))
                    .millisecondsSinceEpoch,
              },
          ]);
        default:
          return null;
      }
    });
    addTearDown(() => messenger.setMockMethodCallHandler(platform, null));
    final previous = debugOnRebuildDirtyWidget;
    addTearDown(() => debugOnRebuildDirtyWidget = previous);
    int total = 0, labels = 0, created = 0;
    final freq = <String, int>{};
    debugOnRebuildDirtyWidget = (e, rebuilding) {
      total++;
      if (!rebuilding) created++;
      if (e.widget is Text) labels++;
      final name = e.widget.runtimeType.toString();
      freq[name] = (freq[name] ?? 0) + 1;
    };
    // The test process includes Flutter tooling, fixtures and the JIT.
    // These counts describe work in this harness, never device startup or FPS.
    final before = ProcessInfo.currentRss;
    await t.pumpWidget(WikiApp(now: now));
    final settle = await t.pumpAndSettle(const Duration(milliseconds: 16));
    final after = ProcessInfo.currentRss;
    debugPrint(
      'STARTUP builds=$total text=$labels settle-pumps=$settle '
      'rss-before=$before rss-after=$after restores=$restores',
    );
    expect(restores, 1);

    Future<void> probe(String action, Finder target) async {
      total = labels = created = 0;
      freq.clear();
      final heights = <int>[];
      await t.tapAt(t.getCenter(target));
      await t.pump();
      final first = total;
      for (int i = 0; i < 32; i++) {
        await t.pump(const Duration(milliseconds: 16));
        if (i < 22 && action.startsWith('exam')) {
          heights.add(t.getSize(find.byType(HomeExamAgenda)).height.round());
        }
      }
      final top = freq.keys.toList()
        ..sort((a, b) => freq[b]!.compareTo(freq[a]!));
      final nodes = top.take(4).map((k) => '$k=${freq[k]}').join(' ');
      debugPrint(
        'SURFACE $action first=$first builds=$total created=$created text=$labels heights=${heights.toSet().length} $nodes',
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }

    Finder tab(int i) => find.bySemanticsIdentifier('wiki-tab-$i');
    for (final i in [1, 2, 3, 0]) {
      await probe('open-$i', tab(i));
    }
    for (final i in [1, 2, 3, 0]) {
      await probe('warm-$i', tab(i));
    }
    await probe('edit', find.byTooltip('编辑首页'));
    await probe('cancel', find.byTooltip('取消').first);
    await probe('exam-open', find.text('共 4 场'));
    await t.ensureVisible(find.text('收起考试安排'));
    await t.pumpAndSettle();
    await probe('exam-close', find.text('收起考试安排'));
    expect(find.text('共 4 场').hitTestable(), findsOneWidget);
    await probe('exam-reopen', find.text('共 4 场'));
    expect(find.text('模拟考试8'), findsOneWidget);
    expect(labels, 0, reason: 'Reopening the same exam list reuses its text.');
    // Separate real minute refresh work from the animation-only measurement.
    HomeExamAgenda agenda() => t.widget(find.byType(HomeExamAgenda));
    final previousMinute = agenda().now;
    final boundary = anchor.add(const Duration(minutes: 1));
    const millisecond = Duration(milliseconds: 1);
    await t.pump(boundary.difference(now()) - millisecond);
    expect(agenda().now, previousMinute);
    await t.pump(millisecond);
    await t.pump();
    expect(agenda().now, boundary);
    expect(find.text('模拟考试8'), findsOneWidget);
    expect(restores, 1, reason: 'Tab changes must share the initial restore.');
    await t.pumpWidget(const SizedBox.shrink());
  });
}
