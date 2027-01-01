import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/campus_card/access.dart';
import 'package:wust_wiki/campus_card/connection.dart';
import 'package:wust_wiki/campus_card/details.dart';
import 'package:wust_wiki/campus_card/models.dart';
import 'package:wust_wiki/campus_card/operation.dart';
import 'package:wust_wiki/campus_card/report.dart';
import 'package:wust_wiki/campus_card/report_controller.dart';
import 'package:wust_wiki/campus_card/transactions.dart';

class _Card extends Fake implements CardAccess {
  final pending = Completer<CardBills>();
  final reads = <(DateTime, DateTime, int)>[];
  bool closed = false;

  @override
  bool get authenticated => !closed;
  @override
  void close() => closed = true;
  @override
  Future<CardBills> bills(
    DateTime from,
    DateTime to,
    CardBillType type,
    int page,
  ) {
    reads.add((from, to, page));
    if (reads.length == 1) return pending.future;
    return Future.value(const CardBills([], 0, 0));
  }
}

void main() {
  final now = DateTime(2026, 12, 27);
  final month = ReportRange.at(ReportPeriod.month, now, now);
  final week = ReportRange.at(ReportPeriod.week, now, now);
  const row = CardTransaction('食堂', '2026-12-22 12:30:00', '-1.00');
  const first = CardBills([row], 0, 2);

  test('月报第一页等待时切到周报，旧分页停止且只交付最新选择', () async {
    final reports = CardReportController(now: () => now);
    final card = _Card();
    final op = CardOperation(card, () => true, (_) {});
    final task = reports.load(op, onBoard: () => true, changed: () {});
    expect(reports.select(week), ReportRequest.fetch);
    expect(reports.select(week), ReportRequest.unchanged);
    card.pending.complete(first);
    await task;
    expect(card.reads, [
      (month.start, month.end, 0),
      (week.start, week.end, 0),
    ]);
    expect(reports.book[month], isNull);
    expect(reports.book[week], isNotNull);
  });

  test('账号退出后到达的账单不能写回，后续月份也不继续请求', () async {
    final reports = CardReportController(now: () => now);
    final card = _Card();
    var current = true;
    final task = reports.load(
      CardOperation(card, () => current, (_) {}),
      onBoard: () => true,
      changed: () => fail('旧账单不应触发更新'),
    );
    current = false;
    reports.reset();
    card.pending.complete(first);
    await task;
    expect(card.reads, hasLength(1));
    expect(reports.book[month], isNull);
  });

  test('报表对比时部分失败不会清空本期，学校登录失效交回页面处理', () async {
    final reports = CardReportController(now: () => now);
    Future<void> compare(_Card card) async {
      reports.select(month, compare: true);
      await reports.load(
        CardOperation(card, () => true, (_) {}),
        onBoard: () => true,
        changed: () {},
      );
    }

    final card = _Card();
    card.pending.complete(const CardBills([], 0, 0));
    await reports.load(
      CardOperation(card, () => true, (_) {}),
      onBoard: () => true,
      changed: () {},
    );
    final previous = reports.book[month];
    expect(previous, isNotNull);
    final failed = _Card();
    final task = compare(failed);
    failed.pending.completeError(const CardFailure('offline', '断网'));
    await task;
    expect(reports.compareError, '断网');
    expect(reports.book[month], same(previous));
    final expired = _Card();
    final retry = compare(expired);
    expired.pending.completeError(
      const CardFailure('school_login_required', '请登录'),
    );
    await expectLater(retry, throwsA(isA<CardFailure>()));
  });

  test('网站客户端在原学校会话失效后才连接成功，立即关闭且不恢复凭据', () async {
    var current = true;
    final pending = Completer<CardAccess>();
    final connection = CardConnection();
    final task = connection.connect(
      owner: (revision: 1, token: 'fixture', courseOwner: ''),
      local: false,
      identity: () => fail('不读取本机身份'),
      current: () => current,
      progress: (_) {},
      remoteFactory: (_) => pending.future,
    );
    expect(
      connection.changed((
        revision: 2,
        token: 'fixture',
        courseOwner: '',
      ), hasLocalAccess: false),
      isTrue,
    );
    current = false;
    connection.release();
    final card = _Card();
    pending.complete(card);
    expect(await task, isFalse);
    expect(card.closed, isTrue);
    expect(connection.client, isNull);
  });
}
