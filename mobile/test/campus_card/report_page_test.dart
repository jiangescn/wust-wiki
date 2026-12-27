import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/campus_card/models.dart';
import 'package:wust_wiki/campus_card/report.dart';
import 'package:wust_wiki/campus_card/transactions.dart';
import 'package:wust_wiki/wiki_style.dart';

import 'client_test.dart' show ok;
import 'example.dart';
import 'interaction_test.dart' show tapText;
import 'report_fixture.dart';

void main() {
  Future<void> showCard(
    WidgetTester t,
    ExampleCard card, {
    WikiLook look = WikiLook.liquid,
    bool reduced = false,
  }) async {
    addTearDown(card.school.dispose);
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      card.page(look: look, realHeader: true, disableAnimations: reduced),
    );
    await t.pumpAndSettle();
    expect(card.calls, isNot(contains(reportApi)));
  }

  Future<void> reveal(WidgetTester t, Finder item) async {
    if (item.evaluate().isEmpty) {
      await t.scrollUntilVisible(
        item,
        160,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await t.ensureVisible(item);
    await t.pumpAndSettle();
  }

  String value(WidgetTester t, String key) =>
      t.widget<Text>(find.byKey(ValueKey(key))).data!;
  final now = DateTime.now();
  final month = ReportRange.at(ReportPeriod.month, now, now);

  testWidgets('打开才读账单，收支共用快照，滑动趋势，切换商户与排行，金额遮罩联动', (t) async {
    final queries = <CardJson>[];
    final card = ExampleCard()
      ..override = (path, body) async {
        if (path == reportApi) queries.add(body!);
        return reportFixture(path, body);
      };
    await showCard(t, card);
    await tapText(t, '消费看板');
    expect(find.text('支出趋势'), findsOneWidget);
    expect(queries.first['starttime'], cardDate(month.start));
    expect(queries.first['endtime'], cardDate(month.end));
    expect(queries.every((e) => e['tradetype'] == '-1'), isTrue);
    final total = value(t, 'report-total');
    expect(total, isNot('¥0.00'));
    final line = find.byKey(const ValueKey('report-trend'));
    await t.dragFrom(t.getCenter(line), const Offset(-240, 0));
    await t.pumpAndSettle();
    expect(value(t, 'report-point'), startsWith(reportDay(month.start)));
    await t.tapAt(t.getTopRight(line) + const Offset(-1, 20));
    await t.pumpAndSettle();
    expect(value(t, 'report-point'), startsWith(reportDay(month.end)));
    final reads = queries
        .where((q) => q['starttime'] == cardDate(month.start))
        .length;
    await tapText(t, '收入');
    expect(value(t, 'report-total'), '¥400.00');
    expect(find.text('收入趋势'), findsOneWidget);
    await tapText(t, '支出');
    expect(value(t, 'report-total'), total);
    await tapText(t, '商户');
    final circle = find.byKey(const ValueKey('report-ring'));
    await reveal(t, circle);
    final size = t.getSize(circle);
    await t.tapAt(t.getCenter(circle) + Offset(1, -size.height * .39));
    await t.pumpAndSettle();
    expect(value(t, 'report-ring-amount'), isNot(total.substring(1)));
    await reveal(t, find.byTooltip('清除筛选'));
    expect(find.byType(InputChip), findsOneWidget);
    await t.tap(find.byTooltip('清除筛选'));
    await t.pumpAndSettle();
    expect(find.byType(InputChip), findsNothing);
    await tapText(t, '查看更多');
    expect(find.text('单笔支出排行'), findsOneWidget);
    expect(
      queries.where((q) => q['starttime'] == cardDate(month.start)),
      hasLength(reads),
    );
    await t.tap(find.byTooltip('隐藏金额'));
    await t.pumpAndSettle();
    expect(find.textContaining('−¥••••'), findsWidgets);
    await tapText(t, '收入');
    await t.drag(find.byType(ListView).last, const Offset(0, 1200));
    await t.pumpAndSettle();
    expect(value(t, 'report-total'), '¥••••');
    expect(value(t, 'report-point'), contains('••••'));
    expect(find.textContaining('400.00'), findsNothing);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.text('•••• 元'), findsNWidgets(2));
    expect(find.text('26.45 元'), findsNothing);
  });

  testWidgets('往前翻月，点柱回查，周报和年报与自定义跨年区间均有独立口径', (t) async {
    final queries = <CardJson>[];
    final card = ExampleCard()
      ..override = (path, body) async {
        if (path == reportApi) queries.add(body!);
        return null;
      };
    await showCard(t, card, look: WikiLook.classic, reduced: true);
    await tapText(t, '消费看板');
    await reveal(t, find.text('月支出对比'));
    expect(queries, hasLength(5));
    final last = month.shifted(-1, now)!;
    final bar = find.byKey(ValueKey('report-bar-${cardDate(last.start)}'));
    await reveal(t, bar);
    await t.tap(bar);
    await t.pumpAndSettle();
    expect(find.text(last.label), findsOneWidget);
    await t.tap(find.byTooltip('下一期'));
    await t.pumpAndSettle();
    expect(find.text(month.label), findsOneWidget);
    expect(
      queries.where((q) => q['starttime'] == cardDate(month.start)),
      hasLength(1),
    );
    await tapText(t, '周报');
    expect(
      find.text(ReportRange.at(ReportPeriod.week, now, now).label),
      findsOneWidget,
    );
    await tapText(t, '年报');
    expect(find.text('${now.year}年'), findsOneWidget);
    await reveal(t, find.text('加载对比'));
    final before = queries.length;
    await tapText(t, '加载对比');
    expect(queries.length, before + 4);
    await tapText(t, '自定义');
    await t.tap(find.byIcon(Icons.edit_outlined));
    await t.pumpAndSettle();
    final fields = find.byType(TextField);
    final dates = MaterialLocalizations.of(t.element(fields.first));
    await t.enterText(
      fields.first,
      dates.formatCompactDate(DateTime(2024, 12, 28)),
    );
    await t.enterText(
      fields.last,
      dates.formatCompactDate(DateTime(2025, 1, 3)),
    );
    await tapText(t, '查看');
    expect(find.text('2024/12/28 – 2025/1/3'), findsOneWidget);
    expect(
      queries.any(
        (q) => q['starttime'] == '2024-12-28' && q['endtime'] == '2025-01-03',
      ),
      isTrue,
    );
    await t.tap(find.byTooltip('上一期'));
    await t.pumpAndSettle();
    expect(find.text('2024/12/21 – 12/27'), findsOneWidget);
  });

  testWidgets('空账单不绘制虚假构成，刷新遇到坏页保留上次完整数据，重试可恢复', (t) async {
    var mode = 0;
    final card = ExampleCard()
      ..override = (path, body) async {
        if (path != reportApi) return null;
        if (mode == 0) return ok({'rows': [], 'totalpage': 0});
        if (mode == 2)
          return ok({
            'rows': [
              {'txamt': -100, 'txdate': 'invalid'},
            ],
            'totalpage': 1,
          });
        return null;
      };
    await showCard(t, card, look: WikiLook.expressive);
    await tapText(t, '消费看板');
    expect(find.text('这段时间暂无支出记录。'), findsOneWidget);
    expect(find.byKey(const ValueKey('report-ring')), findsNothing);
    mode = 1;
    await t.tap(find.byTooltip('刷新看板'));
    await t.pumpAndSettle();
    expect(value(t, 'report-total'), '¥12.50');
    mode = 2;
    await t.tap(find.byTooltip('刷新看板'));
    await t.pumpAndSettle();
    expect(find.textContaining('保留上次结果'), findsOneWidget);
    expect(value(t, 'report-total'), '¥12.50');
    mode = 1;
    await tapText(t, '重试');
    expect(find.textContaining('保留上次结果'), findsNothing);
  });

  testWidgets('请求中快速切换周期只执行最后一次，不混入上一期分页或覆盖当前数据', (t) async {
    final first = Completer<Object?>();
    final queries = <CardJson>[];
    final card = ExampleCard()
      ..override = (path, body) async {
        if (path == reportApi) {
          queries.add(body!);
          if (queries.length == 1) return first.future;
        }
        return null;
      };
    await showCard(t, card);
    await t.tap(find.text('消费看板'));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.byTooltip('上一期'));
    await t.pump();
    await t.tap(find.byTooltip('上一期'));
    await t.pump();
    first.complete(
      ok({
        'rows': [
          {'txamt': -98765, 'txdate': cardDate(month.start)},
        ],
        'totalpage': 3,
      }),
    );
    await t.pumpAndSettle();
    final range = month.shifted(-2, now)!;
    expect(find.text(range.label), findsOneWidget);
    expect(value(t, 'report-total'), '¥12.50');
    expect(queries[1]['starttime'], cardDate(range.start));
    expect(queries.where((q) => q['pageNumber'] > 0), isEmpty);
  });

  testWidgets('对比失败单独重试，保留当前金额并区分缺失期和实际零值', (t) async {
    var fail = true;
    final card = ExampleCard()
      ..override = (path, body) async {
        if (path != reportApi || body!['starttime'] == cardDate(month.start))
          return null;
        if (fail)
          return ok({
            'rows': [
              {'txamt': -500, 'txdate': 'bad'},
            ],
            'totalpage': 1,
          });
        return ok({'rows': [], 'totalpage': 0});
      };
    await showCard(t, card);
    await tapText(t, '消费看板');
    await reveal(t, find.text('月支出对比'));
    expect(find.text('—'), findsNWidgets(4));
    await reveal(t, find.text('重试'));
    fail = false;
    await tapText(t, '重试');
    expect(find.text('—'), findsNothing);
    expect(find.text('0.00'), findsNWidgets(4));
    expect(find.text('12.50'), findsWidgets);
  });

  testWidgets('切换学校账号终止后续看板翻页，迟到的金额与商户不会出现', (t) async {
    final first = Completer<Object?>();
    final card = ExampleCard()
      ..override = (path, body) async =>
          path == reportApi ? first.future : null;
    await showCard(t, card);
    await t.tap(find.text('消费看板'));
    await t.pump();
    card.school.changeOwner();
    first.complete(
      ok({
        'rows': [
          {
            'txamt': -98765,
            'txdate': cardDate(month.start),
            'mername': '旧账号商户',
          },
        ],
        'totalpage': 3,
      }),
    );
    await t.pumpAndSettle();
    expect(find.text('重新读取学校身份'), findsOneWidget);
    expect(find.textContaining('987.65'), findsNothing);
    expect(find.textContaining('旧账号商户'), findsNothing);
    expect(card.calls.where((p) => p == reportApi), hasLength(1));
    await t.pumpWidget(const SizedBox());
  });
}
