import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/campus_card/details.dart';
import 'package:wust_wiki/campus_card/models.dart';
import 'package:wust_wiki/campus_card/report.dart';
import 'package:wust_wiki/campus_card/transactions.dart';

void main() {
  final now = DateTime(2026, 12, 27, 17, 30);
  final month = ReportRange.at(ReportPeriod.month, now, now);
  const row = CardTransaction(
    '学生食堂',
    '2026-12-03 11:55:59',
    '-0.01',
    summary: '消费',
    merchant: '学生食堂',
  );
  final failure = throwsA(isA<CardFailure>());

  test('自然周从周一起算，闰年、跨年、当期和等长自定义区间使用包含首尾的自然日', () {
    expect(month.days, 27);
    expect(month.shifted(1, now), isNull);
    expect(month.shifted(-1, now)!.days, 30);
    expect(month.shifted(-1, now)!.shifted(1, now)!.dates, month.dates);
    final week = ReportRange.at(ReportPeriod.week, DateTime(2026), now);
    expect(week.dates, (DateTime(2025, 12, 29), DateTime(2026, 1, 4)));
    expect(week.shifted(-1, now)!.days, 7);
    expect(week.label, '2025/12/29 – 2026/1/4');
    final leap = ReportRange.at(ReportPeriod.year, DateTime(2024), now);
    expect(leap.days, 366);
    expect(leap.shifted(-1, now)!.days, 365);
    final custom = ReportRange.custom(DateTime(2026, 12, 21), now);
    expect(custom.shifted(-1, now)!.dates, (
      DateTime(2026, 12, 14),
      DateTime(2026, 12, 20),
    ));
    expect(custom.shifted(1, now), isNull);
    expect(() => ReportRange.custom(DateTime(2025), now), failure);
    expect(() => ReportRange.custom(now, DateTime(2025)), failure);
  });

  test('学校分与 Wiki 元同口径，正负分开，金额相同按时间降序且不折叠重复扣款', () {
    final school = CardBills.parse(
      {
        'totalpage': 1,
        'rows': [
          {
            'txamt': -1201,
            'txdate': '2026-12-03 10:00',
            'txname': '消费',
            'mername': '校园超市',
          },
          {'txamt': 5200, 'txdate': '20261201110823', 'txname': '充值'},
          {'txamt': 0, 'txdate': '2026-12-03', 'txname': '无金额'},
          {'txamt': -1, 'txdate': '2026/12/7', 'mername': '学生食堂'},
        ],
      },
      0,
      viaWiki: false,
    );
    final api = CardBills.parse(
      {
        'pageNo': 0,
        'pageSize': 20,
        'totalPages': 1,
        'list': [
          {
            'amount': '-12.0100',
            'unit': '元',
            'txdate': '2026-12-27T12:08:15',
            'txname': '消费',
            'mername': '学生食堂',
          },
          {
            'amount': '+0.1',
            'unit': '元',
            'txdate': '2026-12-19 07:18:05.000',
            'txname': '补助',
          },
        ],
      },
      0,
      viaWiki: true,
    );
    final report = SpendingReport([
      for (final e in [...school.items, ...api.items, row, row])
        ReportEntry.parse(e, month),
    ]);
    final side = report.expense;
    expect(report.income.total, 5210);
    expect(report.income.entries.first.timestamp, '2026-12-01 11:08');
    expect(report.income.merchants.single.name, '未知商户');
    expect(reportAmount(side.total), '24.05');
    expect(side.entries, hasLength(5));
    expect(side.entries.first.timestamp, '2026-12-27 12:08');
    expect(side.entries[2].timestamp, '2026-12-07');
    expect(side.types, [(name: '消费', fen: 2404), (name: '未分类', fen: 1)]);
    expect(side.merchants.first, (name: '学生食堂', fen: 1204));
    final trend = side.trend(month);
    expect(trend, hasLength(27));
    expect(trend.first, (label: '12/1', fen: 0));
    expect(trend[2], (label: '12/3', fen: 1203));
    expect(trend.last, (label: '12/27', fen: 1201));
    expect(trend.fold<int>(0, (a, b) => a + b.fen), side.total);
  });

  test('年报按自然月、较长自定义范围按月或七天汇总，保留最后不足一周', () {
    final year = ReportRange.at(ReportPeriod.year, now, now);
    final e = ReportEntry.parse(row, year);
    final spend = SpendingReport([e]).expense;
    expect(spend.trend(year), hasLength(12));
    expect(spend.trend(year).last, (label: '12月', fen: 1));
    final weekly = spend.trend(
      ReportRange.custom(DateTime(2026, 11, 1), DateTime(2026, 12, 3)),
    );
    expect(weekly, hasLength(5));
    expect(weekly.last, (label: '11/29–12/3', fen: 1));
    final months = spend.trend(
      ReportRange.custom(DateTime(2026, 11, 1), DateTime(2027, 3, 1)),
    );
    expect(months.map((e) => e.label), [
      '2026/11',
      '2026/12',
      '2027/1',
      '2027/2',
      '2027/3',
    ]);
    expect(months[1].fen, 1);
  });

  test('拒绝不完整日期、非法时间、越界日期和非整分金额，避免静默算错', () {
    for (final date in [
      '',
      '2026-12-32',
      '2026-11-30',
      '2026-12-28',
      '2026-12-04 25:00',
      '2026-12-04 18:62',
    ]) {
      expect(
        () => ReportEntry.parse(CardTransaction('交易', date, '5'), month),
        failure,
      );
    }
    for (final money in [
      null,
      '1.001',
      '1.0001',
      ' ',
      'NaN',
      '1e2',
      '999999999999999999',
    ]) {
      expect(
        () => ReportEntry.parse(CardTransaction('交易', row.date, money), month),
        failure,
      );
    }
    final huge = ReportEntry.parse(
      CardTransaction('交易', row.date, '90071992547409.91'),
      month,
    );
    expect(() => SpendingReport([huge, huge]), failure);
  });

  test('只读全部类型逐页查询，完整结果复用，刷新失败保留旧快照，清空后不复用', () async {
    final book = ReportBook();
    final called = <int>[];
    final progress = <(int, int?)>[];
    Future<CardBills> load(
      DateTime from,
      DateTime to,
      CardBillType type,
      int page,
    ) async {
      expect((from, to), month.dates);
      expect(type, CardBillType.all);
      called.add(page);
      return CardBills([row], page, 3);
    }

    Future<SpendingReport?> read(BillQuery query, {bool refresh = false}) =>
        book.load(
          query,
          month,
          active: () => true,
          progress: (a, b) => progress.add((a, b)),
          refresh: refresh,
        );
    final done = await read(load);
    expect(done!.expense.total, 3);
    expect(await read(load), same(done));
    expect(called, [0, 1, 2]);
    expect(progress, [(1, null), (2, 3), (3, 3)]);
    await expectLater(
      read(
        (a, b, c, i) async => CardBills([row], i, i == 0 ? 2 : 3),
        refresh: true,
      ),
      failure,
    );
    expect(book[month], same(done));
    book.clear();
    expect(book[month], isNull);
    await expectLater(
      read((a, b, c, i) async => CardBills([row], i, 1002)),
      failure,
    );
    await expectLater(read((a, b, c, i) async => CardBills([], i, 2)), failure);
    await expectLater(
      read((a, b, c, i) async => CardBills([row], i + 1, 2)),
      failure,
    );
    expect(book[month], isNull);
    final empty = await read((a, b, c, i) async => const CardBills([], 0, 0));
    expect(empty!.income.total, 0);
    expect(empty.expense.entries, isEmpty);
  });

  test('完整月报裁出整周，首尾按自然日取数，不拼接跨月数据，刷新后更新缓存', () async {
    final book = ReportBook();
    final week = ReportRange.at(ReportPeriod.week, now, now);
    var reads = 0;
    Future<SpendingReport?> read(
      ReportRange range, {
      bool refresh = false,
    }) => book.load(
      (a, b, type, page) async {
        reads++;
        return CardBills(
          refresh
              ? []
              : [
                  row,
                  const CardTransaction('打印', '2026-12-20 23:59:59', '-12.00'),
                  const CardTransaction('早餐', '2026-12-21 00:00:00', '-4.00'),
                  const CardTransaction('早餐', '2026-12-21 00:00:00', '-4.00'),
                  const CardTransaction('充值', '2026-12-27 23:59:59', '20.00'),
                ],
          0,
          1,
        );
      },
      range,
      active: () => true,
      progress: (_, _) {},
      refresh: refresh,
    );
    final full = await read(month);
    final current = await read(week);
    expect(current!.expense.total, 800);
    expect(current.income.total, 2000);
    expect(reads, 1);
    expect(book[month], same(full));
    expect(book[week], same(current));
    expect(
      book.reuse(ReportRange.at(ReportPeriod.week, DateTime(2026, 12, 1), now)),
      isNull,
    );
    await read(month, refresh: true);
    expect((await read(week))!.expense.total, 0);
    expect(reads, 2);
    await read(week, refresh: true);
    expect(book[month], isNull);
    expect(book[week], isNotNull);
    book.clear();
    expect(book.reuse(week), isNull);
  });

  test('退出或切换账号后停止翻页，迟到结果不写入缓存', () async {
    final book = ReportBook(), pending = Completer<CardBills>();
    var active = true, requests = 0;
    final future = book.load(
      (a, b, c, i) {
        requests++;
        return pending.future;
      },
      month,
      active: () => active,
      progress: (a, b) {},
    );
    active = false;
    pending.complete(const CardBills([row], 0, 8));
    expect(await future, isNull);
    expect(book[month], isNull);
    expect(requests, 1);
  });
}
