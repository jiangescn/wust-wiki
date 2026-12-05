import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/school_key_reminder.dart';
import 'local_academic_test.dart' show FakeFoundation;

class ReminderStore extends AcademicStore {
  ReminderStore({super.foundation});
  void changed() => notifyListeners();
}

void main() {
  testWidgets('等待足三分钟、稍后不重复，不发送验证码', (tester) async {
    var now = DateTime(2026, 12, 5, 12);
    final requests = <Json>[];
    final foundation = FakeFoundation(
      (input) async {
        requests.add(input);
        return {};
      },
      savedKey: false,
    )..remindAt = now.add(const Duration(minutes: 3)).millisecondsSinceEpoch;
    final store = ReminderStore(foundation: foundation)..token = 'local';
    await tester.pumpWidget(
      MaterialApp(
        home: SchoolKeyReminder(
          store,
          now: () => now,
          child: const Scaffold(body: Text('首页')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('启用'), findsNothing);
    now = now.add(const Duration(minutes: 2, seconds: 59));
    await tester.pump(const Duration(minutes: 2, seconds: 59));
    expect(find.text('启用'), findsNothing);
    now = now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('启用'), findsOneWidget);
    await tester.tap(find.text('稍后'));
    await tester.pumpAndSettle();
    store.changed();
    await tester.pump(const Duration(minutes: 5));
    await tester.pumpAndSettle();
    expect(find.text('启用'), findsNothing);
    expect(requests, isEmpty);
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });

  testWidgets('到点时有其他页面就等待返回，重新发短信后延长等待', (tester) async {
    var now = DateTime(2026, 12, 5, 12);
    final foundation = FakeFoundation((_) async => {}, savedKey: false)
      ..remindAt = now.add(const Duration(minutes: 3)).millisecondsSinceEpoch;
    final store = ReminderStore(foundation: foundation)..token = 'local';
    await tester.pumpWidget(
      MaterialApp(
        home: SchoolKeyReminder(
          store,
          now: () => now,
          child: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                child: const Text('打开页面'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const Scaffold(body: TextField()),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('打开页面'));
    await tester.pumpAndSettle();
    now = now.add(const Duration(minutes: 3));
    await tester.pump(const Duration(minutes: 3));
    await tester.pumpAndSettle();
    expect(find.text('启用'), findsNothing);
    foundation.remindAt = now
        .add(const Duration(minutes: 3))
        .millisecondsSinceEpoch;
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('启用'), findsNothing);
    now = now.add(const Duration(minutes: 3));
    await tester.pump(const Duration(minutes: 3));
    await tester.pumpAndSettle();
    expect(find.text('启用'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });

  testWidgets('后台到期不提醒，恢复前台再显示；退出后不再显示', (tester) async {
    var now = DateTime(2026, 12, 5, 12);
    final foundation = FakeFoundation((_) async => {}, savedKey: false)
      ..remindAt = now.add(const Duration(minutes: 3)).millisecondsSinceEpoch;
    final store = ReminderStore(foundation: foundation)..token = 'local';
    await tester.pumpWidget(
      MaterialApp(
        home: SchoolKeyReminder(
          store,
          now: () => now,
          child: const Scaffold(body: Text('首页')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now = now.add(const Duration(minutes: 4));
    await tester.pump(const Duration(minutes: 4));
    expect(find.text('启用'), findsNothing);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('启用'), findsOneWidget);
    await tester.tap(find.text('稍后'));
    await tester.pumpAndSettle();
    store.token = '';
    store.changed();
    await tester.pump(const Duration(minutes: 4));
    expect(find.text('启用'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });
}
