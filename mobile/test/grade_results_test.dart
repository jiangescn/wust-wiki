import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/grade_results.dart';
import 'package:wust_wiki/main.dart';
import 'package:wust_wiki/wiki_select.dart';

void main() {
  testWidgets('窄屏深色下可读成绩、按学期筛选并搜索展开课程', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 700);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MaterialApp(
        theme: const WikiApp().theme(Brightness.dark),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
          child: const Scaffold(
            body: GradeResults([
              {
                'term': '2025-2026-2',
                'name': '数据结构与算法实验',
                'code': 'CS01',
                'score': '良好',
                'credit': '2.0',
                'point': '3.5',
                'nature': '必修',
              },
              {
                'term': '2026-2027-1',
                'name': '线性代数',
                'code': 'MA03',
                'score': '92',
              },
            ], currentTerm: '2026-2027-1'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 门课程'), findsOneWidget);
    expect(find.text('92'), findsOneWidget);
    expect(find.text('良好'), findsNothing);
    await tester.tap(find.byType(WikiSelect<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, '全部学期'));
    await tester.pumpAndSettle();
    expect(find.text('2 门课程'), findsOneWidget);
    expect(find.text('良好'), findsOneWidget);
    await tester.tap(find.text('数据结构与算法实验'));
    await tester.pumpAndSettle();
    expect(find.text('CS01 · 必修'), findsOneWidget);

    await tester.tap(find.text('全部学期'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, '2026-2027-1'));
    await tester.pumpAndSettle();
    expect(find.text('数据结构与算法实验'), findsNothing);
    await tester.enterText(find.byType(TextField), 'ma03');
    await tester.pumpAndSettle();
    expect(find.text('线性代数'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'cs01');
    await tester.pumpAndSettle();
    expect(find.text('当前学期筛选下没有匹配课程'), findsOneWidget);
    await tester.tap(find.text('在全部学期查看（1 门）'));
    await tester.pumpAndSettle();
    expect(find.text('数据结构与算法实验'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'cs01',
    );
    await tester.enterText(find.byType(TextField), 'NO-SUCH-COURSE');
    await tester.pumpAndSettle();
    expect(find.text('没有符合条件的成绩'), findsOneWidget);
    await tester.tap(find.byTooltip('清空搜索'));
    await tester.pumpAndSettle();
    expect(find.text('92'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('当前学期没有成绩时保持本学期筛选，可切到往期', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: GradeResults([
            {'term': '2026-2027-1', 'name': '往期课程', 'score': '88'},
          ], currentTerm: '2026-2027-2'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('本学期暂无成绩'), findsOneWidget);
    expect(find.text('往期课程'), findsNothing);
    expect(find.text('2026-2027-2'), findsOneWidget);
    await tester.tap(find.byType(WikiSelect<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, '2026-2027-1'));
    await tester.pumpAndSettle();
    expect(find.text('往期课程'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('刷新保留手动选择的全部学期，重新打开恢复当前学期', (tester) async {
    const courses = [
      {'term': '2026-2027-1', 'name': '秋季课程', 'score': '88'},
      {'term': '2026-2027-2', 'name': '春季课程', 'score': '92'},
    ];
    Future<void> open(String currentTerm, {Key? key}) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GradeResults(courses, currentTerm: currentTerm, key: key),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await open('2026-2027-1');
    expect(find.text('秋季课程'), findsOneWidget);
    expect(find.text('春季课程'), findsNothing);
    await open('2026-2027-2');
    expect(find.text('秋季课程'), findsNothing);
    expect(find.text('春季课程'), findsOneWidget);
    await tester.tap(find.byType(WikiSelect<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, '全部学期'));
    await tester.pumpAndSettle();
    await open('2026-2027-2');
    expect(find.text('2 门课程'), findsOneWidget);
    await open('2026-2027-2', key: const ValueKey('reopened'));
    expect(find.text('秋季课程'), findsNothing);
    expect(find.text('春季课程'), findsOneWidget);
  });
}
