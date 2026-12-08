import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/foundation/academic_parsers.dart';
import 'package:wust_wiki/week.dart';

import 'foundation/academic_fixtures.dart';

void main() {
  setUpAll(() async => await nativeData);

  for (final teachingClass in ['合成教学班-2026-线性代数与解析几何-计算机类联合教学班01', null]) {
    testWidgets('课程详情展示教学班，缺失时省略：$teachingClass', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 700);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final store = AcademicStore();
      store.acceptCache(
        parseAcademicSchedule(
          academicScheduleFixture(
            course: academicCourse(
              name: '线性代数',
              time: '1-18(周)[01-02节]',
              teachingClass: teachingClass,
            ),
          ),
          termID: academicTerm,
        ),
        DateTime.now().millisecondsSinceEpoch + 60000,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.6)),
            child: child!,
          ),
          home: Scaffold(body: WeekPage(store)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('线性代数'));
      await tester.pumpAndSettle();
      final sheet = find.byType(BottomSheet);
      expect(sheet, findsOneWidget);
      final label = find.descendant(of: sheet, matching: find.text('教学班'));
      if (teachingClass == null) {
        expect(label, findsNothing);
      } else {
        expect(label, findsOneWidget);
        final value = find.descendant(
          of: sheet,
          matching: find.text(teachingClass),
        );
        expect(value, findsOneWidget);
        await tester.ensureVisible(value);
        await tester.pumpAndSettle();
        expect(value.hitTestable(), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
