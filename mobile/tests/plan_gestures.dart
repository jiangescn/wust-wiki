// Comparable, account-free widget work and pinch error. No wall clock timings.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/training_plan.dart';
import 'package:wust_wiki/training_plan_view.dart';

import '../test/plan_fixture.dart';

void main() {
  testWidgets('plan workload: two-finger tracking and a long bilingual document', (
    t,
  ) async {
    t.view.physicalSize = const Size(1080, 2376);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final base = TrainingPlan.fromResult(planFixture(count: 62));
    final plan = TrainingPlan(base.courses, [
      for (var i = 0; i < 22; i++) ...[
        PlanPart.text('第${i + 1}章 培养目标'),
        PlanPart.text('学生应能分析与设计，独立解决问题并参与实践。' * 11),
        PlanPart.text(
          'Learning outcomes and training objectives for this academic program. ' *
              11,
        ),
      ],
      ...base.notes,
    ]);
    int builds = 0, textBuilds = 0;
    final old = debugOnRebuildDirtyWidget;
    addTearDown(() => debugOnRebuildDirtyWidget = old);
    debugOnRebuildDirtyWidget = (element, rebuilding) {
      builds++;
      if (element.widget is Text) textBuilds++;
    };
    await t.pumpWidget(
      MaterialApp(home: Scaffold(body: TrainingPlanReader(plan))),
    );
    await t.pumpAndSettle();
    int paragraphs() =>
        find.byType(EditableText, skipOffstage: false).evaluate().length;
    final pre = paragraphs();
    Finder cell(int r, int c) => find.byKey(ValueKey('plan-cell-$r-$c'));
    await t.drag(cell(3, 1), const Offset(-185, 0));
    await t.pumpAndSettle();
    await t.drag(cell(3, 0), const Offset(0, -256));
    await t.pumpAndSettle();
    final center = t.getCenter(cell(10, 4));
    final a = await t.startGesture(center.translate(-60, 0), pointer: 31);
    final b = await t.startGesture(center.translate(60, 0), pointer: 32);
    await t.pump();
    builds = textBuilds = 0;
    double error = 0;
    for (int i = 1; i <= 12; i++) {
      await a.moveBy(const Offset(-1, 2));
      await b.moveBy(const Offset(3, 2));
      await t.pump(const Duration(milliseconds: 16));
      final axis = t.getCenter(cell(10, 4));
      error = math.max(
        error,
        (axis - center.translate(i.toDouble(), i * 2.0)).distance,
      );
    }
    final pinch = builds, labels = textBuilds;
    await a.up();
    await b.up();
    await t.pumpAndSettle();
    await t.tap(find.text('方案正文'));
    await t.pumpAndSettle();
    int stalled = 0, farthest = 0;
    final prose = find.byKey(const PageStorageKey('plan-prose'));
    double offset() {
      final scrollable = find
          .descendant(of: prose, matching: find.byType(Scrollable))
          .first;
      return t.state<ScrollableState>(scrollable).position.pixels;
    }

    for (int i = 0; i < 18; i++) {
      final last = offset();
      await t.dragFrom(const Offset(190, 640), const Offset(0, -410));
      await t.pumpAndSettle();
      if (offset() <= last + .01) stalled++;
      farthest = math.max(farthest, offset().round());
    }
    debugPrint(
      'PLAN_PROBE hidden-editables=$pre pinch-builds=$pinch text-builds=$labels peak-error-logical-px=${error.toStringAsFixed(2)} stalled=$stalled/18 scroll-px=$farthest',
    );
    expect(stalled, 0);
    expect(error, lessThan(.1));
    expect(labels, 0);
    expect(t.takeException(), isNull);
  });
}
