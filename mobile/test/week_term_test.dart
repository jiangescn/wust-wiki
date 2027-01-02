import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/academic/schedule_terms.dart';
import 'package:wust_wiki/timetable/term_browser.dart';
import 'package:wust_wiki/week.dart';
import 'package:wust_wiki/wiki_popup_menu.dart';
import 'package:wust_wiki/wiki_style.dart';

const current = '2026-2027-1', past = '2025-2026-2', older = '2025-2026-1';
Json schedule(String id) => {
  'schoolYear': id.substring(0, 9),
  'semester': int.parse(id[10]),
  'schoolTerms': [older, past, current],
  'lessons': [
    {
      'name': id == current ? '数学' : '物理',
      'day': 1,
      'weeks': '1-20',
      'sections': '1-2',
    },
  ],
};

class _Store extends AcademicStore {
  _Store() {
    initialized = true;
    token = 'local';
    acceptCache(schedule(current), 0);
  }
  int account = 0;
  @override
  int get accountRevision => account;
  final requests = <String>[];
  final replies = <Completer<Json>>[];
  @override
  Future<Json> academicResult(String resource, {String? scheduleTerm}) {
    expect(resource, 'schedule');
    requests.add(scheduleTerm!);
    replies.add(Completer<Json>());
    return replies.last.future;
  }
}

void main() {
  test('只允许学校下发的有效学期，兼容本地教务选项', () {
    expect(
      availableScheduleTerms({
        'controls': [
          {
            'key': 'termID',
            'options': [
              {'value': current},
              {'value': current},
              {'value': '2025-2027-1'},
              {'value': '2025-2026-3'},
            ],
          },
        ],
      }),
      {current},
    );
  });
  test('切换时仅接收最后一次请求，缓存命中后静默刷新，换号丢弃旧响应', () async {
    final store = _Store();
    final browser = TermBrowser()..bind(store);
    final original = store.schedule;
    await browser.load(store, '2020-2021-1');
    expect(store.requests, isEmpty);
    final first = browser.load(store, older);
    final second = browser.load(store, past);
    expect(browser.snapshot, isNull);
    store.replies.last.complete(schedule(past));
    await second;
    final cached = browser.snapshot;
    store.replies.first.complete(schedule(older));
    await first;
    expect(browser.selected, past);
    browser.reset();
    final third = browser.load(store, past);
    expect(browser.snapshot, same(cached));
    store.replies.last.completeError(const FormatException('离线'));
    await expectLater(third, throwsFormatException);
    expect(browser.snapshot, same(cached));
    final fourth = browser.load(store, older);
    store.account++;
    browser.bind(store);
    store.replies.last.complete(schedule(older));
    await fourth;
    expect(browser.snapshot, isNull);
    expect(store.schedule, same(original));
    final fifth = browser.load(store, past);
    expect(browser.snapshot, isNull);
    store.replies.last.complete(schedule(current));
    await expectLater(fifth, throwsFormatException);
    expect(browser.pending, isNull);
    expect(browser.browsing, isFalse);
  });
  for (final look in WikiLook.values) {
    testWidgets('课表菜单切换学期，副标题切回，首页仍用本学期 $look', (t) async {
      final store = _Store();
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(360, 780);
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          builder: (_, child) => WikiStyle(
            look: look,
            child: WikiPopupHost(child: child!),
          ),
          home: Scaffold(body: WeekPage(store)),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(Finder finder) async {
        await t.tap(finder);
        await t.pumpAndSettle();
      }

      await tap(find.byTooltip('课表设置'));
      await tap(find.text('切换学期'));
      await t.tap(find.text('2025-2026 · 第2学期').last);
      await t.pump();
      for (int i = 0; i < 30 && store.requests.isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(store.requests, [past]);
      expect(find.textContaining('2026-2027 · 第1学期'), findsWidgets);
      store.replies.single.complete(schedule(past));
      await t.pumpAndSettle();
      expect(find.textContaining('2025-2026 · 第2学期'), findsWidgets);
      expect(find.text('物理'), findsWidgets);
      expect(scheduleTermOf(store.schedule!), current);
      await tap(find.byTooltip('选择学期'));
      await tap(find.text('2026-2027 · 第1学期').last);
      expect(find.textContaining('2026-2027 · 第1学期'), findsWidgets);
      expect(find.text('数学'), findsWidgets);
      expect(store.requests, [past]);
    });
  }
}
