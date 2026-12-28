import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/archive_motion.dart';
import 'package:wust_wiki/campus_card/page.dart';
import 'package:wust_wiki/campus_card/report.dart';
import 'package:wust_wiki/campus_card/transactions.dart';
import 'package:wust_wiki/wiki_style.dart';

import 'example.dart';
import 'interaction_test.dart' show tapText;
import 'meter_fixture.dart';
import 'report_fixture.dart';

void main() {
  ExampleCard setup(WidgetTester t, DormFixture dorm) {
    final card = ExampleCard()..override = dorm.answer;
    addTearDown(card.school.dispose);
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    return card;
  }

  for (final look in WikiLook.values) {
    testWidgets('$look 钱包原地换周期，慢请求和缓存都保留滚动位置、余额和双表', (t) async {
      final dorm = DormFixture();
      final card = setup(t, dorm);
      final gate = Completer<void>();
      final now = DateTime.now();
      final month = ReportRange.at(ReportPeriod.month, now, now);
      final week = ReportRange.at(ReportPeriod.week, now, now);
      final previous = month.shifted(-1, now)!;
      var deliberatelySlow = false;
      var waiting = false;
      card.override = (path, body) async {
        if (path == reportApi &&
            deliberatelySlow &&
            body!['starttime'] == cardDate(previous.start)) {
          waiting = true;
          await gate.future;
        }
        return dorm.answer(path, body);
      };
      final layout = const WalletLayout().toggleField(WalletField.comparison);
      await t.pumpWidget(
        card.page(
          wallet: true,
          withDock: true,
          look: look,
          design: WikiDesign(wallet: layout),
        ),
      );
      await t.pumpAndSettle();
      final scrollable = find
          .ancestor(of: find.text('消费看板'), matching: find.byType(Scrollable))
          .first;
      final scroll = t.state<ScrollableState>(scrollable).position;
      scroll.jumpTo(150);
      await t.pumpAndSettle();
      final offset = scroll.pixels;
      final panel = t.element(find.text('宿舍电费'));
      final balanceLabel = find.text('86.50 元', skipOffstage: false);
      final balance = t.element(balanceLabel);
      final titleY = t.getTopLeft(find.text('消费看板')).dy;
      final trendY = t.getTopLeft(find.text('支出趋势')).dy;
      int reads() => card.calls.where((path) => path == reportApi).length;
      final initialReads = reads();
      void stable() {
        expect(t.state<ScrollableState>(scrollable).position, same(scroll));
        expect(scroll.pixels, closeTo(offset, .01));
        expect(t.getTopLeft(find.text('消费看板')).dy, closeTo(titleY, .01));
        expect(t.element(find.text('宿舍电费')), same(panel));
        expect(t.element(balanceLabel), same(balance));
        final label = t.renderObject<ArchiveRevealRender>(
          find
              .ancestor(
                of: find.text('宿舍电费'),
                matching: find.byType(ArchiveReveal),
              )
              .first,
        );
        expect(label.progress, 1);
        expect(find.byType(LinearProgressIndicator), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(dorm.reads, hasLength(2));
        expect(card.calls.where((p) => p == 'user/info'), hasLength(1));
      }

      await t.tap(find.text('周报'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 80));
      stable();
      await t.pumpAndSettle();
      expect(find.text(week.label), findsOneWidget);
      expect(t.getTopLeft(find.text('支出趋势')).dy, closeTo(trendY, .01));
      if (!week.start.isBefore(month.start)) expect(reads(), initialReads);
      final afterWeek = reads();
      final balanceBefore = balance.widget;
      final meterBefore = panel.widget;
      await t.tap(find.text('月报'));
      await t.pumpAndSettle();
      stable();
      expect(reads(), afterWeek);
      expect(panel.widget, same(meterBefore));
      expect(balance.widget, same(balanceBefore));
      final total = find.byKey(const ValueKey('report-total'));
      final displayed = t.element(total);
      final amount = t.widget<Text>(total).data;
      deliberatelySlow = true;
      await t.tap(find.byTooltip('上一期'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 650));
      expect(waiting, isTrue);
      // Never show an old total under a new date. Commit both at once.
      expect(find.text(month.label), findsOneWidget);
      expect(find.text(previous.label), findsNothing);
      expect(t.element(total), same(displayed));
      expect(t.widget<Text>(total).data, amount);
      expect(find.textContaining('正在读取'), findsNothing);
      stable();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('正在读取${previous.label}'), findsOneWidget);
      expect(find.text(month.label), findsOneWidget);
      expect(t.getTopLeft(find.text('支出趋势')).dy, closeTo(trendY, .01));
      stable();
      gate.complete();
      await t.pumpAndSettle();
      stable();
      expect(find.text(previous.label), findsOneWidget);
      expect(find.textContaining('正在读取'), findsNothing);
      expect(total, findsOneWidget);
      final completed = reads();
      await t.tap(find.byTooltip('下一期'));
      await t.pumpAndSettle();
      stable();
      expect(reads(), completed);
      expect(find.text(month.label), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('首次读钱包时换周月报，自动补对比不闪进度条或挤动排行', (t) async {
    final dorm = DormFixture();
    final card = setup(t, dorm);
    t.view.physicalSize = const Size(390, 1900);
    final first = Completer<void>(), compare = Completer<void>();
    final now = DateTime.now();
    final month = ReportRange.at(ReportPeriod.month, now, now);
    final last = month.shifted(-1, now)!;
    var reads = 0, comparing = false;
    card.override = (path, body) async {
      if (path == reportApi) {
        if (++reads == 1) await first.future;
        if (body!['starttime'] == cardDate(last.start)) {
          comparing = true;
          await compare.future;
        }
      }
      return dorm.answer(path, body);
    };
    void quiet() {
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('加载对比'), findsNothing);
    }

    await t.pumpWidget(card.page(wallet: true));
    await t.pump();
    await t.pump(const Duration(milliseconds: 650));
    expect(reads, 1);
    quiet();
    for (final period in ['周报', '月报']) {
      await t.tap(find.text(period));
      await t.pump();
      await t.pump(const Duration(milliseconds: 160));
      quiet();
      expect(find.textContaining('正在读取'), findsNothing);
    }
    first.complete();
    await t.pumpAndSettle();
    expect(comparing, isTrue);
    expect(find.text(month.label), findsOneWidget);
    final rank = find.text('单笔支出排行');
    final before = t.getTopLeft(rank).dy;
    quiet();
    await t.pump(const Duration(milliseconds: 1100));
    quiet();
    expect(t.getTopLeft(rank).dy, closeTo(before, .01));
    compare.complete();
    await t.pumpAndSettle();
    quiet();
    expect(t.getTopLeft(rank).dy, closeTo(before, .01));
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('平板等高双表与看板控件，缩放和收支切换保留遮罩，不重读电表', (t) async {
    final dorm = DormFixture()..noPrice = true;
    final card = setup(t, dorm);
    t.view.physicalSize = const Size(1280, 800);
    await t.pumpWidget(card.page(wallet: true, withDock: true));
    await t.pumpAndSettle();
    final summaries = find.byKey(const ValueKey('wallet-summaries'));
    final toolbar = find.byKey(const ValueKey('wallet-report-toolbar'));
    expect(summaries, findsOneWidget);
    expect(toolbar, findsOneWidget);
    expect(
      t.getCenter(find.text('一卡通余额')).dx,
      lessThan(t.getCenter(find.text('宿舍电费')).dx),
    );
    expect(
      t.getCenter(find.text('一卡通余额')).dy,
      closeTo(t.getCenter(find.text('宿舍电费')).dy, 2),
    );
    expect(t.getRect(toolbar).top, greaterThan(t.getRect(summaries).bottom));
    expect(
      t.getRect(find.byKey(const ValueKey('report-trend'))).bottom,
      lessThan(730),
    );
    await t.tap(find.byTooltip('隐藏金额'));
    await t.pumpAndSettle();
    await t.tap(find.text('收入'));
    await t.pumpAndSettle();
    expect(find.text('•••• 元'), findsNWidgets(3));
    t.view.physicalSize = const Size(480, 860);
    await t.pumpAndSettle();
    expect(summaries, findsNothing);
    expect(toolbar, findsNothing);
    expect(find.text('•••• 元'), findsNWidgets(3));
    t.view.physicalSize = const Size(1280, 800);
    await t.pumpAndSettle();
    expect(summaries, findsOneWidget);
    expect(find.text('•••• 元'), findsNWidgets(3));
    expect(dorm.reads, hasLength(2));
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('平板钱包编辑只读预览，遮罩和未保存的开关随窗口恢复', (t) async {
    final dorm = DormFixture()..noPrice = true;
    final card = setup(t, dorm);
    t.view.physicalSize = const Size(1280, 800);
    await t.pumpWidget(card.page(wallet: true, withDock: true));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('隐藏金额'));
    await t.pumpAndSettle();
    final before = List.of(card.calls);
    await t.tap(find.byTooltip('编辑钱包'));
    await t.pumpAndSettle();
    final preview = find.byKey(const ValueKey('wallet-draft-preview'));
    Finder inPreview(String label) =>
        find.descendant(of: preview, matching: find.text(label));
    expect(
      t.getRect(preview).left,
      greaterThanOrEqualTo(
        t.getRect(find.byKey(const ValueKey('wallet-edit-list'))).right,
      ),
    );
    expect(inPreview('•••• 元'), findsNWidgets(3));
    expect(find.text('86.50 元'), findsNothing);
    await t.tap(find.byKey(const ValueKey('toggle-electricity')));
    await t.pumpAndSettle();
    expect(inPreview('宿舍电费'), findsNothing);
    t.view.physicalSize = const Size(480, 860);
    await t.pumpAndSettle();
    expect(preview, findsNothing);
    t.view.physicalSize = const Size(1280, 800);
    await t.pumpAndSettle();
    expect(inPreview('宿舍电费'), findsNothing);
    await t.drag(preview, const Offset(0, -1300));
    await t.pumpAndSettle();
    expect(card.calls, before);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(preview, findsNothing);
    expect(find.text('宿舍电费'), findsOneWidget);
    expect(find.text('•••• 元'), findsNWidgets(3));
    expect(dorm.reads, hasLength(2));
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('拖动预览不请求，真正切到钱包后显示余额、双表和看板，切回不重复查询', (t) async {
    final dorm = DormFixture();
    final card = setup(t, dorm);
    Future<void> select(bool active) async {
      await t.pumpWidget(
        card.page(wallet: true, active: active, withDock: true),
      );
      await t.pumpAndSettle();
    }

    await select(false);
    expect(card.calls, isEmpty);
    expect(card.school.reads, 0);
    await select(true);
    expect(find.text('一卡通余额'), findsOneWidget);
    expect(find.text('86.50 元'), findsOneWidget);
    expect(find.text('25.99 元'), findsOneWidget);
    expect(find.text('74.07 元'), findsOneWidget);
    expect(find.textContaining('参考电价'), findsNothing);
    expect(find.textContaining('0.57 元/度'), findsNothing);
    expect(find.text('0.60 元/度'), findsOneWidget);
    expect(find.text('消费看板'), findsOneWidget);
    expect(card.calls, contains(reportApi));
    final count = card.calls.length;
    // The controls are already on screen. Scrolling them to the top would
    // intentionally prefetch the historical comparison below the chart.
    await t.tap(find.text('收入'));
    await t.pumpAndSettle();
    await t.tap(find.text('支出'));
    await t.pumpAndSettle();
    await select(false);
    await select(true);
    expect(card.calls, hasLength(count));
    await t.tap(find.byTooltip('隐藏金额'));
    await t.pumpAndSettle();
    expect(find.text('•••• 元'), findsNWidgets(3));
    for (final n in ['86.50', '25.99', '74.07']) {
      expect(find.textContaining(n), findsNothing);
    }
    expect(find.text('123.45 度'), findsOneWidget);
    await t.tap(find.byTooltip('刷新钱包'));
    await t.pumpAndSettle();
    expect(dorm.reads.map((r) => r['room']), [
      '00S4',
      '00AC7',
      '00S4',
      '00AC7',
    ]);
    expect(card.calls.length, greaterThan(count));
    expect(find.text('•••• 元'), findsNWidgets(3));
  });

  testWidgets('沁湖只选一次栋层和房间，刷新时保留插座与空调两条路径', (t) async {
    final dorm = DormFixture(qinhu: true)..missingRoom = true;
    final card = setup(t, dorm);
    await t.pumpWidget(card.page(wallet: true));
    await t.pumpAndSettle();
    for (final option in ['选择房间', '示例校区', '沁湖一舍CD栋', 'D栋5层']) {
      await tapText(t, option);
    }
    expect(find.text('29501房间'), findsNothing);
    await tapText(t, '9501房间');
    expect(find.text('沁湖一舍D栋 · 9501室'), findsOneWidget);
    expect(find.text('插座'), findsOneWidget);
    expect(find.text('空调'), findsOneWidget);
    expect(find.text('25.99 元'), findsOneWidget);
    expect(find.text('74.07 元'), findsOneWidget);
    await t.tap(find.byTooltip('刷新钱包'));
    await t.pumpAndSettle();
    expect(dorm.reads.map((r) => r['room']), [
      '00S4',
      '00AC7',
      '00S4',
      '00AC7',
    ]);
  });

  testWidgets('从选房只选一次楼层和房间，同一账号的钱包和一卡通复用选择和金额遮罩', (t) async {
    final dorm = DormFixture()..missingRoom = true;
    final card = setup(t, dorm);
    final memory = CardViewMemory();
    await t.pumpWidget(card.page(wallet: true, viewMemory: memory));
    await t.pumpAndSettle();
    expect(find.text('消费看板'), findsOneWidget);
    expect(dorm.paths, isEmpty);
    await tapText(t, '选择房间');
    await tapText(t, '取消选房');
    expect(find.text('消费看板'), findsOneWidget);
    await tapText(t, '选择房间');
    await tapText(t, '示例校区');
    await tapText(t, '示例学生公寓');
    expect(find.text('照明3层'), findsNothing);
    expect(find.text('3层（空调）'), findsNothing);
    await tapText(t, '3层');
    expect(find.text('1301房间'), findsNothing);
    expect(find.text('303房间（插座）'), findsOneWidget);
    await tapText(t, '301房间');
    expect(dorm.reads.map((r) => r['room']), ['00S4', '00AC7']);
    expect(memory.room?.cooling?.fields['room'], '00AC7');
    expect(find.text('25.99 元'), findsOneWidget);
    expect(find.text('74.07 元'), findsOneWidget);
    await t.tap(find.byTooltip('隐藏金额'));
    await t.pumpAndSettle();
    expect(memory.hidden, isTrue);
    final paths = dorm.paths.length;
    final calls = card.calls.where((p) => p == reportApi).length;
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(card.page(viewMemory: memory));
    await t.pumpAndSettle();
    expect(dorm.paths, hasLength(paths));
    expect(dorm.reads.map((r) => r['room']), [
      '00S4',
      '00AC7',
      '00S4',
      '00AC7',
    ]);
    expect(card.calls.where((p) => p == reportApi), hasLength(calls));
    expect(find.text('•••• 元'), findsNWidgets(3));
    expect(memory.revision, 1);
    card.school.changeOwner();
    await t.pumpAndSettle();
    expect(memory.room, isNull);
    expect(memory.hidden, isFalse);
    expect(find.text('123.45 度'), findsNothing);
  });

  testWidgets('选房后取消重新选择时保留双表，另一路缺读数也能继续看账单', (t) async {
    final dorm = DormFixture()..missingAir = true;
    final card = setup(t, dorm);
    await t.pumpWidget(card.page(wallet: true));
    await t.pumpAndSettle();
    expect(find.text('25.99 元'), findsOneWidget);
    expect(find.text('空调暂时没有读数。'), findsOneWidget);
    expect(find.text('74.07 元'), findsNothing);
    await tapText(t, '重新选房');
    await tapText(t, '取消选房');
    expect(find.text('25.99 元'), findsOneWidget);
    expect(card.calls, contains(reportApi));
    dorm.missingAir = false;
    await t.tap(find.byTooltip('刷新钱包'));
    await t.pumpAndSettle();
    expect(find.text('74.07 元'), findsOneWidget);
  });

  testWidgets('校方账号切换时丢弃迟到的电量请求，不再读取下一块表和账单', (t) async {
    final dorm = DormFixture();
    final card = setup(t, dorm);
    final delayed = Completer<Object?>();
    card.override = (path, body) async {
      if (path == 'utilities/account') return delayed.future;
      return dorm.answer(path, body);
    };
    await t.pumpWidget(card.page(wallet: true));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    expect(card.calls.last, 'utilities/account');
    card.school.changeOwner();
    await t.pumpAndSettle();
    delayed.complete(null);
    await t.pumpAndSettle();
    expect(card.calls.where((p) => p == 'utilities/account'), hasLength(1));
    expect(card.calls, isNot(contains(reportApi)));
    expect(find.text('86.50 元'), findsNothing);
    expect(find.text('25.99 元'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
