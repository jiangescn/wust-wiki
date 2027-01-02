import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;
import 'package:wust_wiki/wiki_select.dart';
import 'package:wust_wiki/wiki_style.dart';

void main() {
  testWidgets('窄屏大字号下选项不越界，系统返回仅关闭菜单，允许选择全部', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 640);
    addTearDown(t.view.reset);
    final selected = <int?>[];
    await t.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(2),
          ),
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: WikiSelect<int>(
                label: '账户',
                value: 1,
                caption: '电子钱包',
                options: const {
                  null: '全部账户',
                  1: '电子钱包 · 26.00 元',
                  2: '名称特别长的一卡通账户和详细余额',
                },
                onChanged: selected.add,
              ),
            ),
          ),
        ),
      ),
    );
    final control = find.byType(WikiSelect<int>);
    await t.tap(control);
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    for (final row in find.byType(MenuItemButton).evaluate()) {
      final bounds = t.getRect(find.byWidget(row.widget));
      expect(bounds.left, greaterThanOrEqualTo(8));
      expect(bounds.right, lessThanOrEqualTo(312));
    }
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(control, findsOneWidget);
    expect(find.byType(MenuItemButton), findsNothing);
    expect(selected, isEmpty);
    await t.tap(control);
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(MenuItemButton, '全部账户'));
    await t.pumpAndSettle();
    expect(selected, [null]);
  });
  testWidgets('玻璃主题仅按住时出现镜片，松手后回到平面', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: WikiStyle(
          look: WikiLook.liquid,
          child: Scaffold(
            body: WikiSelect<int>(
              value: 1,
              options: const {1: '黄家湖', 2: '青山'},
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    final lens = find.byType(glass.GlassContainer);
    expect(lens, findsNothing);
    final finger = await t.startGesture(
      t.getCenter(find.byType(WikiSelect<int>)),
    );
    await t.pump(const Duration(milliseconds: 150));
    expect(lens, findsOneWidget);
    await finger.up();
    await t.pumpAndSettle();
    expect(lens, findsNothing);
    expect(find.byType(MenuItemButton), findsNWidgets(2));
    await t.tapAt(const Offset(15, 550));
    await t.pumpAndSettle();
    expect(find.byType(MenuItemButton), findsNothing);
  });
}
