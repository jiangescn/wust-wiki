import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/foundation/client.dart';
import 'package:wust_wiki/foundation/progress.dart';
import 'package:wust_wiki/school_operation_status.dart';
import 'package:wust_wiki/home_agenda.dart';

class _Api extends FoundationProgressHub implements FoundationApi {
  @override
  Future<Map<String, dynamic>> request(Map<String, dynamic> input) async => {};
}

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('后台认证阶段留在考试卡内部，不挪动工具或其他页面，字号 $scale', (t) async {
      t.view.physicalSize = const Size(1080, 2376);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final api = _Api();
      final progress = FoundationProgress(
        message: '正在同步考试安排…',
        startedAt: DateTime.now().subtract(const Duration(seconds: 3)),
        resource: 'exams',
        activeCount: 1,
      );
      Widget show(bool loading) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Scaffold(
            body: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              children: [
                SchoolOperationStatus(api, resources: const {'schedule'}),
                HomeExamAgenda(
                  now: DateTime.now(),
                  exams: loading ? null : const [],
                  syncing: loading,
                  progress: SchoolOperationStatus(
                    api,
                    compact: true,
                    resources: const {'inspect', 'exams'},
                    fallback: progress,
                  ),
                ),
                const Text('成绩查询'),
              ],
            ),
          ),
        ),
      );
      await t.pumpWidget(show(true));
      final top = t.getTopLeft(find.text('成绩查询')).dy;
      final id = api.begin('正在恢复统一认证', resource: 'inspect');
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.text('正在恢复统一认证'), findsOneWidget);
      expect(t.getTopLeft(find.text('成绩查询')).dy, top);
      api.update(id, '正在从学校统一身份认证中心恢复会话');
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(t.getTopLeft(find.text('成绩查询')).dy, top);
      expect(t.takeException(), isNull);
      api.finish(id);
      await t.pumpWidget(show(false));
      await t.pumpAndSettle();
      expect(find.text('近两周暂无考试'), findsOneWidget);
      expect(t.getTopLeft(find.text('成绩查询')).dy, top);
    });
  }
  test('同阶段更新保留计时，切换实际阶段记录新的开始时间', () {
    final hub = FoundationProgressHub();
    final id = hub.begin('正在连接统一认证中心', resource: 'login');
    final initial = hub.currentProgress!;
    hub.update(id, initial.message);
    expect(hub.currentProgress!.phaseStartedAt, initial.phaseStartedAt);
    hub.update(id, '正在验证账号密码');
    expect(hub.currentProgress!.startedAt, initial.startedAt);
    expect(
      hub.currentProgress!.phaseStartedAt.isBefore(initial.phaseStartedAt),
      false,
    );
    hub.finish(id);
  });

  testWidgets('长登录显示总等待与当前阶段计时，保留低性能模式反馈', (tester) async {
    final api = _Api();
    final now = DateTime.now();
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: SchoolOperationStatus(
              api,
              fallback: FoundationProgress(
                message: '正在验证账号密码',
                startedAt: now.subtract(const Duration(seconds: 22)),
                phaseStartedAt: now.subtract(const Duration(seconds: 7)),
                activeCount: 1,
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('正在验证账号密码'), findsOneWidget);
    expect(find.text('已等待 22 秒'), findsOneWidget);
    expect(find.text('当前步骤 7 秒'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  test(
    'Completion or cancellation of an old request cannot clear a newer status',
    () {
      final hub = FoundationProgressHub();
      final old = hub.begin('正在查询课表', resource: 'schedule');
      hub.cancel();
      final next = hub.begin('正在查询图书馆', resource: 'library');
      hub.update(old, '迟到的旧消息');
      hub.finish(old);
      expect(hub.currentProgress?.message, '正在查询图书馆');
      hub.finish(next);
      expect(hub.currentProgress, isNull);
    },
  );
  testWidgets('A quick query never shows its loading state', (tester) async {
    final api = _Api();
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: SchoolOperationStatus(api))),
    );
    final id = api.begin('正在查询课表', resource: 'schedule');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('正在查询课表'), findsNothing);
    api.finish(id);
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets(
    'All services show actual phase, retry count and elapsed waiting time',
    (tester) async {
      final api = _Api();
      final id = api.begin('正在登录统一认证', resource: 'login');
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: SchoolOperationStatus(api))),
      );
      expect(find.text('正在登录统一认证'), findsNothing);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('正在登录统一认证'), findsOneWidget);
      expect(find.textContaining('已等待'), findsOneWidget);
      api.update(id, '正在验证登录', attempt: 2);
      await tester.pump();
      expect(find.text('正在验证登录'), findsOneWidget);
      expect(find.text('第 2/5 次尝试'), findsOneWidget);
      api.update(id, '正在查询图书馆');
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('正在查询图书馆'), findsOneWidget);
      api.finish(id);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
