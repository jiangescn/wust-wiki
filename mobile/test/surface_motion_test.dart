import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassPageTransitionClip;
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/archive_motion.dart';
import 'package:wust_wiki/blog_surface.dart';
import 'package:wust_wiki/delayed_loading.dart';
import 'package:wust_wiki/foundation_service_page.dart';
import 'package:wust_wiki/wiki_glass.dart';
import 'package:wust_wiki/wiki_page.dart';
import 'package:wust_wiki/wiki_style.dart';

class _Service extends AcademicStore {
  final requests = <Completer<Json>>[];
  @override
  Future<Json> queryService(String resource, {Json options = const {}}) {
    final next = Completer<Json>();
    requests.add(next);
    return next.future;
  }
}

void main() {
  testWidgets('快速请求不闪进度圈，慢请求指示器始终位于原按钮中心', (t) async {
    Future<void> show(bool busy) => t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topRight,
            child: FilledButton(
              onPressed: busy ? null : () {},
              child: BusyLabel(
                busy: busy,
                message: '查询中',
                child: const Text('查找课程'),
              ),
            ),
          ),
        ),
      ),
    );
    await show(false);
    final button = find.byType(FilledButton);
    final before = t.getRect(button);
    final spinner = find.byType(CircularProgressIndicator);
    await show(true);
    await t.pump(const Duration(milliseconds: 300));
    expect(spinner, findsNothing);
    await show(false);
    await t.pump(const Duration(milliseconds: 300));
    expect(spinner, findsNothing);
    await show(true);
    await t.pump(const Duration(milliseconds: 510));
    expect(t.getRect(button), before);
    expect(t.getCenter(spinner), before.center);
    await show(false);
    expect(t.getRect(button), before);
    expect(spinner, findsNothing);
  });

  for (final effect in [PageEffect.turn, PageEffect.automatic]) {
    testWidgets('Android 预测返回 $effect 跟手转场，取消时保留详情，确认只返回一层', (t) async {
      final design = effect == PageEffect.turn
          ? const WikiDesign()
          : WikiDesign(transitions: MotionPreferences(effect: effect));
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(pageTransitionsTheme: wikiTransitionsFor(design)),
          builder: (_, child) =>
              WikiStyle(look: WikiLook.liquid, design: design, child: child!),
          home: const Scaffold(body: Text('列表')),
        ),
      );
      final nav = t.state<NavigatorState>(find.byType(Navigator));
      unawaited(
        nav.push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('详情')),
          ),
        ),
      );
      await t.pump();
      await t.pump(const Duration(milliseconds: 130));
      final page = find.text('详情');
      final turning = effect == PageEffect.turn;
      ArchivePlaneRender plane() => t.renderObject<ArchivePlaneRender>(
        find
            .ancestor(of: page, matching: find.byType(ArchivePlaneTransition))
            .first,
      );
      if (turning) {
        expect(plane().progress, inExclusiveRange(0, 1));
      } else {
        expect(t.getTopLeft(page).dx, inExclusiveRange(0, 800));
      }
      await t.pumpAndSettle();
      expect(
        find.ancestor(of: page, matching: find.byType(GlassPageTransitionClip)),
        turning ? findsNothing : findsOneWidget,
      );
      expect(t.getTopLeft(page).dx, 0);
      final route = ModalRoute.of(t.element(page))!;
      Future<void> event(String name, [double progress = 0]) async {
        final msg = const StandardMethodCodec().encodeMethodCall(
          MethodCall(name, {
            'touchOffset': [1.0 + progress * 500, 285.0],
            'progress': progress,
            'swipeEdge': 0,
          }),
        );
        await t.binding.defaultBinaryMessenger.handlePlatformMessage(
          'flutter/backgesture',
          msg,
          (_) {},
        );
        await t.pump();
      }

      for (final cancel in [true, false]) {
        await event('startBackGesture');
        await event('updateBackGestureProgress', .44);
        expect(route.popGestureInProgress, isTrue);
        if (turning) {
          expect(plane().progress, closeTo(.56, .001));
        } else {
          expect(t.getTopLeft(page).dx, closeTo(800 * .44, 1));
        }
        await event(cancel ? 'cancelBackGesture' : 'commitBackGesture');
        await t.pumpAndSettle();
        if (cancel) {
          expect(page, findsOneWidget);
          expect(t.getTopLeft(page).dx, 0);
          expect(route.popGestureInProgress, isFalse);
        }
      }
      expect(page, findsNothing);
      expect(nav.canPop(), isFalse);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('重定向更新从当前画面继续，表单和焦点不会重新挂载', (t) async {
    final revision = ValueNotifier(0);
    addTearDown(revision.dispose);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<int>(
            valueListenable: revision,
            builder: (_, v, child) =>
                ContentReveal.grouped(child!, revision: v),
            child: const TextField(),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final input = find.byType(TextField);
    await t.enterText(input, '保留输入');
    await t.pump();
    final state = t.state(input);
    final start = t.getTopLeft(input);
    revision.value = 1;
    await t.pump();
    expect(t.getTopLeft(input), start);
    await t.pump(const Duration(milliseconds: 55));
    final middle = t.getTopLeft(input);
    expect(middle.dy, greaterThan(start.dy));
    expect(middle.dy, lessThan(start.dy + 5));
    revision.value = 2;
    await t.pump();
    expect((t.getTopLeft(input) - middle).distance, lessThan(1e-6));
    await t.pumpAndSettle();
    expect(t.state(input), same(state));
    expect(find.text('保留输入'), findsOneWidget);
    expect(t.getTopLeft(input), start);
    expect(t.testTextInput.isVisible, isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('慢刷新保留旧列表与滚动位置，响应到达后换新', (t) async {
    final store = _Service();
    addTearDown(store.dispose);
    Json data(String version) => {
      'rows': <Json>[
        for (int i = 0; i < 24; i++)
          {
            'title': '$version $i',
            'fields': [
              {'name': '示例', 'value': '展示内容'},
            ],
          },
      ],
    };
    await t.pumpWidget(
      MaterialApp(
        home: FoundationServicePage(
          store: store,
          resource: 'raw-schedule',
          title: '测试列表',
        ),
      ),
    );
    await t.pump();
    store.requests.single.complete(data('原记录'));
    await t.pumpAndSettle();
    final list = find.byType(ListView).first;
    final scroll = find
        .descendant(of: list, matching: find.byType(Scrollable))
        .first;
    await t.drag(list, const Offset(0, -580));
    await t.pumpAndSettle();
    final position = t.state<ScrollableState>(scroll).position;
    final y = position.pixels;
    ArchiveRevealRender clip(String name) =>
        t.renderObject<ArchiveRevealRender>(
          find.ancestor(
            of: find.text(name),
            matching: find.byType(ArchiveReveal),
          ),
        );
    expect(y, greaterThan(100));
    await t.tap(find.byTooltip('刷新'));
    await t.pump();
    for (final ms in [100, 405, 240]) {
      await t.pump(Duration(milliseconds: ms));
      expect(find.text('原记录 6'), findsOneWidget);
      expect(clip('原记录 6').progress, 1);
      expect(position.pixels, y);
    }
    store.requests.last.complete(data('新记录'));
    await t.pump();
    // The response can be delivered in a post-frame continuation. Sample
    // actual frames, including the late stagger of the sixth visible row.
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 32));
      if (find.text('新记录 6').evaluate().isNotEmpty &&
          clip('新记录 6').progress > 0)
        break;
    }
    final incoming = clip('新记录 6');
    expect(incoming.viewport.width, inExclusiveRange(0, incoming.size.width));
    expect(incoming.viewport.height, incoming.size.height);
    expect(position.pixels, y);
    await t.pumpAndSettle();
    expect(incoming.progress, 1);
    expect(find.text('新记录 6'), findsOneWidget);
    expect(find.text('原记录 6'), findsNothing);
    expect(t.state<ScrollableState>(scroll).position, same(position));
    expect(position.pixels, y);
    expect(t.takeException(), isNull);
  });

  testWidgets('底栏切换中始终有一层保持不透明', (t) async {
    for (final entering in [true, false]) {
      await t.pumpWidget(
        MaterialApp(
          home: WikiPageSprings.transform(
            .37,
            const Text('页面'),
            incoming: entering,
          ),
        ),
      );
      final opacity = t.widget<Opacity>(
        find
            .ancestor(of: find.text('页面'), matching: find.byType(Opacity))
            .first,
      );
      expect(opacity.opacity, entering ? .37 : 1.0);
    }
  });
}
