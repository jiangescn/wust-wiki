// Real application widgets with synthetic read-only school responses.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/wiki_select.dart';
import 'package:wust_wiki/wiki_style.dart';

import '../test/campus_card/example.dart';
import '../test/campus_card/meter_fixture.dart';
import '../test/campus_card/report_fixture.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get disableShadows => false;
}

void main() {
  _Binding();
  final output = Directory(
    Platform.environment['WIKI_PREVIEW_OUTPUT'] ?? 'verification/campus-card',
  );
  setUpAll(() async {
    await output.create(recursive: true);
    for (final font in {
      'Roboto': 'WIKI_PREVIEW_FONT',
      'MaterialIcons': 'WIKI_PREVIEW_ICONS',
    }.entries) {
      final path = Platform.environment[font.value];
      if (path == null) continue;
      final loader = FontLoader(font.key)
        ..addFont(File(path).readAsBytes().then(ByteData.sublistView));
      await loader.load();
    }
  });
  final personal =
      const WikiDesign(seed: 0x18714b, density: ViewDensity.compact, radius: 12)
          .paint(
            ColorZone.life,
            const AreaStyle(mode: SurfaceMode.tint, accent: 0x18714b),
          )
          .paint(
            WikiDesign.tool('/services/campus-card'),
            const AreaStyle(accent: 0x007b7e),
          )
          .paint(ColorZone.filters, const AreaStyle(accent: 0x18714b))
          .paint(
            ColorZone.lists,
            const AreaStyle(
              mode: SurfaceMode.tint,
              accent: 0x18714b,
              strength: 9,
            ),
          );
  for (final (name, size, scale, design) in [
    ('phone', const Size(390, 844), 1.0, const WikiDesign()),
    (
      'narrow',
      const Size(320, 680),
      2.0,
      const WikiDesign(density: ViewDensity.roomy),
    ),
    ('landscape', const Size(844, 390), 1.15, const WikiDesign()),
    ('tablet', const Size(1024, 750), 1.0, const WikiDesign()),
    ('wide', const Size(1280, 800), 1.0, const WikiDesign()),
    ('wide-large', const Size(1366, 768), 1.3, personal),
    ('custom', const Size(360, 780), 1.3, personal),
  ]) {
    for (final look in WikiLook.values) {
      for (final brightness in Brightness.values) {
        final id = '${look.name}-${brightness.name}-$name';
        testWidgets('一卡通实绘 $id', (t) async {
          t.view.physicalSize = size;
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.resetPhysicalSize);
          addTearDown(t.view.resetDevicePixelRatio);
          final card = ExampleCard(signedIn: false);
          addTearDown(card.school.dispose);
          final key = GlobalKey();
          final issues = <String>{};
          Future<void> render(String stage) async {
            await t.pumpAndSettle();
            // Use the actual glyph bounds. A narrow Han character or a single
            // punctuation mark can spill onto the last line without overflow.
            for (final element in find.byType(RichText).evaluate()) {
              final r = element.renderObject;
              if (r is! RenderParagraph || !r.hasSize || r.size.isEmpty)
                continue;
              final text = r.text.toPlainText();
              if (text.length < 2 || text.contains('\n')) continue;
              if (r.didExceedMaxLines) issues.add('CLIP $id-$stage | $text');
              final end = text.length;
              final last = r.getBoxesForSelection(
                TextSelection(baseOffset: end - 1, extentOffset: end),
              );
              final before = r.getBoxesForSelection(
                TextSelection(baseOffset: end - 2, extentOffset: end - 1),
              );
              if (last.isNotEmpty &&
                  before.isNotEmpty &&
                  last.last.top > before.last.top + 2) {
                issues.add('WRAP $id-$stage | $text');
              }
            }
            final surface =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            await t.runAsync(() async {
              final image = await surface.toImage(pixelRatio: 1.5);
              final data = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              image.dispose();
              await File('${output.path}/$id-$stage.png')
                  .writeAsBytes(data!.buffer.asUint8List());
            });
          }

          Future<void> tap(String label) async {
            final item = find.text(label);
            if (item.evaluate().isEmpty) {
              await t.scrollUntilVisible(
                item,
                170,
                scrollable: find.byType(Scrollable).first,
              );
            }
            await t.ensureVisible(item);
            await t.pumpAndSettle();
            await t.tap(item);
            await t.pumpAndSettle();
          }

          Future<void> back() async {
            await t.tap(find.byType(BackButton));
            await t.pumpAndSettle();
          }

          await t.pumpWidget(
            card.page(
              brightness: brightness,
              look: look,
              scale: scale,
              boundary: key,
              realHeader: true,
              design: design,
            ),
          );
          await render('entry');
          final pin = find.byKey(const ValueKey('card-pin-field'));
          await t.ensureVisible(pin);
          await t.pumpAndSettle();
          await t.tap(pin);
          await t.pumpAndSettle();
          for (final digit in '01624X'.split('')) {
            final key = find.byKey(ValueKey('card-pin-key-$digit'));
            await t.ensureVisible(key);
            await t.pumpAndSettle();
            await t.tap(key);
            await t.pump();
          }
          await render('pin');
          await t.tap(find.byKey(const ValueKey('card-pin-confirm')));
          await t.pumpAndSettle();
          expect(find.text('86.50 元'), findsOneWidget);
          await render('home');
          card.override = reportFixture;
          await tap('消费看板');
          await render('board');
          await tap('收入');
          await render('income');
          await tap('支出');
          Future<void> reveal(Finder item) async {
            if (item.evaluate().isEmpty) {
              await t.scrollUntilVisible(
                item,
                180,
                scrollable: find.byType(Scrollable).first,
              );
            }
            await t.ensureVisible(item);
            await t.pumpAndSettle();
          }

          final line = find.byKey(const ValueKey('report-trend'));
          await reveal(line);
          await t.tapAt(
            t.getTopLeft(line) + t.getSize(line).center(Offset.zero),
          );
          await render('point');
          await reveal(find.byKey(const ValueKey('report-ring')));
          await render('composition');
          await tap('商户');
          await reveal(find.byKey(const ValueKey('report-ring')));
          await render('merchants');
          await reveal(find.text('月支出对比'));
          final scroll = Scrollable.of(t.element(find.text('月支出对比'))).position;
          if (scroll.pixels > 18) scroll.jumpTo(scroll.pixels - 18);
          await render('comparison');
          await reveal(find.text('查看更多'));
          await render('ranking');
          await t.tap(find.byTooltip('隐藏金额'));
          await render('hidden');
          await t.tap(find.byTooltip('显示金额'));
          await t.pumpAndSettle();
          await back();
          card.override = null;
          await tap('一卡通资料');
          await render('profile');
          await tap('一卡通资料');
          await tap('交易记录');
          await render('trades');
          await t.tap(find.byIcon(Icons.date_range_rounded));
          await render('calendar');
          Navigator.of(t.element(find.byType(DateRangePickerDialog))).pop();
          await t.pumpAndSettle();
          final wallet = find.bySubtype<WikiSelect>().first;
          await t.ensureVisible(wallet);
          await t.pumpAndSettle();
          await t.tap(wallet);
          await render('wallets');
          await Navigator.of(t.element(wallet)).maybePop();
          await t.pumpAndSettle();
          expect(wallet, findsOneWidget);
          expect(find.byType(MenuItemButton), findsNothing);
          await tap('月度消费统计');
          final group = find.text('餐饮消费');
          if (group.evaluate().isEmpty) {
            await t.scrollUntilVisible(
              group,
              150,
              scrollable: find.byType(Scrollable).first,
            );
          }
          await t.ensureVisible(group);
          await render('stats');
          await back();
          await tap('分类账单');
          await render('bills');
          await t.tap(find.byIcon(Icons.date_range_rounded));
          await t.pumpAndSettle();
          await t.tap(find.byIcon(Icons.edit_outlined));
          await t.pumpAndSettle();
          final input = find.byType(TextField);
          final dates = MaterialLocalizations.of(t.element(input.first));
          await t.enterText(
            input.first,
            dates.formatCompactDate(DateTime(2024, 12, 28)),
          );
          await t.enterText(
            input.last,
            dates.formatCompactDate(DateTime(2025, 1, 3)),
          );
          await tap('查询');
          expect(find.text('2024-12-28'), findsOneWidget);
          expect(find.textContaining('2024-12-28 11:46'), findsOneWidget);
          await render('range');
          await t.tap(find.byIcon(Icons.date_range_rounded));
          await render('cross-year');
          expect(find.text('2025-01-03'), findsOneWidget);
          Navigator.of(t.element(find.byType(DateRangePickerDialog))).pop();
          await t.pumpAndSettle();
          await back();
          await tap('通知公告');
          await render('notices');
          await tap('校园卡服务时间调整');
          await render('article');
          await back();
          await back();
          for (final (label, page) in [
            ('消费限额', 'limits'),
            ('用水服务', 'water'),
            ('丢卡招领', 'lost'),
          ]) {
            await tap(label);
            await render(page);
            await back();
          }
          await tap('重新选房');
          await tap('试验校区');
          await t.ensureVisible(find.byType(TextField));
          await t.enterText(find.byType(TextField), '53');
          await render('room');
          await tap('53 号房间');
          expect(card.room, '0053');
          await t.pumpWidget(const SizedBox());
          final dorm = DormFixture()..noPrice = true;
          card.override = dorm.answer;
          await t.pumpWidget(
            card.page(
              brightness: brightness,
              look: look,
              scale: scale,
              design: design,
              boundary: key,
              wallet: true,
              withDock: true,
            ),
          );
          await render('wallet');
          expect(dorm.reads.map((r) => r['room']), ['00S4', '00AC7']);
          expect(find.text('插座'), findsOneWidget);
          expect(find.text('空调'), findsOneWidget);
          await reveal(find.text('空调'));
          await render('electricity');
          await reveal(find.byKey(const ValueKey('report-trend')));
          await render('wallet-trend');
          await t.tap(find.byTooltip('编辑钱包'));
          await render('wallet-edit');
          await reveal(find.byKey(const ValueKey('edit-report')));
          await t.tap(find.byKey(const ValueKey('edit-report')));
          await t.pumpAndSettle();
          await reveal(find.byKey(const ValueKey('wallet-field-ranking')));
          await render('wallet-options');
          await t.tap(find.byKey(const ValueKey('wallet-field-ranking')));
          await t.pumpAndSettle();
          await t.tap(find.byKey(const ValueKey('apply-area')));
          await t.pumpAndSettle();
          await t.drag(
            find.byKey(const ValueKey('wallet-edit-list')),
            const Offset(0, 700),
          );
          await t.pumpAndSettle();
          await reveal(find.byKey(const ValueKey('toggle-electricity')));
          await t.tap(find.byKey(const ValueKey('toggle-electricity')));
          await render('wallet-hidden');
          await tap('完成');
          await render('wallet-edited');
          expect(find.text('宿舍电费'), findsNothing);
          expect(find.text('一卡通余额'), findsOneWidget);
          expect(dorm.reads, hasLength(2));
          await t.pumpWidget(const SizedBox());
          expect(issues, isEmpty, reason: issues.join('\n'));
        });
      }
    }
  }
}
