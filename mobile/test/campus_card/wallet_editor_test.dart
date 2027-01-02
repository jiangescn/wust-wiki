import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/wiki_settings.dart';
import 'package:wust_wiki/page_effect.dart';
import 'package:wust_wiki/wiki_style.dart';

import '../home_editor_test.dart' show slide, tap, key;
import 'example.dart';
import 'meter_fixture.dart';
import 'report_fixture.dart';

void main() {
  ExampleCard prepare(WidgetTester t, {double width = 390}) {
    final card = ExampleCard()..override = DormFixture().answer;
    addTearDown(card.school.dispose);
    t.view.physicalSize = Size(width, 870);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    return card;
  }

  Future<void> edit(WidgetTester t) async {
    await tap(t, find.byTooltip('编辑钱包'));
    expect(find.text('编辑钱包'), findsOneWidget);
  }

  testWidgets('钱包进入和退出时原位挤开标题，关闭动画时立即切换', (t) async {
    final card = prepare(t);
    for (final effect in [PageEffect.turn, PageEffect.fade, PageEffect.none]) {
      await t.pumpWidget(
        card.page(
          wallet: true,
          design: WikiDesign(
            transitions: MotionPreferences(scenes: {MotionScene.cards: effect}),
          ),
        ),
      );
      await t.pumpAndSettle();
      final label = t.element(find.text('一卡通余额'));
      final title = key('wallet-title');
      final original = t.element(title);
      final left = t.getTopRight(title).dx;
      for (final action in ['编辑钱包', '取消']) {
        await t.tap(find.byTooltip(action));
        await t.pump();
        await t.pump(const Duration(milliseconds: 56));
        expect(
          find.descendant(
            of: key('wallet-editor'),
            matching: find.byType(PagePlane),
          ),
          findsNothing,
        );
        if (effect != PageEffect.none) {
          expect(t.element(title), same(original));
          expect(t.getTopRight(title).dx, greaterThan(left));
          final face = key('section-face-balance');
          final start = t.getTopLeft(key('wallet-edit-list')).dy + 4;
          expect(t.getTopLeft(face).dy - start, inExclusiveRange(0, 54));
        }
        await t.pumpAndSettle();
      }
      expect(t.element(title), same(original));
      expect(t.getTopRight(title).dx, closeTo(left, .01));
      expect(t.element(find.text('一卡通余额')), same(label));
    }
    expect(card.calls.where((p) => p == 'user/info'), hasLength(1));
  });

  test('钱包设置兼容旧版、删除和重复板块，保存无账户或房间信息', () {
    final original = WikiDesign.restore('{"seed": 123}');
    expect(original.wallet.visible, WalletPanel.values);
    expect(original.wallet.includes(WalletField.address), isTrue);
    expect(original.wallet.includes(WalletField.accounts), isFalse);
    final loaded = WikiDesign.restore(
      jsonEncode({
        'seed': 123,
        'wallet': {
          'order': ['report', 'report', 'old', false, 5],
          'hidden': ['electricity', null],
          'fields': {'ranking': false, 'address': 12},
        },
      }),
    );
    expect(loaded.wallet.visible, [WalletPanel.report, WalletPanel.balance]);
    expect(loaded.wallet.includes(WalletField.address), isTrue);
    expect(loaded.wallet.includes(WalletField.ranking), isFalse);
    expect(loaded.seed, 123);
    final restored = WikiDesign.restore(loaded.encode());
    expect(restored.wallet.order, loaded.wallet.order);
    expect(restored.wallet.excluded, loaded.wallet.excluded);
    expect(restored.wallet.hidden, loaded.wallet.hidden);
    expect(
      jsonDecode(restored.encode())['wallet'].keys,
      unorderedEquals(['order', 'hidden', 'fields']),
    );
  });

  testWidgets('右上角原位编辑，拖动与配色保存后重开保留，重置不改首页和其他配色', (t) async {
    final card = prepare(t);
    final flags = <bool>[];
    const native = MethodChannel('wiki/native');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    Map<String, dynamic> prefs = {};
    var saves = 0;
    messenger.setMockMethodCallHandler(native, (call) async {
      if (call.method == 'loadAppearance') return prefs;
      if (call.method == 'saveAppearance') {
        prefs = Map<String, dynamic>.from(call.arguments as Map);
        saves++;
        return null;
      }
      throw StateError(call.method);
    });
    addTearDown(() => messenger.setMockMethodCallHandler(native, null));
    final appearance = WikiAppearance()
      ..design = const WikiDesign(seed: 0x18714b)
          .paint(ColorZone.schedule, const AreaStyle(accent: 0xb22f42));
    addTearDown(appearance.dispose);
    await t.pumpWidget(
      card.page(
        wallet: true,
        withDock: true,
        design: appearance.design,
        onDesign: appearance.saveDesign,
        onEditing: flags.add,
      ),
    );
    await t.pumpAndSettle();
    final requests = card.calls.length;
    await edit(t);
    await slide(
      t,
      key('drag-balance'),
      t.getCenter(key('drag-report')) + const Offset(0, 28),
    );
    expect(
      t.getCenter(key('drag-electricity')).dy,
      lessThan(t.getCenter(key('drag-balance')).dy),
    );
    expect(key('wallet-field-address'), findsNothing);
    await tap(t, key('edit-electricity'));
    expect(key('meter-address'), findsOneWidget);
    await tap(t, key('wallet-field-address'));
    expect(key('meter-address'), findsNothing);
    await tap(t, key('apply-area'));
    await tap(t, key('edit-balance'));
    await tap(t, key('wallet-field-accounts'));
    expect(find.text('26.00 元'), findsOneWidget);
    expect(saves, 0);
    await tap(t, key('surface-tint'));
    await tap(t, key('apply-area'));
    expect(saves, 0);
    await tap(t, find.text('完成'));
    expect(saves, 1);
    expect(flags, [true, false]);
    expect(
      t.getTopLeft(find.text('宿舍电费')).dy,
      lessThan(t.getTopLeft(find.text('一卡通余额')).dy),
    );
    expect(key('meter-address'), findsNothing);
    expect(find.text('26.00 元'), findsOneWidget);
    expect(card.calls, hasLength(requests));
    await tap(t, find.byTooltip('隐藏金额'));
    expect(find.textContaining('26.00'), findsNothing);
    await t.pumpWidget(const SizedBox());
    final restored = WikiAppearance();
    addTearDown(restored.dispose);
    await restored.restore();
    expect(restored.design.wallet.order.first, WalletPanel.electricity);
    expect(
      restored.design.style(WalletPanel.balance.area).mode,
      SurfaceMode.tint,
    );
    expect(restored.design.wallet.includes(WalletField.address), isFalse);
    expect(restored.design.wallet.includes(WalletField.accounts), isTrue);
    final serialized = prefs['wikiDesign'] as String;
    for (final value in ['301房间', '示例校区', '0000123456', '86.50', '00AC7']) {
      expect(serialized, isNot(contains(value)));
    }
    await t.pumpWidget(
      card.page(
        wallet: true,
        design: restored.design,
        onDesign: restored.saveDesign,
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('26.00 元'), findsOneWidget);
    expect(key('meter-address'), findsNothing);
    await edit(t);
    await tap(t, find.byTooltip('恢复默认'));
    await tap(t, find.text('完成'));
    expect(restored.design.wallet.order, WalletPanel.values);
    expect(restored.design.style(WalletPanel.balance.area).empty, isTrue);
    expect(restored.design.style(ColorZone.schedule).accent, 0xb22f42);
    expect(restored.design.seed, 0x18714b);
    expect(key('meter-address'), findsOneWidget);
    expect(find.text('26.00 元'), findsNothing);
  });

  testWidgets('取消和系统返回放弃草稿，保存失败保留草稿并允许重试', (t) async {
    final card = prepare(t);
    var saves = 0;
    final flags = <bool>[];
    final finish = Completer<void>();
    await t.pumpWidget(
      card.page(
        wallet: true,
        onEditing: flags.add,
        onDesign: (next) async {
          saves++;
          if (saves == 1) throw PlatformException(code: 'save');
          await finish.future;
        },
      ),
    );
    await t.pumpAndSettle();
    await edit(t);
    await tap(t, key('toggle-electricity'));
    await tap(t, find.byTooltip('取消'));
    expect(find.text('宿舍电费'), findsOneWidget);
    await edit(t);
    await tap(t, key('toggle-report'));
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('消费看板'), findsOneWidget);
    expect(saves, 0);
    await edit(t);
    await tap(t, key('toggle-balance'));
    await tap(t, find.text('完成'));
    expect(find.text('钱包保存失败，请重试'), findsOneWidget);
    expect(find.byTooltip('显示一卡通余额'), findsOneWidget);
    await t.tap(find.text('完成'));
    await t.pump();
    await t.binding.handlePopRoute();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('编辑钱包'), findsOneWidget);
    finish.complete();
    await t.pumpAndSettle();
    expect(saves, 2);
    expect(flags, [true, false, true, false, true, false]);
    expect(find.text('一卡通余额'), findsNothing);
    expect(find.text('宿舍电费'), findsOneWidget);
  });

  testWidgets('隐藏电费和看板不请求，重新显示只补查对应板块，不影响原一卡通', (t) async {
    final card = prepare(t);
    const design = WikiDesign(
      wallet: WalletLayout(
        hidden: {WalletPanel.report, WalletPanel.electricity},
      ),
    );
    await t.pumpWidget(card.page(wallet: true, design: design));
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('刷新钱包'));
    expect(card.calls, ['user/info', 'user/info']);
    await edit(t);
    await tap(t, key('toggle-electricity'));
    await tap(t, find.text('完成'));
    expect(find.text('插座'), findsOneWidget);
    expect(find.text('空调'), findsOneWidget);
    expect(find.text('消费看板'), findsNothing);
    expect(card.calls, isNot(contains(reportApi)));
    await edit(t);
    await tap(t, key('toggle-report'));
    await tap(t, key('edit-report'));
    await tap(t, key('wallet-field-comparison'));
    await tap(t, key('apply-area'));
    await tap(t, find.text('完成'));
    expect(find.text('消费看板'), findsOneWidget);
    expect(card.calls, contains(reportApi));
    expect(card.calls.where((p) => p == 'utilities/account'), hasLength(2));
    expect(card.calls.where((p) => p == 'user/info'), hasLength(2));
    final requests = card.calls.length;
    await edit(t);
    await tap(t, key('toggle-report'));
    await tap(t, key('toggle-electricity'));
    await tap(t, key('toggle-balance'));
    await tap(t, find.text('完成'));
    expect(find.textContaining('点右上角'), findsOneWidget);
    await edit(t);
    await tap(t, find.byTooltip('恢复默认'));
    await tap(t, find.text('完成'));
    expect(card.calls, hasLength(requests));
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(card.page(design: design));
    await t.pumpAndSettle();
    expect(find.byTooltip('编辑钱包'), findsNothing);
    expect(find.text('宿舍电费'), findsOneWidget);
    expect(find.text('消费看板'), findsOneWidget);
  });

  testWidgets('看板可独立开关趋势、构成、历史和排行，隐藏对比后没有历史预取', (t) async {
    final card = prepare(t);
    await t.pumpWidget(
      card.page(
        wallet: true,
        design: const WikiDesign(
          wallet: WalletLayout(
            hidden: {WalletPanel.balance, WalletPanel.electricity},
            excluded: {
              WalletField.trend,
              WalletField.composition,
              WalletField.comparison,
              WalletField.ranking,
            },
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('支出合计'), findsOneWidget);
    expect(key('report-total'), findsOneWidget);
    expect(key('report-trend'), findsNothing);
    expect(key('report-ring'), findsNothing);
    expect(find.text('单笔支出排行'), findsNothing);
    expect(find.text('月支出对比'), findsNothing);
    final requests = card.calls.length;
    await edit(t);
    await tap(t, key('edit-report'));
    await tap(t, key('wallet-field-ranking'));
    expect(find.text('单笔支出排行'), findsOneWidget);
    await tap(t, key('apply-area'));
    await tap(t, find.text('完成'));
    expect(find.text('单笔支出排行'), findsOneWidget);
    expect(card.calls, hasLength(requests));
    expect(find.text('月支出对比'), findsNothing);
    expect(card.calls.where((e) => e.startsWith('utilities/')), isEmpty);
  });

  testWidgets('宽屏只并排相邻的电费和余额，消费看板夹在中间保持所选顺序', (t) async {
    final card = prepare(t, width: 1024);
    await t.pumpWidget(
      card.page(
        wallet: true,
        design: const WikiDesign(
          wallet: WalletLayout(
            order: [
              WalletPanel.electricity,
              WalletPanel.balance,
              WalletPanel.report,
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    Offset position(String label) => t.getCenter(find.text(label));
    expect(position('宿舍电费').dx, lessThan(position('一卡通余额').dx));
    expect((position('宿舍电费').dy - position('一卡通余额').dy).abs(), lessThan(32));
    await t.pumpWidget(
      card.page(
        wallet: true,
        design: const WikiDesign(
          wallet: WalletLayout(
            order: [
              WalletPanel.balance,
              WalletPanel.report,
              WalletPanel.electricity,
            ],
            excluded: {
              WalletField.trend,
              WalletField.composition,
              WalletField.comparison,
              WalletField.ranking,
            },
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(position('消费看板').dy, greaterThan(position('一卡通余额').dy));
    expect(position('消费看板').dy, lessThan(position('宿舍电费').dy));
  });

  testWidgets('电费查询期间隐藏板块，不继续查第二块表，重新显示后补齐', (t) async {
    final card = prepare(t);
    final dorm = DormFixture();
    final first = Completer<void>();
    card.override = (path, body) async {
      if (path == 'utilities/account') await first.future;
      return dorm.answer(path, body);
    };
    await t.pumpWidget(card.page(wallet: true));
    await t.pump(const Duration(milliseconds: 550));
    await t.pump(const Duration(milliseconds: 800));
    expect(card.calls.last, 'utilities/account');
    await t.tap(find.byTooltip('编辑钱包'));
    // The underlying query is intentionally pending.
    await t.pump();
    await t.pump(const Duration(milliseconds: 900));
    await t.tap(key('toggle-electricity'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 700));
    await t.tap(find.text('完成'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 900));
    first.complete();
    await t.pumpAndSettle();
    expect(dorm.reads, hasLength(1));
    expect(find.text('宿舍电费'), findsNothing);
    await edit(t);
    await tap(t, key('toggle-electricity'));
    await tap(t, find.text('完成'));
    expect(dorm.reads, hasLength(3));
    expect(find.text('空调'), findsOneWidget);
  });

  testWidgets('可在未登录时编辑钱包，不触发密码提交或账户查询', (t) async {
    final card = ExampleCard(signedIn: false);
    addTearDown(card.school.dispose);
    await t.pumpWidget(card.page(wallet: true));
    await t.pumpAndSettle();
    await edit(t);
    await tap(t, key('toggle-report'));
    await tap(t, find.text('完成'));
    expect(key('card-pin-field'), findsOneWidget);
    expect(card.calls, isEmpty);
  });
}
