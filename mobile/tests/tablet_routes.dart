// Run inside the real dashboard so that route transitions, themes and
// back navigation use the same inherited state as the installed app.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/course_grade_stats_page.dart';
import 'package:wust_wiki/foundation_service_page.dart';
import 'package:wust_wiki/laundry_follow.dart';
import 'package:wust_wiki/local_academic.dart';
import 'package:wust_wiki/main.dart';
import 'package:wust_wiki/native_pages.dart';
import 'package:wust_wiki/school_key_page.dart';
import 'package:wust_wiki/wiki_settings.dart';

import '../test/tablet_examples.dart';

Future<void> renderTabletRoutes(
  WidgetTester t,
  Future<void> Function(String) capture,
  Future<void> Function(String) tap,
  Future<void> Function(String) pressKey,
) async {
  final store = TabletSampleStore();
  addTearDown(store.dispose);
  final navigator = t.state<NavigatorState>(find.byType(Navigator).first);
  Future<void> back() async {
    navigator.pop();
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  Future<void> push(Widget page) async {
    unawaited(navigator.push<void>(MaterialPageRoute(builder: (_) => page)));
    await t.pumpAndSettle();
  }

  Future<void> open(String path, String title) async {
    unawaited(
      openNative(
        t.element(find.byType(Dashboard)),
        store,
        path,
        title,
        selectTab: (_) {},
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  Future<void> snap(String name) async {
    await capture(name);
    expect(find.text('重试查询'), findsNothing, reason: name);
    expect(find.text('服务没有返回可识别的内容。'), findsNothing, reason: name);
  }

  await tap('课表');
  await t.tap(find.byTooltip('课表设置'));
  await snap('week-menu');
  await tap('课表样式');
  await tap('晴海');
  await snap('course-style');
  // Short landscape keeps the sample strip in the same scroll view as
  // the palettes. Bring it back after selecting a palette lower down.
  if (find.byKey(const ValueKey('course-sample-0')).evaluate().isEmpty) {
    await t.drag(find.byType(ListView).first, const Offset(0, 600));
    await t.pumpAndSettle();
  }
  await pressKey('course-sample-0');
  await pressKey('course-swatch-3');
  await snap('course-edit');
  await back();
  await back();
  await t.tap(find.text('高等数学').hitTestable().first);
  await snap('course-detail');
  await back();
  await t.tap(find.byTooltip('添加课程'));
  await snap('course-add');
  await tap('上课周次');
  await snap('course-weeks');
  await back();
  await back();
  await t.tap(find.byTooltip('选择教学周'));
  await snap('weeks');
  await tap('首页');
  await t.tap(find.byTooltip('编辑首页'));
  await t.pumpAndSettle();
  await pressKey('edit-schedule');
  await pressKey('clock-picker');
  await snap('clocks');
  await back();
  await back();
  final examEdit = find.byKey(const ValueKey('edit-exams'));
  if (examEdit.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      examEdit,
      140,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('home-scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await t.pumpAndSettle();
  }
  await pressKey('edit-exams');
  await snap('exam-options');
  await tap('手动选择');
  await snap('exam-selection');
  await back();
  await tap('完成');

  await push(
    WikiSettingsPage(t.widget<Dashboard>(find.byType(Dashboard)).appearance!),
  );
  await snap('standalone-settings');
  await back();
  await push(LocalAcademicLogin(store, onLegacy: () {}));
  await snap('login');
  await back();
  await push(SchoolKeyPage(store));
  await snap('passkey');
  await back();

  await push(CourseGradeStatsPage(store: store, service: SampleStatistics()));
  await t.enterText(find.byType(TextField).last, '示例教师');
  await tap('查找课程');
  if (find.text('大学物理').evaluate().isEmpty) {
    await t.scrollUntilVisible(
      find.text('大学物理'),
      160,
      scrollable: find
          .descendant(
            of: find.byType(CourseGradeStatsPage),
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          )
          .first,
    );
    await t.pumpAndSettle();
  }
  await snap('average');
  expect(find.text('大学物理'), findsWidgets);
  await tap('我的课程');
  await snap('my-average');
  expect(find.text('课表学期'), findsOneWidget);
  await back();

  for (final (name, path, title) in [
    ('grades', '/study/grades', '成绩查询'),
    ('gpa', '/tools/gpa', '绩点计算'),
    ('countdown', '/tools/countdown', '考试倒计时'),
    ('times', '/tools/times', '上课时间'),
    ('dorm', '/tools/dorm', '查宿舍'),
    ('navigation', '/navigation', '武科大导航'),
    ('contest', '/tools/contests', '竞赛查询'),
    ('plan', '/study/status', '培养方案'),
    ('student', '/study/student', '学籍信息'),
    ('credits', '/study/credits', '主修进度'),
    ('second-class', '/services/second-class', '第二课堂'),
    ('notices', '/services/notices', '学校通知'),
    ('library', '/services/library', '图书馆'),
    ('shuttle', '/services/shuttle', '校车'),
    ('raw-schedule', '/services/captures', '原始课表'),
  ]) {
    await open(path, title);
    await snap(name);
    switch (name) {
      case 'grades':
        await tap('大学物理');
        await snap('grade-detail');
      case 'gpa':
        await tap('从零开始计算');
        await t.enterText(find.byType(TextFormField).first, '3');
        await t.enterText(find.byType(TextFormField).last, '3.7');
        await tap('添加课程');
        await snap('manual-gpa');
        await back();
      case 'countdown':
        const past = '已开考 2 门';
        if (find.text(past).evaluate().isEmpty) {
          await t.scrollUntilVisible(
            find.text(past),
            240,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await tap(past);
        await snap('past-exams');
        await tap(past);
        await t.tap(find.byTooltip('添加倒计时'));
        await snap('countdown-edit');
        await back();
      case 'contest':
        await t.tap(find.byType(ListTile).hitTestable().first);
        await snap('contest-entry');
        await back();
      case 'credits':
        for (final (label, detail) in [
          ('课程统计', 'credit-stats'),
          ('毕业学分完成情况', 'credit-graduation'),
          ('通识选修类别', 'credit-electives'),
          ('培养方案课程明细', 'credit-courses'),
        ]) {
          await tap(label);
          await snap(detail);
          await back();
        }
      case 'plan':
        await tap('方案正文');
        await snap('plan-prose');
        await tap('附表 1');
        await snap('plan-appendix');
        await back();
        await tap('所有培养方案');
        await snap('all-plans');
        await t.tap(find.byType(ExpansionTile).hitTestable().first);
        await snap('plan-expanded');
        await back();
      case 'library':
        await tap('即将到期 1');
        await snap('books-due');
      case 'notices':
        await tap('示例 · 图书馆开放时间调整');
        await snap('notice-detail');
        await back();
    }
    await back();
  }
  for (final (id, title) in [
    ('library-profile', '账户资料'),
    ('library-loans', '当前借阅'),
    ('library-fines', '欠费明细'),
    ('library-booklist', '我的书单'),
    ('library-booklist-books', '书单详情'),
    ('library-requests', '我的请求'),
    ('library-search', '图书检索'),
    ('laundry-shops', '洗衣点'),
    ('laundry-devices', '空闲洗衣机'),
    ('laundry-orders', '我的洗衣'),
    ('laundry-order', '洗衣订单详情'),
  ]) {
    await push(FoundationServicePage(store: store, resource: id, title: title));
    await snap(id);
    await back();
  }
  await store.addLaundryFollow(
    LaundryFollow(shopId: 'sample', shopName: '示例洗衣点', filter: '南4-'),
  );
  await open('/services/laundry', '洗衣机');
  await snap('laundry');
  await back();
  await t.pumpWidget(const SizedBox.shrink());
}
