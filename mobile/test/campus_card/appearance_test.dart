import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;
import 'package:liquid_glass_widgets/widgets/shared/glass_effect.dart';
import 'package:wust_wiki/home_tools.dart';
import 'package:wust_wiki/wiki_glass.dart';
import 'package:wust_wiki/wiki_style.dart';

import 'example.dart';
import 'interaction_test.dart' show tapText;

void viewport(WidgetTester t, Size size) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetViewInsets);
}

void main() {
  testWidgets('开关只在拖动时折射，保持输入并按无障碍和动效设置回退', (t) async {
    viewport(t, const Size(390, 844));
    final card = ExampleCard(signedIn: false);
    addTearDown(card.school.dispose);
    final toggle = find.byType(glass.GlassSwitch);
    await t.pumpWidget(card.page(realHeader: true));
    await t.pumpAndSettle();
    expect(t.widget<glass.GlassSwitch>(toggle).value, isTrue);
    await tapText(t, '在本机记住密码');
    await t.enterText(find.byType(TextField), '01234X');
    t.view.viewInsets = const FakeViewPadding(bottom: 302);
    await t.pumpAndSettle();
    expect(
      t.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
    expect(t.widget<TextField>(find.byType(TextField)).obscureText, isTrue);
    t.view.viewInsets = FakeViewPadding.zero;
    await t.pumpAndSettle();
    bool active() => t
        .widgetList<GlassEffect>(
          find.descendant(of: toggle, matching: find.byType(GlassEffect)),
        )
        .any((effect) => effect.interactionIntensity > 0);
    expect(active(), isFalse);
    final r = t.getRect(toggle);
    final gesture = await t.startGesture(Offset(r.left + 12, r.center.dy));
    await t.pump(const Duration(milliseconds: 170));
    await gesture.moveBy(const Offset(12, 0));
    await t.pump(const Duration(milliseconds: 100));
    await gesture.moveBy(const Offset(26, 0));
    await t.pump(const Duration(milliseconds: 50));
    expect(active(), isTrue);
    await gesture.up();
    await t.pumpAndSettle();
    expect(t.widget<glass.GlassSwitch>(toggle).value, isTrue);
    expect(active(), isFalse);
    for (final page in [
      card.page(realHeader: true, look: WikiLook.classic),
      card.page(
        realHeader: true,
        look: WikiLook.expressive,
        brightness: Brightness.dark,
      ),
      card.page(realHeader: true, disableAnimations: true),
      card.page(realHeader: true, highContrast: true),
      card.page(
        realHeader: true,
        design: const WikiDesign(motion: MotionChoice.off),
      ),
      card.page(
        realHeader: true,
        design: const WikiDesign(
          transitions: MotionPreferences(disabledGlass: {GlassArea.switches}),
        ),
      ),
    ]) {
      await t.pumpWidget(page);
      await t.pumpAndSettle();
      expect(toggle, findsNothing);
      expect(
        t.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue,
      );
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        '01234X',
      );
    }
    await tapText(t, '在本机记住密码');
    await tapText(t, '登录并查询');
    expect(card.calls.where((p) => p == 'auth/host/pcauth'), hasLength(1));
    expect(
      card.memory.saved.keys.where((key) => key.contains('password')),
      isEmpty,
    );
    expect(find.text('86.50 元'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('竖屏切到横屏和宽屏保留金额遮挡、展开资料、选房与搜索', (t) async {
    viewport(t, const Size(390, 844));
    final card = ExampleCard();
    addTearDown(card.school.dispose);
    await t.pumpWidget(card.page(realHeader: true));
    await t.pumpAndSettle();
    final balance = find.byKey(const ValueKey('campus-card-balance'));
    final meter = find.byKey(const ValueKey('campus-card-meter'));
    expect(t.getRect(balance).bottom, lessThan(t.getRect(meter).top));
    expect(find.byType(WikiToolTile), findsNWidgets(6));
    await t.tap(find.byTooltip('隐藏金额'));
    await t.pumpAndSettle();
    await tapText(t, '一卡通资料');
    await tapText(t, '重新选房');
    await tapText(t, '试验校区');
    await t.enterText(find.byType(TextField), '53');
    await t.pumpAndSettle();
    final previous = List.of(card.calls);
    for (final size in [
      const Size(844, 390),
      const Size(1024, 750),
      const Size(320, 680),
    ]) {
      t.view.physicalSize = size;
      await t.pumpWidget(
        card.page(
          realHeader: true,
          brightness: Brightness.dark,
          scale: size.width < 400 ? 2 : 1.15,
          look: size.width == 1024 ? WikiLook.classic : WikiLook.liquid,
        ),
      );
      await t.pumpAndSettle();
      if (size.width > 700) {
        expect(t.getRect(balance).top, t.getRect(meter).top);
        expect(t.getRect(balance).right, lessThan(t.getRect(meter).left));
      } else {
        expect(t.getRect(balance).bottom, lessThan(t.getRect(meter).top));
      }
      expect(find.text('示例同学'), findsOneWidget);
      expect(find.text('•••• 元'), findsNWidgets(2));
      expect(find.text('86.50 元'), findsNothing);
      expect(
        t.widget<EditableText>(find.byType(EditableText)).controller.text,
        '53',
      );
      expect(find.text('52 号房间'), findsNothing);
      expect(find.text('53 号房间'), findsOneWidget);
      expect(card.calls, previous);
    }
    await tapText(t, '53 号房间');
    expect(card.room, '0053');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('账单复用交互筛选栏，无障碍与窄屏改用常规选项，重排不重复请求', (t) async {
    viewport(t, const Size(390, 844));
    final card = ExampleCard();
    addTearDown(card.school.dispose);
    await t.pumpWidget(card.page(realHeader: true));
    await t.pumpAndSettle();
    await tapText(t, '分类账单');
    expect(find.byType(WikiGlassSegments), findsOneWidget);
    await tapText(t, '补助');
    expect(find.text('所选范围暂无交易记录。'), findsOneWidget);
    final before = List.of(card.calls);
    for (final page in [
      card.page(realHeader: true, scale: 2),
      card.page(realHeader: true, look: WikiLook.classic),
      card.page(realHeader: true, highContrast: true),
      card.page(
        realHeader: true,
        design: const WikiDesign(
          transitions: MotionPreferences(disabledGlass: {GlassArea.filters}),
        ),
      ),
    ]) {
      await t.pumpWidget(page);
      await t.pumpAndSettle();
      expect(find.byType(WikiGlassSegments), findsNothing);
      final chips = t.widgetList<ChoiceChip>(find.byType(ChoiceChip));
      expect(chips, hasLength(5));
      expect(
        (chips.singleWhere((chip) => chip.selected).label as Text).data,
        '补助',
      );
      expect(card.calls, before);
    }
    await tapText(t, '消费');
    expect(find.text('-12.50 元'), findsOneWidget);
    expect(find.textContaining('第 1 页'), findsNothing);
    await t.tap(find.byIcon(Icons.date_range_rounded));
    await t.pumpAndSettle();
    expect(find.byType(DateRangePickerDialog), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('-12.50 元'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('横屏软键盘和大字下可读错误、修改密码并重试，错误时不自动重登', (t) async {
    viewport(t, const Size(740, 360));
    final card = ExampleCard(signedIn: false);
    addTearDown(card.school.dispose);
    var reject = true;
    card.override = (path, body) async => path == 'auth/host/pcauth' && reject
        ? {'success': false, 'message': '密码错误'}
        : null;
    await t.pumpWidget(card.page(realHeader: true, scale: 1.6));
    await t.pumpAndSettle();
    final field = find.byType(TextField);
    await t.enterText(field, '111012');
    t.view.viewInsets = const FakeViewPadding(bottom: 230);
    await t.pumpAndSettle();
    expect(
      t.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    final warning = find.textContaining('一卡通密码被拒绝');
    await t.ensureVisible(warning);
    await t.pumpAndSettle();
    expect(warning, findsOneWidget);
    expect(t.widget<TextField>(field).controller!.text, isEmpty);
    expect(
      card.calls.where((call) => call == 'auth/host/pcauth'),
      hasLength(1),
    );
    reject = false;
    t.view.viewInsets = FakeViewPadding.zero;
    await t.pumpAndSettle();
    await t.enterText(field, '110072');
    await t.pumpAndSettle();
    await tapText(t, '登录并查询');
    expect(find.text('86.50 元'), findsOneWidget);
    expect(
      card.calls.where((call) => call == 'auth/host/pcauth'),
      hasLength(2),
    );
    expect(warning, findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('单项强调色继承生活底色，列表反色时金额、文字和控件保持可读', (t) async {
    viewport(t, const Size(390, 844));
    final card = ExampleCard();
    addTearDown(card.school.dispose);
    for (final brightness in Brightness.values) {
      final dark = brightness == Brightness.dark;
      final fill = dark ? 0xfafafa : 0x121212;
      final accent = dark ? 0xeaeaea : 0x232323;
      final design =
          const WikiDesign(
                seed: 0x18714b,
                radius: 8,
                density: ViewDensity.compact,
              )
              .paint(
                ColorZone.life,
                AreaStyle(
                  mode: SurfaceMode.custom,
                  background: fill,
                  accent: 0x18714b,
                ),
              )
              .paint(
                WikiDesign.tool('/services/campus-card'),
                AreaStyle(accent: accent),
              )
              .paint(
                ColorZone.lists,
                AreaStyle(mode: SurfaceMode.custom, background: fill),
              );
      await t.pumpWidget(
        card.page(
          realHeader: true,
          brightness: brightness,
          design: design,
          animatePalette: true,
        ),
      );
      await t.pumpAndSettle();
      final tiles = t.widgetList<WikiToolTile>(find.byType(WikiToolTile));
      expect(tiles, hasLength(6));
      final badge = find.descendant(
        of: find.byType(AppBar),
        matching: find.byIcon(Icons.credit_card_rounded),
      );
      expect(t.widget<Icon>(badge).color, tiles.first.tone.onTint);
      for (final tile in tiles) {
        expect(tile.tone.fill, opaque(fill));
        expect(tile.tone.accent, opaque(accent));
        expect(
          contrastRatio(tile.tone.fill, tile.tone.ink),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          contrastRatio(tile.tone.tint, tile.tone.onTint),
          greaterThanOrEqualTo(4.5),
        );
        expect(tile.corners.topLeft.x, lessThanOrEqualTo(8));
      }
      for (final label in ['86.50 元', '一卡通资料', '剩余电量', '45.60 度', '重新选房']) {
        final rich = find.descendant(
          of: find.text(label),
          matching: find.byType(RichText),
        );
        final ink = t.widget<RichText>(rich).text.style!.color!;
        expect(
          contrastRatio(opaque(fill), ink),
          greaterThanOrEqualTo(4.5),
          reason: label,
        );
      }
      await tapText(t, '交易记录');
      expect(find.text('学生食堂 · 一楼'), findsOneWidget);
      for (final label in ['学生食堂 · 一楼', '-12.50 元']) {
        final rich = find.descendant(
          of: find.text(label),
          matching: find.byType(RichText),
        );
        final ink = t.widget<RichText>(rich).text.style!.color!;
        expect(
          contrastRatio(opaque(fill), ink),
          greaterThanOrEqualTo(4.5),
          reason: label,
        );
      }
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
    }
    await tapText(t, '重新选房');
    await tapText(t, '试验校区');
    await t.enterText(find.byType(TextField), '53');
    await t.pumpAndSettle();
    final edit = find.byType(EditableText);
    final theme = Theme.of(t.element(edit));
    final fieldFill =
        theme.inputDecorationTheme.fillColor ?? theme.colorScheme.surface;
    expect(
      contrastRatio(fieldFill, t.widget<EditableText>(edit).style.color!),
      greaterThanOrEqualTo(4.5),
    );
    for (final label in ['53 号房间', '上一级', '取消选房']) {
      final rich = find.descendant(
        of: find.text(label),
        matching: find.byType(RichText),
      );
      expect(
        contrastRatio(
          opaque(0x121212),
          t.widget<RichText>(rich).text.style!.color!,
        ),
        greaterThanOrEqualTo(4.5),
        reason: label,
      );
    }
    expect(card.school.reads, 1);
    await t.pumpWidget(const SizedBox());
  });
}
