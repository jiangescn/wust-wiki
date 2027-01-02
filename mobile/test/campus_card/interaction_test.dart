import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;
import 'package:wust_wiki/campus_card/models.dart';
import 'package:wust_wiki/campus_card/page.dart';
import 'package:wust_wiki/wiki_select.dart';
import 'package:wust_wiki/wiki_style.dart';

import 'client_test.dart' show expired, ok;
import 'example.dart';
import 'identity_test.dart' show StudentStore;

Future<void> tapText(WidgetTester t, String label) async {
  final text = find.text(label);
  if (text.evaluate().isEmpty)
    await t.scrollUntilVisible(
      text,
      200,
      scrollable: find.byType(Scrollable).first,
    );
  await t.ensureVisible(text);
  await t.pumpAndSettle();
  await t.tap(text);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('单密码、隐藏金额、六个只读查询入口、通知详情和返回均可用', (t) async {
    final card = ExampleCard(signedIn: false);
    addTearDown(card.school.dispose);
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(card.page());
    await t.pumpAndSettle();
    expect(find.text('学号 000••••456'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(
      t.widget<glass.GlassSwitch>(find.byType(glass.GlassSwitch)).value,
      isTrue,
    );
    await tapText(t, '在本机记住密码');
    expect(
      t.widget<glass.GlassSwitch>(find.byType(glass.GlassSwitch)).value,
      isFalse,
    );
    await t.enterText(find.byType(TextField), '01924X');
    await tapText(t, '登录并查询');
    expect(
      card.memory.saved.keys.where((k) => k.contains('password')),
      isEmpty,
    );
    expect(card.calls.where((p) => p == 'auth/host/pcauth'), hasLength(1));
    expect(find.text('86.50 元'), findsOneWidget);
    expect(find.text('45.60 度'), findsOneWidget);
    await t.tap(find.byTooltip('隐藏金额'));
    await t.pumpAndSettle();
    await tapText(t, '一卡通资料');
    expect(find.text('示例同学'), findsOneWidget);
    expect(find.text('•••• 元'), findsNWidgets(3));
    expect(find.text('26.45 元'), findsNothing);
    expect(find.text('26.00 元'), findsNothing);
    await tapText(t, '一卡通资料');
    await t.tap(find.byTooltip('显示金额'));
    await t.pumpAndSettle();
    await tapText(t, '交易记录');
    expect(find.text('学生食堂 · 一楼'), findsOneWidget);
    await t.tap(find.bySubtype<WikiSelect>().first);
    await t.pumpAndSettle();
    await t.tap(find.textContaining('电子钱包').last);
    await t.pumpAndSettle();
    expect(find.text('钱包转入'), findsOneWidget);
    expect(find.text('+10.00 元'), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await tapText(t, '分类账单');
    expect(find.text('-12.50 元'), findsOneWidget);
    await tapText(t, '补助');
    expect(find.text('所选范围暂无交易记录。'), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await tapText(t, '通知公告');
    await tapText(t, '校园卡服务时间调整');
    expect(find.textContaining('private()'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) => w is SelectableText && (w.data ?? '').contains('请留意通知。'),
      ),
      findsOneWidget,
    );
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('校园卡服务时间调整'), findsOneWidget);
    expect(find.byType(SelectableText), findsNothing);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    for (final e in {
      '丢卡招领': '暂无一卡通招领记录。',
      '消费限额': '50.00 元',
      '用水服务': '校园淋浴',
    }.entries) {
      await tapText(t, e.key);
      expect(find.text(e.value), findsOneWidget);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
    }
    expect(find.textContaining('挂失'), findsNothing);
    expect(find.textContaining('改密'), findsNothing);
    expect(find.textContaining('缴费'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('手动选房可搜索、返回、取消并保留学校电表编号', (t) async {
    final card = ExampleCard();
    addTearDown(card.school.dispose);
    await t.pumpWidget(
      card.page(brightness: Brightness.dark, look: WikiLook.classic),
    );
    await t.pumpAndSettle();
    expect(card.room, '0301');
    await tapText(t, '重新选房');
    await tapText(t, '试验校区');
    await tapText(t, '上一级');
    await tapText(t, '取消选房');
    expect(card.room, '0301');
    await tapText(t, '重新选房');
    await tapText(t, '试验校区');
    await t.enterText(find.byType(TextField), '53');
    await t.pumpAndSettle();
    await tapText(t, '53 号房间');
    expect(card.room, '0053');
    expect(find.text('试验校区 / 53 号房间'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('学校电量服务关闭时余额与其他功能仍可用', (t) async {
    final card = ExampleCard()..meterEnabled = false;
    addTearDown(card.school.dispose);
    await t.pumpWidget(card.page());
    await t.pumpAndSettle();
    expect(find.text('86.50 元'), findsOneWidget);
    expect(card.calls, isNot(contains('utilities/config')));
    await tapText(t, '分类账单');
    expect(find.text('-12.50 元'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('同为本机学校身份，切换后迟到的资料不能显示或触发电量查询', (t) async {
    final pending = Completer<Object?>();
    final card = ExampleCard()
      ..override = (path, body) async =>
          path == 'user/info' ? await pending.future : null;
    addTearDown(card.school.dispose);
    await t.pumpWidget(card.page());
    await t.pump();
    await t.pump();
    expect(card.calls, contains('user/info'));
    card.school.changeOwner();
    pending.complete(ok({'user': ExampleCard.profile}));
    await t.pumpAndSettle();
    expect(find.text('86.50 元'), findsNothing);
    expect(card.calls, isNot(contains('utilities/typeList')));
    expect(find.text('重新读取学校身份'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('保存的校园卡会话已过期时直接输入密码，学籍读取只进行一次', (t) async {
    final card = ExampleCard()..override = (path, _) async => expired();
    addTearDown(card.school.dispose);
    await t.pumpWidget(card.page());
    await t.pumpAndSettle();
    expect(card.school.reads, 1);
    expect(card.calls, ['user/info', 'auth/updateToken']);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('登录并查询'), findsOneWidget);
    expect(find.text('重新读取学校身份'), findsNothing);
    expect(find.text('86.50 元'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('网页版服务未开通时先引导本机登录，不收集密码', (t) async {
    final school = StudentStore(session: 'a' * 64);
    addTearDown(school.dispose);
    await t.pumpWidget(
      MaterialApp(
        home: CampusCardQueryPage(
          store: school,
          remoteFactory: (token) async {
            expect(token, school.token);
            throw const CardFailure('disabled', '网页登录服务尚未开通。');
          },
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('使用本机学校登录'), findsOneWidget);
    expect(school.reads, 0);
  });
}
