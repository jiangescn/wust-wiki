import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/week.dart';
import 'package:wust_wiki/week_menu.dart';

class _Store extends AcademicStore {
  final requests = <String>[];
  @override
  Future<Json> queryService(String resource, {Json options = const {}}) async {
    requests.add(resource);
    return {'rows': <Json>[]};
  }
}

void main() {
  testWidgets('单独打开课表时按登录状态保留原始课表导出', (tester) async {
    final store = _Store()..initialized = true;
    Future<void> showPage() async {
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: WeekPage(store))),
      );
      await tester.pumpAndSettle();
    }

    await showPage();
    WeekMenu menu() => tester.widget<WeekMenu>(find.byType(WeekMenu));
    expect(menu().canExport, isFalse);
    store.token = 'local';
    await showPage();
    expect(menu().canExport, isTrue);
    expect(store.requests, isEmpty);
    menu().onSelected('export');
    await tester.pumpAndSettle();
    expect(store.requests, ['raw-schedule']);
    expect(find.text('导出原始课表'), findsOneWidget);
  });

  testWidgets('自定义导出页不触发学校请求', (tester) async {
    final store = _Store()
      ..initialized = true
      ..token = 'local';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WeekPage(
            store,
            exportPage: (_) => const Scaffold(body: Text('自定义导出')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    tester.widget<WeekMenu>(find.byType(WeekMenu)).onSelected('export');
    await tester.pumpAndSettle();
    expect(find.text('自定义导出'), findsOneWidget);
    expect(store.requests, isEmpty);
  });
}
