import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/grade_selection.dart';
import 'package:wust_wiki/native_pages.dart';
import 'package:wust_wiki/wiki_select.dart';

const records = <Json>[
  {
    'name': '大学英语',
    'code': 'E1',
    'credit': '2',
    'point': '2',
    'score': '70',
    'term': '2025-2026-1',
    'attempt': '初修',
    'nature': '必修',
  },
  {
    'name': '大学英语',
    'code': 'E1',
    'credit': '2',
    'point': '4',
    'score': '90',
    'term': '2025-2026-2',
    'attempt': '重修',
    'nature': '必修',
  },
];

class Fixture extends AcademicStore {
  Fixture({int semester = 1}) {
    acceptCache({
      'schoolYear': '2025-2026',
      'semester': semester,
      'lessons': [],
    }, DateTime.now().millisecondsSinceEpoch + 60000);
  }

  @override
  bool get loggedIn => true;
  @override
  Future<void> init() async {}
  @override
  Future<Json> api(String action, String bearer, {String? resource}) async => {
    'state': 'complete',
    'result': {'courses': records},
  };
}

class _SlowGrades extends Fixture {
  final result = Completer<Json>();
  @override
  Future<Json> api(String action, String bearer, {String? resource}) =>
      result.future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => await nativeData);

  for (final delay in [100, 500, 1100, 5000]) {
    testWidgets('成绩等待 $delay 毫秒，快请求不闪提示，慢请求有进度，返回后迟到结果不重新开页', (t) async {
      final store = _SlowGrades();
      addTearDown(store.dispose);
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  PageRouteBuilder<void>(
                    transitionDuration: Duration.zero,
                    reverseTransitionDuration: Duration.zero,
                    pageBuilder: (_, _, _) => AcademicQuery(store, 'grades'),
                  ),
                ),
                child: const Text('打开成绩'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('打开成绩'));
      await t.pump();
      await t.pump();
      await t.pump(Duration(milliseconds: delay < 500 ? delay : 350));
      expect(find.byKey(const ValueKey('query-placeholder')), findsOneWidget);
      expect(find.textContaining('已等待'), findsNothing);
      if (delay > 100) {
        await t.pump(Duration(milliseconds: delay - 350));
        expect(find.textContaining('已等待'), findsOneWidget);
        expect(find.byKey(const ValueKey('query-placeholder')), findsNothing);
      }
      if (delay == 5000) {
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
      }
      store.result.complete({
        'state': 'complete',
        'result': {'courses': records},
      });
      await t.pumpAndSettle();
      expect(find.textContaining('已等待'), findsNothing);
      expect(find.text('70'), delay == 5000 ? findsNothing : findsOneWidget);
      if (delay == 5000) expect(find.text('打开成绩'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('打开绩点计算立即使用教务成绩，底部可从零开始', (t) async {
    final store = Fixture();
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => openNative(
                context,
                store,
                '/tools/gpa',
                '绩点计算',
                selectTab: (_) {},
              ),
              child: const Text('打开绩点'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('打开绩点'));
    await t.pumpAndSettle();
    expect(find.textContaining('4.00'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    await t.tap(find.text('从零开始计算'));
    await t.pumpAndSettle();
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.textContaining('4.00'), findsNothing);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.textContaining('4.00'), findsOneWidget);
  });

  testWidgets('点重修记录切换整行选中状态，绩点随之更新', (t) async {
    await t.pumpWidget(MaterialApp(home: GradeSelection(records)));
    await t.pumpAndSettle();
    expect(find.textContaining('4.00'), findsOneWidget);
    await t.tap(find.text('大学英语').first);
    await t.pumpAndSettle();
    final rows = t.widgetList<Checkbox>(find.byType(Checkbox)).toList();
    expect(rows.map((r) => r.value), [true, false]);
    expect(find.textContaining('2.00'), findsOneWidget);
  });
  testWidgets('深色减少动效下分数和详情可展开、收起', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        builder: (_, child) => MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: child!,
        ),
        home: AcademicQuery(Fixture(), 'grades'),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('70'), findsOneWidget);
    await t.tap(find.text('70'));
    await t.pumpAndSettle();
    expect(find.text('E1 · 必修 · 初修'), findsOneWidget);
    await t.tap(find.text('70'));
    await t.pumpAndSettle();
    expect(find.text('E1 · 必修 · 初修'), findsNothing);
  });

  testWidgets('成绩查询使用学校课表学期作默认筛选', (t) async {
    await t.pumpWidget(
      MaterialApp(home: AcademicQuery(Fixture(semester: 2), 'grades')),
    );
    await t.pumpAndSettle();
    expect(find.text('90'), findsOneWidget);
    expect(find.text('70'), findsNothing);
    expect(
      t.widget<WikiSelect<String>>(find.byType(WikiSelect<String>)).value,
      '2025-2026-2',
    );
    await t.tap(find.byType(WikiSelect<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('全部学期').last);
    await t.pumpAndSettle();
    expect(find.text('70'), findsOneWidget);
    expect(find.text('90'), findsOneWidget);
  });
}
