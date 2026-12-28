// Synthetic grade history. Do not capture personal records.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/expressive.dart';
import 'package:wust_wiki/grade_statistics_page.dart';
import 'package:wust_wiki/wiki_style.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get disableShadows => false;
}

const _names = [
  '程序设计基础',
  '工程制图',
  '大学英语',
  '线性代数',
  '大学物理',
  '高等数学',
  '中国近现代史纲要',
  '离散数学',
  '数字逻辑',
  '大学体育',
  '计算机科学导论',
  '大学语文',
];
const _points = [
  4.0,
  3.7,
  4.0,
  3.3,
  4.0,
  4.0,
  2.3,
  4.0,
  3.7,
  4.0,
  2.7,
  3.7,
  4.0,
  4.0,
  3.7,
  4.0,
  3.7,
  4.0,
  4.0,
  4.0,
  3.7,
  4.0,
  4.0,
  4.0,
  3.0,
];
final _rows = [
  for (final (i, p) in _points.indexed)
    {
      'name': _names[i % _names.length],
      'code': 'DEMO-$i',
      'term': i < 12
          ? '2025-2026-1'
          : i < 24
          ? '2025-2026-2'
          : '2026-2027-1',
      'credit': '${i == 24 ? 4 : 1.5 + (i % 4) * .5}',
      'point': '$p',
      'score': '${p == 4 ? 90 + i % 9 : (50 + p * 10).round()}',
    },
];

void main() {
  _Binding();
  final out = Directory(Platform.environment['WIKI_PREVIEW_OUTPUT']!);
  setUpAll(() async {
    await out.create(recursive: true);
    for (final (family, variable) in [
      ('Roboto', 'WIKI_PREVIEW_FONT'),
      ('MaterialIcons', 'WIKI_PREVIEW_ICONS'),
    ]) {
      final loader = FontLoader(family)
        ..addFont(
          File(Platform.environment[variable]!)
              .readAsBytes()
              .then(ByteData.sublistView),
        );
      await loader.load();
    }
  });
  final green = const WikiDesign(seed: 0x087665).paint(
    ColorZone.grades,
    const AreaStyle(mode: SurfaceMode.tint, accent: 0x0c806a, strength: 9),
  );
  for (final (label, size, look, brightness, scale, design) in [
    (
      'dark',
      const Size(390, 1180),
      WikiLook.liquid,
      Brightness.dark,
      1.0,
      const WikiDesign(),
    ),
    (
      'light',
      const Size(390, 844),
      WikiLook.expressive,
      Brightness.light,
      1.0,
      const WikiDesign(),
    ),
    (
      'narrow',
      const Size(320, 680),
      WikiLook.classic,
      Brightness.dark,
      2.0,
      const WikiDesign(),
    ),
    (
      'theme',
      const Size(360, 780),
      WikiLook.liquid,
      Brightness.light,
      1.25,
      green,
    ),
    (
      'tablet',
      const Size(1100, 752),
      WikiLook.liquid,
      Brightness.dark,
      1.0,
      green,
    ),
    (
      'classic',
      const Size(1280, 800),
      WikiLook.classic,
      Brightness.light,
      1.2,
      const WikiDesign(),
    ),
  ]) {
    testWidgets('成绩图表实绘 $label', (t) async {
      final key = GlobalKey();
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final seed = design.seed == null
          ? null
          : Color(0xff000000 | design.seed!);
      await t.pumpWidget(
        RepaintBoundary(
          key: key,
          child: WikiStyle(
            look: look,
            design: design,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: look == WikiLook.classic
                  ? classicTheme(brightness)
                  : expressiveTheme(brightness, systemSeed: seed),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: GradeStatisticsPage(_rows),
            ),
          ),
        ),
      );
      Future<void> capture(String name) async {
        await t.pumpAndSettle();
        final surface =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await t.runAsync(() async {
          final image = await surface.toImage(pixelRatio: 1.5);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          await File('${out.path}/$name.png')
              .writeAsBytes(data!.buffer.asUint8List());
        });
        expect(t.takeException(), isNull);
      }

      await capture(label);
      if (label == 'light' || label == 'narrow' || label == 'tablet') {
        final item = find.byKey(const ValueKey('grade-period-2025-1'));
        await t.ensureVisible(item);
        await t.pumpAndSettle();
        await t.tap(item);
        await capture('$label-detail');
      }
    });
  }
}
