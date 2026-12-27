import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/campus_card/access.dart';
import 'package:wust_wiki/campus_card/client.dart';
import 'package:wust_wiki/campus_card/models.dart';

import 'client_test.dart' show FakeWire, MemoryPlatform, basic;
import 'example.dart';

void main() {
  test('六位、前导零和 X 归一，校验失败不发请求，相同密码不能用 X 重试', () async {
    expect(cardLoginPassword('01234x'), '012340');
    expect(cardLoginPassword('12045X'), '120450');
    final platform = MemoryPlatform();
    final wire = FakeWire(
      (path, _, _) async => path == 'auth/host/pcauth'
          ? {'success': false, 'message': '密码错误'}
          : basic(path),
    );
    final client = CampusCardClient(
      account: 'sample',
      platform: platform,
      wire: wire,
    );
    addTearDown(client.close);
    for (final invalid in [
      '',
      '12345',
      '1234567',
      ' 12345',
      '１２３４５６',
      '12345A',
    ]) {
      await expectLater(
        client.login(invalid),
        throwsA(
          isA<CardFailure>().having((e) => e.code, 'code', 'invalid_password'),
        ),
      );
    }
    expect(wire.paths, isEmpty);
    await expectLater(
      client.login('02146X'),
      throwsA(
        isA<CardFailure>().having(
          (e) => e.code,
          'code',
          'credentials_rejected',
        ),
      ),
    );
    final requests = wire.paths.length;
    await expectLater(
      client.login('021460'),
      throwsA(
        isA<CardFailure>().having((e) => e.code, 'code', 'retry_stopped'),
      ),
    );
    expect(wire.paths, hasLength(requests));
  });

  test('本机记住密码默认开启，取消后本账号重开保留选择，另一个账号互不影响', () async {
    final memory = MemoryPlatform();
    CampusCardClient client(String owner) => CampusCardClient(
      account: owner,
      platform: memory,
      wire: FakeWire((path, _, _) async => basic(path)),
    );
    final first = client('A');
    await first.restore();
    expect(first.rememberByDefault, isTrue);
    await first.login('01924X', remember: false);
    expect(memory.saved.containsKey('campus-card:password:A'), isFalse);
    await first.logout();
    final second = client('A');
    await second.restore();
    expect(second.rememberByDefault, isFalse);
    final other = client('B');
    await other.restore();
    expect(other.rememberByDefault, isTrue);
    await other.logout();
    await second.login('01924X', remember: true);
    expect(memory.saved['campus-card:password:A'], '019240');
    expect(memory.saved.containsKey('campus-card:remember:A'), isFalse);
    await second.logout();
    expect(memory.saved, isEmpty);
  });

  testWidgets('钱包密码抽屉避开系统手势条，切换身份后关闭并清空', (t) async {
    final card = ExampleCard(signedIn: false);
    addTearDown(card.school.dispose);
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(bottom: 32);
    t.view.viewPadding = const FakeViewPadding(bottom: 32);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPadding);
    addTearDown(t.view.resetViewPadding);
    await t.pumpWidget(card.page(wallet: true, withDock: true));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('card-pin-field')));
    await t.pumpAndSettle();
    final x = find.byKey(const ValueKey('card-pin-key-X'));
    expect(t.getBottomLeft(x).dy, closeTo(844 - 32, 1));
    await t.tap(x);
    await t.pumpAndSettle();
    card.school.changeOwner();
    await t.pumpAndSettle();
    expect(x, findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('重新读取学校身份'), findsOneWidget);
    expect(card.calls, isNot(contains('auth/host/pcauth')));
    expect(t.takeException(), isNull);
  });

  testWidgets('银行卡式密码格与键盘同步，只显 X，六位才可手动登录', (t) async {
    final card = ExampleCard(signedIn: false);
    addTearDown(card.school.dispose);
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(card.page());
    await t.pumpAndSettle();
    expect(find.textContaining('教务处'), findsOneWidget);
    expect(find.textContaining('身份证号后六位'), findsOneWidget);
    expect(find.textContaining('按 0 提交'), findsNothing);
    expect(find.text('验证码自动识别'), findsNothing);
    Finder key(String id) => find.byKey(ValueKey('card-pin-$id'));
    Future<void> press(String id) async {
      await t.tap(key('key-$id'));
      await t.pumpAndSettle();
    }

    final field = find.byType(TextField);
    String input() => t.widget<TextField>(field).controller!.text;
    expect(t.widget<TextField>(field).obscureText, isTrue);
    expect(t.widget<TextField>(field).keyboardType, TextInputType.none);
    await t.enterText(field, '013abc');
    await t.pumpAndSettle();
    expect(input(), isEmpty);
    await t.enterText(field, '02498x');
    await t.pumpAndSettle();
    expect(input(), '02498X');
    expect(key('mask-0'), findsOneWidget);
    expect(t.widget<Text>(key('digit-5')).data, 'X');
    expect(key('key-X'), findsNothing);
    await t.tap(field);
    await t.pumpAndSettle();
    expect(t.getBottomLeft(key('key-X')).dy, closeTo(844 - 8, 1));
    expect(
      t.widget<Text>(find.byKey(const ValueKey('card-sheet-digit-5'))).data,
      'X',
    );
    await press('9');
    expect(input(), '02498X');
    await press('backspace');
    expect(input(), '02498');
    expect(t.widget<FilledButton>(key('confirm')).onPressed, isNull);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(key('key-X'), findsNothing);
    expect(input(), '02498');
    await t.tap(field);
    await t.pumpAndSettle();
    expect(card.calls, isNot(contains('auth/host/pcauth')));
    await t.longPress(key('key-backspace'));
    await t.pumpAndSettle();
    expect(input(), isEmpty);
    for (final digit in '02498X'.split('')) {
      await press(digit);
    }
    expect(input(), '02498X');
    expect(card.calls, isNot(contains('auth/host/pcauth')));
    await t.tap(find.byTooltip('显示密码').last);
    await t.pumpAndSettle();
    expect(
      t.widget<Text>(find.byKey(const ValueKey('card-sheet-digit-0'))).data,
      '0',
    );
    await t.tap(find.byTooltip('隐藏密码'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('card-sheet-mask-0')), findsOneWidget);
    await t.tap(key('confirm'));
    await t.pumpAndSettle();
    expect(find.text('86.50 元'), findsOneWidget);
    expect(card.calls.where((p) => p == 'auth/host/pcauth'), hasLength(1));
    expect(card.memory.saved['campus-card:password:0000123456'], '024980');
    await t.tap(find.byTooltip('退出一卡通'));
    await t.pumpAndSettle();
    expect(
      card.memory.saved.containsKey('campus-card:password:0000123456'),
      isFalse,
    );
  });
}
