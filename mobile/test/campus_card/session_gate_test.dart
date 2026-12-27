import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/archive_motion.dart';
import 'package:wust_wiki/campus_card/client.dart';
import 'package:wust_wiki/campus_card/page.dart';
import 'package:wust_wiki/navigation_catalog.dart';
import 'package:wust_wiki/tab_deck.dart';
import 'package:wust_wiki/wiki_motion.dart';

import 'client_test.dart' show expired, FakeWire;
import 'example.dart';
import 'meter_fixture.dart';

void main() {
  const account = '0000123456';
  const key = 'campus-card:password:$account';
  final pin = find.byKey(const ValueKey('card-pin-field'), skipOffstage: false);
  Future<void> noForm(WidgetTester t, {int frames = 44}) async {
    for (var i = 0; i < frames; i++) {
      await t.pump(const Duration(milliseconds: 16));
      expect(pin, findsNothing, reason: '第 $i 帧创建了密码框');
      expect(find.text('登录并查询', skipOffstage: false), findsNothing);
    }
  }

  for (final wallet in [false, true]) {
    final name = wallet ? '钱包' : '一卡通';
    testWidgets('$name 打开与重开不挂载密码表单，查询慢时只显示进度', (t) async {
      final card = ExampleCard();
      addTearDown(card.school.dispose);
      final profile = Completer<void>();
      card.override = (path, _) async {
        if (path == 'user/info') await profile.future;
        return null;
      };
      await t.pumpWidget(card.page(wallet: wallet));
      await noForm(t);
      expect(card.calls, ['user/info']);
      profile.complete();
      await noForm(t);
      await t.pumpAndSettle();
      expect(find.text('86.50 元'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(card.page(wallet: wallet));
      await noForm(t);
      expect(find.text('86.50 元'), findsOneWidget);
      expect(card.calls.where((e) => e.startsWith('auth/')), isEmpty);
      expect(card.memory.reads, isNot(contains(key)));
    });

    testWidgets('$name 会话过期时等待已记住的密码续期，不能先露出输入框', (t) async {
      final card = ExampleCard();
      addTearDown(card.school.dispose);
      card.memory.saved[key] = '012345';
      final code = Completer<String>();
      card.memory.recognizing = () => code.future;
      var expiredOnce = true;
      card.override = (path, _) async {
        if (path == 'user/info' && expiredOnce) {
          expiredOnce = false;
          return expired();
        }
        if (path == 'auth/updateToken') return expired();
        return null;
      };
      await t.pumpWidget(card.page(wallet: wallet));
      await noForm(t);
      expect(card.calls, contains('auth/updateToken'));
      expect(card.memory.reads.where((k) => k == key), hasLength(1));
      code.complete('ab23');
      await noForm(t);
      await t.pumpAndSettle();
      expect(find.text('86.50 元'), findsOneWidget);
      expect(card.calls.where((p) => p == 'auth/host/pcauth'), hasLength(1));
    });
  }
  testWidgets('底栏拖到钱包、确认、等待余额和双表时只进场一次，重返不重新登录', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final card = ExampleCard();
    addTearDown(card.school.dispose);
    final afterLogin = Completer<void>(), meters = Completer<void>();
    final dorm = DormFixture();
    card.override = (path, body) async {
      if (path == 'user/info') await afterLogin.future;
      if (path == 'utilities/config') await meters.future;
      return dorm.answer(path, body);
    };
    final selected = ValueNotifier(WikiTab.home);
    addTearDown(selected.dispose);
    final deck = GlobalKey<WikiTabDeckState>();
    await t.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder(
          valueListenable: selected,
          builder: (context, tab, _) => WikiTabDeck(
            key: deck,
            selected: tab,
            page: (page) => page == WikiTab.wallet
                ? CampusCardQueryPage(
                    store: card.school,
                    wallet: true,
                    active: page == tab,
                    clientFactory: (account, stage) => CampusCardClient(
                      account: account,
                      platform: card.memory,
                      onStage: stage,
                      wire: FakeWire(card.answer),
                    ),
                  )
                : const Scaffold(body: Text('首页')),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    deck.currentState!.scrub(.75);
    await t.pump();
    expect(find.byType(WikiSkeleton), findsNothing);
    expect(pin, findsNothing);
    expect(card.school.reads, 0);
    expect(card.calls, isEmpty);
    final header = t.element(find.text('钱包'));
    selected.value = WikiTab.wallet;
    await t.pump();
    await t.pump(const Duration(milliseconds: 130));
    expect(t.element(find.text('钱包')), same(header));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byTooltip('退出一卡通'), findsNothing);
    expect(pin, findsNothing);
    afterLogin.complete();
    await t.pump();
    await t.pump();
    await noForm(t, frames: 36);
    expect(find.byType(WikiSlidingPanes), findsNothing);
    final money = find.text('86.50 元');
    final element = t.element(money);
    double progress() => t
        .renderObject<ArchiveRevealRender>(
          find.ancestor(of: money, matching: find.byType(ArchiveReveal)).first,
        )
        .progress;
    expect(progress(), 1);
    meters.complete();
    for (var i = 0; i < 32; i++) {
      await t.pump(const Duration(milliseconds: 16));
      expect(t.element(money), same(element));
      expect(progress(), 1, reason: '第 $i 帧余额文字又被擦除');
    }
    await t.pumpAndSettle();
    expect(dorm.reads, hasLength(2));
    expect(find.text('空调'), findsOneWidget);
    selected.value = WikiTab.home;
    await t.pumpAndSettle();
    selected.value = WikiTab.wallet;
    await t.pumpAndSettle();
    expect(t.element(money), same(element));
    expect(card.calls.where((p) => p == 'user/info'), hasLength(1));
    expect(dorm.reads, hasLength(2));
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('已打开钱包刷新时会话失效，静默续期保留原卡片和遮罩', (t) async {
    final card = ExampleCard();
    addTearDown(card.school.dispose);
    card.memory.saved[key] = '012345';
    await t.pumpWidget(card.page(wallet: true));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('隐藏金额'));
    await t.pumpAndSettle();
    final original = t.element(find.text('一卡通余额'));
    var expire = true;
    final code = Completer<String>();
    card.memory.recognizing = () => code.future;
    card.override = (path, _) async {
      if (path == 'user/info' && expire) {
        expire = false;
        return expired();
      }
      if (path == 'auth/updateToken') return expired();
      return null;
    };
    await t.tap(find.byTooltip('刷新钱包'));
    await noForm(t);
    expect(t.element(find.text('一卡通余额')), same(original));
    expect(find.textContaining('86.50'), findsNothing);
    code.complete('ab23');
    await noForm(t);
    await t.pumpAndSettle();
    expect(t.element(find.text('一卡通余额')), same(original));
    expect(find.byTooltip('显示金额'), findsOneWidget);
    expect(find.textContaining('86.50'), findsNothing);
  });
  testWidgets('会话缺失或损坏时可以恢复本账号已记住的密码，退出后不再恢复', (t) async {
    final card = ExampleCard(signedIn: false);
    addTearDown(card.school.dispose);
    card.memory.saved[key] = '012345';
    card.memory.saved['campus-card:session:$account'] = 'invalid';
    await t.pumpWidget(card.page());
    await noForm(t);
    await t.pumpAndSettle();
    expect(find.text('86.50 元'), findsOneWidget);
    await t.tap(find.byTooltip('退出一卡通'));
    await t.pumpAndSettle();
    expect(pin, findsOneWidget);
    expect(card.memory.saved[key], isNull);
    expect(card.calls.where((p) => p == 'auth/host/pcauth'), hasLength(1));
  });
  testWidgets('学校拒绝后只显示一次手动登录入口，重开不重复提交', (t) async {
    final card = ExampleCard(signedIn: false);
    addTearDown(card.school.dispose);
    card.memory.saved[key] = '012345';
    card.override = (path, _) async => path == 'auth/host/pcauth'
        ? {'success': false, 'message': '密码错误'}
        : null;
    await t.pumpWidget(card.page());
    await t.pumpAndSettle();
    expect(pin, findsOneWidget);
    expect(find.textContaining('一卡通密码被拒绝'), findsOneWidget);
    expect(card.memory.saved[key], isNull);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(card.page());
    await t.pumpAndSettle();
    expect(pin, findsOneWidget);
    expect(card.calls.where((p) => p == 'auth/host/pcauth'), hasLength(1));
  });
  testWidgets('未记住、失败达上限或已拒绝的密码均不可自动登录', (t) async {
    for (final reason in ['off', 'exhausted', 'rejected']) {
      final card = ExampleCard(signedIn: false);
      addTearDown(card.school.dispose);
      card.memory.saved[key] = '012345';
      if (reason == 'off') {
        card.memory.saved['campus-card:remember:$account'] = 'off';
      } else {
        card.memory.saved['campus-card:blocked:$account'] = jsonEncode({
          if (reason == 'exhausted') 'failures': 5,
          if (reason == 'rejected') 'rejected': 'sample',
        });
      }
      await t.pumpWidget(card.page());
      await t.pumpAndSettle();
      expect(pin, findsOneWidget);
      expect(card.calls, isEmpty);
      expect(card.memory.reads, isNot(contains(key)));
      await t.pumpWidget(const SizedBox());
    }
  });
  testWidgets('钱包及一卡通只显示单行楼栋与房号，长按可查完整路径', (t) async {
    final card = ExampleCard()..override = DormFixture().answer;
    addTearDown(card.school.dispose);
    t.view.physicalSize = const Size(320, 790);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    const full = '示例校区 / 示例学生公寓 / 3层 / 301房间';
    final address = find.byKey(const ValueKey('meter-address'));
    for (final wallet in [true, false]) {
      await t.pumpWidget(card.page(wallet: wallet));
      await t.pumpAndSettle();
      await t.ensureVisible(address);
      await t.pumpAndSettle();
      final line = t.widget<Text>(address);
      expect(line.data, '示例公寓 · 301室');
      expect(line.maxLines, 1);
      expect(line.softWrap, isFalse);
      expect(line.semanticsLabel, full);
      expect(find.text(full), findsNothing);
      await t.longPress(address);
      await t.pumpAndSettle();
      expect(find.text(full, findRichText: true), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    }
  });
}
