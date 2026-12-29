import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/countdown.dart';
import 'package:wust_wiki/school_operation_status.dart';
import 'package:wust_wiki/foundation/client.dart';
import 'package:wust_wiki/foundation/transport.dart';
import 'package:wust_wiki/local_academic.dart';
import 'package:wust_wiki/home_agenda.dart';
import 'package:wust_wiki/native_pages.dart';
import 'package:wust_wiki/week.dart';
import 'package:wust_wiki/wiki_design.dart';
import 'package:wust_wiki/navigation_catalog.dart';

class _School implements FoundationApi {
  final actions = <String>[];
  final examRequests = <Json>[];
  Future<Json> Function(String)? respond;

  @override
  void cancel() => cancellations++;
  int cancellations = 0;

  @override
  Future<Json> request(Json input) async {
    final key = switch (input['action']) {
      'query' => input['resource'] as String,
      'otp' || 'passkey' => '${input['action']}-${input['command']}',
      _ => input['action'] as String,
    };
    actions.add(key);
    if (key == 'exams') examRequests.add(input['options'] as Json);
    return respond?.call(key) ?? success(key);
  }

  Future<Json> success(String key) async => switch (key) {
    'otp-status' || 'otp-begin' => {'state': 'bound'},
    'inspect' || 'login' => {'state': 'authenticated', 'unifiedVerified': true},
    'logout' => {'state': 'idle'},
    'passkey-status' => {
      'state': 'ready',
      'registered': true,
      'account': 'demo',
    },
    _ => {
      'state': 'complete',
      'academicVerified': true,
      'result': {
        if (key == 'grades') 'courses': <Json>[],
        if (key == 'schedule') 'lessons': <Json>[],
        if (key == 'exams')
          'rows': <Json>[
            {
              'title': '合成的期末考试',
              'fields': <Json>[
                {'name': '场地', 'value': '合成教室'},
              ],
            },
          ],
      },
    },
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late _School school;
  late Json saved;
  late DateTime now;
  late AcademicStore store;
  setUp(() {
    saved = {'token': 'local', 'localAvailable': true, 'localSaved': true};
    school = _School();
    now = DateTime.now();
    store = AcademicStore(foundation: school, now: () => now);
    messenger.setMockMethodCallHandler(platform, (MethodCall call) async {
      if (call.method == 'restore') return saved;
      if (call.method == 'save')
        saved.addAll((call.arguments as Map).cast<String, dynamic>());
      return null;
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(platform, null);
    store.dispose();
  });

  test('启动恢复晚于退出时只接收设备偏好，不恢复旧账号和课表', () async {
    final restore = Completer<Json>();
    messenger.setMockMethodCallHandler(platform, (call) async {
      if (call.method == 'restore') return restore.future;
      return null;
    });
    final started = store.init();
    await store.logout();
    final at = now.millisecondsSinceEpoch;
    restore.complete({
      ...saved,
      'campus': 'qingshan',
      'snapshot': jsonEncode({
        'fetchedAt': at,
        'expiresAt': at + const Duration(days: 7).inMilliseconds,
        'result': {
          'lessons': <Json>[
            {'name': '旧账号课程'},
          ],
        },
      }),
    });
    await started;
    expect(store.campus, 'qingshan');
    expect(store.localAvailable, isTrue);
    expect(store.token, isEmpty);
    expect(store.localSaved, isFalse);
    expect(store.canRecoverLocal, isFalse);
    expect(store.schedule, isNull);
    expect(store.lessons, isEmpty);
    await store.ensureExamSchedule();
    expect(school.actions, isEmpty);
  });

  testWidgets('退出时成绩页撤掉旧结果与图表入口，不触发额外登录', (tester) async {
    await store.init();
    store.gradeCourses = <Json>[];
    await tester.pumpWidget(MaterialApp(home: AcademicQuery(store, 'grades')));
    await tester.pumpAndSettle();
    expect(find.byTooltip('图表统计'), findsOneWidget);
    await store.logout();
    await tester.pump();
    expect(find.byTooltip('图表统计'), findsNothing);
    expect(find.byTooltip('刷新成绩'), findsNothing);
    expect(school.actions, ['logout']);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('图表打开后切换账号，不继续显示旧统计', (tester) async {
    await store.init();
    store.gradeCourses = <Json>[];
    await tester.pumpWidget(MaterialApp(home: AcademicQuery(store, 'grades')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('图表统计'));
    await tester.pumpAndSettle();
    await store.logout();
    await tester.pumpAndSettle();
    expect(find.text('学校账号已切换，请返回重新查询。'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byTooltip('图表统计'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final lostMarker in [false, true]) {
    test('启动、恢复、倒计时、考试详情和成绩共用校验与查询，缺失标记 $lostMarker', () async {
      if (lostMarker) saved['token'] = '';
      final inspect = Completer<Json>();
      school.respond = (key) =>
          key == 'inspect' ? inspect.future : school.success(key);
      await store.init();
      final home = store.ensureExamSchedule();
      final repeat = store.ensureExamSchedule(resume: true);
      final exams = store.queryService('exams');
      final grades = store.academicResult('grades');
      await Future<void>.delayed(Duration.zero);
      expect(school.actions, [if (lostMarker) 'otp-status', 'inspect']);
      expect(store.syncingExams, isTrue);
      inspect.complete(await school.success('inspect'));
      await Future.wait<Object?>([home, repeat, exams, grades]);
      expect(store.token, 'local');
      expect(store.unifiedVerified, isTrue);
      expect(store.examSchedule?.single.name, '合成的期末考试');
      expect(store.schedule, isNotNull);
      expect(store.syncingExams, isFalse);
      await store.ensureExamSchedule(resume: true);
      await store.ensureExamSchedule();
      expect(
        school.actions,
        unorderedEquals([
          if (lostMarker) 'otp-status',
          'inspect',
          'schedule',
          'grades',
          'exams',
        ]),
      );
    });
  }

  test('冷启动没有账号时只保留直接登录入口，不发起学校请求', () async {
    saved.remove('token');
    saved['localSaved'] = false;
    await store.init();
    await store.ensureExamSchedule();
    await store.ensureExamSchedule(resume: true);
    expect(store.needsLogin, isTrue);
    expect(store.canSyncExams, isFalse);
    expect(school.actions, isEmpty);
  });

  test('网页账号不借用本机保存的其他身份查询', () async {
    saved['token'] = 'web';
    await store.init();
    await store.ensureExamSchedule();
    await expectLater(
      store.queryService('exams'),
      throwsA(isA<AcademicApiException>()),
    );
    expect(store.token, 'web');
    expect(school.actions, isEmpty);
  });

  test('缺失登录标记时校验令牌绑定状态，不能静默完成首次登录或发送验证码', () async {
    saved['token'] = '';
    school.respond = (key) async => key == 'otp-status'
        ? {'state': 'unregistered'}
        : await school.success(key);
    await store.init();
    await store.ensureExamSchedule();
    await store.ensureExamSchedule(resume: true);
    expect(store.loggedIn, isFalse);
    expect(store.needsVerification, isTrue);
    expect(school.actions, ['otp-status']);
  });

  for (final failure in [
    'credentials_rejected',
    'account_locked',
    'password_expired',
    'interactive_login_required',
    'mfa_required',
    'login_required',
    'retry_stopped',
  ]) {
    test('$failure 后通知和恢复前台都不会重复提交', () async {
      school.respond = (key) async {
        if (key == 'inspect') {
          throw FoundationException(
            failure == 'retry_stopped' ? 'network_timeout' : failure,
            '合成认证失败',
            details: failure == 'retry_stopped' ? {'retryStopped': true} : null,
          );
        }
        return school.success(key);
      };
      await store.init();
      await store.ensureExamSchedule();
      for (var i = 0; i < 6; i++) {
        await store.ensureExamSchedule(resume: true);
      }
      await store.loadAcademicOverview();
      expect(store.needsLogin, isTrue);
      expect(store.loginIssue, failure);
      expect(school.actions, ['inspect']);
      expect(store.examSchedule, isNull);
    });
  }

  test('断网不注销也不重放请求，显式重试同时恢复缺失的考试与课表', () async {
    school.respond = (key) async =>
        throw const FoundationException('network_error', '无网络');
    await store.init();
    await store.ensureExamSchedule();
    await store.ensureExamSchedule(resume: true);
    expect(school.actions, ['inspect']);
    expect(store.hasLocalAccess, isTrue);
    expect(store.examFailed, isTrue);
    expect(store.examSchedule, isNull);
    school.respond = null;
    await store.ensureExamSchedule(force: true);
    expect(school.actions, ['inspect', 'inspect', 'schedule', 'exams']);
    expect(store.examFailed, isFalse);
    expect(store.examSchedule, isNotEmpty);
  });

  for (final resume in [false, true]) {
    test('断网三次后在合理间隔恢复，不因离线永久停用。重新回到前台 $resume', () async {
      school.respond = (key) async =>
          throw const FoundationException('network_error', '无网络');
      await store.init();
      await store.ensureExamSchedule();
      for (final minutes in [1, 2]) {
        now = now.add(Duration(minutes: minutes));
        await store.ensureExamSchedule();
      }
      expect(school.actions, List.filled(3, 'inspect'));
      school.respond = null;
      final interval = Duration(minutes: resume ? 2 : 15);
      now = now.add(interval).subtract(const Duration(seconds: 1));
      await store.ensureExamSchedule(resume: resume);
      expect(school.actions, hasLength(3));
      now = now.add(const Duration(seconds: 1));
      await store.ensureExamSchedule(resume: resume);
      expect(school.actions.skip(3), ['inspect', 'schedule', 'exams']);
      expect(store.examSchedule, isNotEmpty);
      expect(store.schedule, isNotNull);
      await store.ensureExamSchedule(resume: true);
      expect(school.actions, hasLength(6));
    });
  }

  test('考试详情在 15 分钟后失效，回前台单独验证身份不重复查成绩或考试', () async {
    await store.init();
    await store.ensureExamSchedule();
    final first = store.currentExamResult;
    expect(first, isNotNull);
    school.actions.clear();
    now = now.add(const Duration(minutes: 3));
    await store.ensureExamSchedule(resume: true);
    expect(store.currentExamResult, same(first));
    expect(school.actions, ['inspect']);
    now = now.add(const Duration(minutes: 12));
    expect(store.currentExamResult, isNull);
    await store.ensureExamSchedule();
    expect(school.actions, ['inspect', 'exams']);
    expect(store.currentExamResult, isNot(same(first)));
  });

  test('取消同步或密码重试到上限，等待和进入前台都不重发登录', () async {
    for (final stopped in [false, true]) {
      final session = AcademicStore(foundation: school, now: () => now);
      addTearDown(session.dispose);
      school.actions.clear();
      school.respond = (key) async => throw FoundationException(
        stopped ? 'network_timeout' : 'cancelled',
        '已停止',
        details: stopped ? {'retryStopped': true} : null,
      );
      await session.init();
      await session.ensureExamSchedule();
      now = now.add(const Duration(hours: 1));
      await session.ensureExamSchedule();
      await session.ensureExamSchedule(resume: true);
      if (stopped) await session.ensureExamSchedule(force: true);
      expect(school.actions, ['inspect']);
    }
  });

  test('考试响应不完整时保留上一次结果，刷新成功才替换', () async {
    await store.init();
    await store.ensureExamSchedule();
    final before = store.examSchedule;
    school.respond = (key) async => key == 'exams'
        ? {
            'state': 'partial',
            'result': {'rows': []},
          }
        : await school.success(key);
    await store.ensureExamSchedule(force: true);
    expect(store.examFailed, isTrue);
    expect(store.examSchedule, same(before));
    school.respond = (key) async => key == 'exams'
        ? {
            'state': 'complete',
            'result': {'rows': []},
          }
        : await school.success(key);
    await store.ensureExamSchedule(force: true);
    expect(store.examFailed, isFalse);
    expect(store.examSchedule, isEmpty);
  });

  test('清除时延迟返回的课表和下次冷启动都不能恢复，考试独立更新', () async {
    final schedule = Completer<Json>();
    school.respond = (key) =>
        key == 'schedule' ? schedule.future : school.success(key);
    await store.init();
    final home = store.ensureExamSchedule();
    await Future<void>.delayed(Duration.zero);
    expect(school.actions, contains('schedule'));
    await store.clearSchedule();
    schedule.complete(await school.success('schedule'));
    await home;
    expect(store.schedule, isNull);
    expect(store.examSchedule, isNotEmpty);
    expect(saved['snapshot'], '');
    final next = AcademicStore(foundation: school);
    addTearDown(next.dispose);
    await next.init();
    await next.ensureExamSchedule();
    expect(school.actions.where((key) => key == 'schedule'), hasLength(1));
    expect(next.examSchedule, isNotEmpty);
    await next.academicResult('schedule');
    expect(saved['scheduleCleared'], false);
  });

  for (final missing in [false, true]) {
    test('退出时存在迟到的恢复结果，重启仍应保持退出，缺失标记 $missing', () async {
      if (missing) saved['token'] = '';
      final inspect = Completer<Json>();
      school.respond = (key) =>
          key == 'inspect' ? inspect.future : school.success(key);
      await store.init();
      final home = store.ensureExamSchedule();
      await Future<void>.delayed(Duration.zero);
      await store.logout();
      inspect.complete(await school.success('inspect'));
      await home;
      expect(store.loggedIn, isFalse);
      expect(store.examSchedule, isNull);
      // Simulate secure storage being momentarily unavailable during sign out.
      saved['localSaved'] = true;
      final next = AcademicStore(foundation: school);
      addTearDown(next.dispose);
      await next.init();
      await next.ensureExamSchedule(resume: true);
      expect(next.loggedIn, isFalse);
      expect(school.actions, [if (missing) 'otp-status', 'inspect', 'logout']);
    });
  }

  testWidgets('详情退出不取消共用的首页登录，重进使用刚同步的考试结果', (t) async {
    final delayed = Completer<Json>();
    school.respond = (key) =>
        key == 'inspect' ? delayed.future : school.success(key);
    await store.init();
    final home = store.ensureExamSchedule();
    Widget page() =>
        MaterialApp(home: FoundationResourcePage(store, 'exams', '考试安排'));
    await t.pumpWidget(page());
    await t.pump(const Duration(milliseconds: 50));
    expect(school.actions, ['inspect']);
    await t.pumpWidget(const SizedBox.shrink());
    expect(school.cancellations, 0);
    delayed.complete(await school.success('inspect'));
    await t.pumpAndSettle();
    await home;
    expect(store.examSchedule?.single.name, '合成的期末考试');
    expect(school.actions.where((x) => x == 'exams'), hasLength(1));
    await t.pumpWidget(page());
    await t.pumpAndSettle();
    expect(find.text('合成的期末考试'), findsOneWidget);
    expect(school.actions.where((x) => x == 'exams'), hasLength(1));
    await t.tap(find.byIcon(Icons.refresh));
    await t.pumpAndSettle();
    expect(school.actions.where((x) => x == 'exams'), hasLength(2));
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('考试查到一半校方要求登录，只接续一次，取消后可以返回', (t) async {
    school.respond = (key) async {
      if (key == 'exams')
        throw const FoundationException('authentication_required', '教务会话过期');
      return school.success(key);
    };
    await store.init();
    await t.pumpWidget(
      MaterialApp(home: FoundationResourcePage(store, 'exams', '考试安排')),
    );
    await t.pumpAndSettle();
    expect(find.byType(LocalAcademicLogin), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byType(LocalAcademicLogin), findsNothing);
    expect(school.actions.where((x) => x == 'exams'), hasLength(1));
    await store.ensureExamSchedule(resume: true);
    expect(school.actions.where((x) => x == 'inspect'), hasLength(1));
    await t.pumpWidget(const SizedBox.shrink());
  });

  test('首次登录只有课表断网，联网后补上课表，考试不重查', () async {
    saved.addAll({'token': '', 'localSaved': false});
    var offline = true;
    school.respond = (key) async {
      if (offline && key == 'schedule') {
        throw const FoundationException('network_error', '临时断网');
      }
      return school.success(key);
    };
    await store.init();
    await store.loginLocal('synthetic', 'offline-only');
    await store.ensureExamSchedule();
    await Future<void>.delayed(Duration.zero);
    expect(store.examSchedule, isNotEmpty);
    expect(store.schedule, isNull);
    expect(school.actions.where((x) => x == 'schedule'), hasLength(1));
    offline = false;
    now = now.add(const Duration(minutes: 2));
    await store.ensureExamSchedule();
    expect(store.schedule, isNotNull);
    expect(school.actions.where((x) => x == 'schedule'), hasLength(2));
    expect(school.actions.where((x) => x == 'exams'), hasLength(1));
    expect(school.actions.where((x) => x == 'login'), hasLength(1));
  });

  testWidgets('手动同步课表时才过期，直接接到登录页，取消后不再弹', (t) async {
    await t.runAsync(() async => await nativeData);
    await store.init();
    school.respond = (key) async {
      if (key == 'schedule') {
        throw const FoundationException('authentication_required', '教务会话过期');
      }
      return school.success(key);
    };
    await t.pumpWidget(MaterialApp(home: Scaffold(body: WeekPage(store))));
    await t.pumpAndSettle();
    await t.tap(find.text('同步课表').first);
    await t.pumpAndSettle();
    expect(find.byType(LocalAcademicLogin), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byType(LocalAcademicLogin), findsNothing);
    expect(school.actions.where((x) => x == 'schedule'), hasLength(1));
    await t.pumpWidget(const SizedBox.shrink());
  });

  test('查询其他学期时不会覆盖首页的默认考试', () async {
    await store.init();
    await store.ensureExamSchedule();
    final cached = store.currentExamResult;
    expect(cached, isNotNull);
    school.respond = (key) async => {
      'state': 'complete',
      'result': {'rows': <Json>[]},
    };
    final another = await store.queryService(
      'exams',
      options: {'termID': '2020-2021-1'},
    );
    expect(another['rows'], isEmpty);
    expect(store.currentExamResult, same(cached));
    expect(store.examSchedule?.single.name, '合成的期末考试');
    await store.logout();
    expect(store.currentExamResult, isNull);
    expect(store.examSchedule, isNull);
  });

  test('故障后恢复自己的会话，考试不被刚才失败的查询冷却时间挡住', () async {
    await store.init();
    school.respond = (key) async {
      if (key == 'exams')
        throw const FoundationException('login_required', '需要本人登录');
      return school.success(key);
    };
    await store.ensureExamSchedule();
    expect(store.needsLogin, isTrue);
    school.respond = null;
    await store.resumeLocalLogin();
    await store.ensureExamSchedule();
    await Future<void>.delayed(Duration.zero);
    expect(store.examSchedule?.single.name, '合成的期末考试');
    expect(school.actions.where((x) => x == 'exams'), hasLength(2));
  });

  test('加密存储暂时不可用会重读，凭据确实删除不触发登录', () async {
    saved['localSaved'] = false;
    saved['localReadFailed'] = true;
    school.respond = (key) async =>
        throw const FoundationException('platform_failed', '合成设备仍未解锁');
    await store.init();
    expect(store.loggedIn, isFalse);
    await store.ensureExamSchedule();
    expect(school.actions, ['otp-status']);
    expect(store.examSchedule, isNull);
    school.respond = null;
    await store.ensureExamSchedule(force: true);
    expect(store.hasLocalAccess, isTrue);
    expect(store.examSchedule, isNotEmpty);
    expect(school.actions, [
      'otp-status',
      'otp-status',
      'inspect',
      'schedule',
      'exams',
    ]);
    saved.remove('localReadFailed');
    final deleted = AcademicStore(foundation: school);
    addTearDown(deleted.dispose);
    await deleted.init();
    await deleted.ensureExamSchedule();
    expect(deleted.loggedIn, isFalse);
    expect(school.actions, hasLength(5));
  });

  test('缺少登录标记但有旧缓存时退出仍清空本机教务记录', () async {
    saved['token'] = '';
    await store.init();
    await store.saveSchedule({'lessons': <Json>[]});
    await store.logout();
    expect(store.schedule, isNull);
    expect(saved['snapshot'], '');
    expect(saved['pauseSchoolLogin'], true);
  });

  testWidgets('考试有记录但时间未给出时不能显示暂无考试', (t) async {
    await store.init();
    await store.ensureExamSchedule();
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeExamAgenda(
            now: DateTime.now(),
            exams: store.examSchedule,
            syncing: false,
          ),
        ),
      ),
    );
    expect(find.text('1 场考试时间待确认'), findsOneWidget);
    expect(find.text('近两周暂无考试'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });

  test('查询返回无课程信息的异常记录不覆盖缓存', () async {
    await store.init();
    await store.ensureExamSchedule();
    final before = store.examSchedule;
    school.respond = (key) async => {
      'state': 'complete',
      'result': {
        'rows': [
          {'unexpected': true},
        ],
      },
    };
    await store.ensureExamSchedule(force: true);
    expect(store.examSchedule, same(before));
    expect(store.examFailed, isTrue);
  });

  testWidgets('未登录的倒计时可以直接登录，取消后仍能添加，不把缺失的教务数据当零门', (t) async {
    t.view.physicalSize = const Size(960, 1800);
    t.view.devicePixelRatio = 3;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    saved.addAll({'token': '', 'localSaved': false});
    await store.init();
    await t.pumpWidget(MaterialApp(home: CountdownPage(store: store)));
    await t.pumpAndSettle();
    expect(find.text('0 门待考'), findsNothing);
    expect(find.text('添加倒计时'), findsOneWidget);
    expect(school.actions, isEmpty);
    await t.tap(find.text('登录同步教务考试'));
    await t.pumpAndSettle();
    expect(find.byType(LocalAcademicLogin), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byType(LocalAcademicLogin), findsNothing);
    expect(find.text('添加倒计时'), findsOneWidget);
    expect(school.actions.where((key) => key == 'exams'), isEmpty);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('倒计时同步中的等待、失败和重试共用首页请求，只有校方确认空列表才显示零门', (t) async {
    final first = Completer<Json>();
    school.respond = (key) =>
        key == 'exams' ? first.future : school.success(key);
    await store.init();
    final home = store.ensureExamSchedule();
    await t.pumpWidget(MaterialApp(home: CountdownPage(store: store)));
    await t.pump(const Duration(milliseconds: 50));
    expect(find.text('0 门待考'), findsNothing);
    await t.pump(const Duration(milliseconds: 650));
    await t.pumpAndSettle();
    expect(find.text('正在同步考试安排…'), findsOneWidget);
    expect(find.text('0 门待考'), findsNothing);
    expect(school.actions.where((key) => key == 'exams'), hasLength(1));
    first.completeError(const FoundationException('network_error', '网络不可用'));
    await t.pumpAndSettle();
    await home;
    expect(find.text('0 门待考'), findsNothing);
    school.respond = (key) async => key == 'exams'
        ? {
            'state': 'complete',
            'result': {'rows': <Json>[]},
          }
        : await school.success(key);
    await t.tap(find.text('重试同步教务考试'));
    await t.pumpAndSettle();
    expect(find.text('0 门待考'), findsOneWidget);
    expect(school.actions.where((key) => key == 'exams'), hasLength(2));
    final refreshed = Completer<Json>();
    school.respond = (key) =>
        key == 'exams' ? refreshed.future : school.success(key);
    final refresh = store.ensureExamSchedule(force: true);
    await t.pumpAndSettle();
    expect(store.syncingExams, isTrue);
    expect(find.byType(SchoolOperationStatus), findsOneWidget);
    expect(find.text('0 门待考'), findsNothing);
    await t.pump(const Duration(milliseconds: 620));
    await t.pumpAndSettle();
    expect(find.text('0 门待考'), findsNothing);
    expect(find.text('正在同步考试安排…'), findsOneWidget);
    refreshed.complete(await school.success('exams'));
    await t.pumpAndSettle();
    await refresh;
    expect(find.text('1 门时间待确认'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('从倒计时登录后自动补齐教务考试，待定场次不计为零', (t) async {
    saved.addAll({'token': '', 'localSaved': false});
    await t.pumpWidget(MaterialApp(home: CountdownPage(store: store)));
    await t.pumpAndSettle();
    await t.tap(find.text('登录同步教务考试'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, 'offline-student');
    await t.enterText(find.byType(TextField).last, 'offline-password');
    await t.ensureVisible(find.text('登录并保存'));
    await t.tap(find.text('登录并保存'));
    await t.pumpAndSettle();
    expect(find.byType(LocalAcademicLogin), findsNothing);
    expect(find.text('0 门待考'), findsNothing);
    expect(find.text('1 门时间待确认'), findsOneWidget);
    expect(find.text('合成的期末考试'), findsOneWidget);
    expect(school.actions.where((key) => key == 'exams'), hasLength(1));
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('首页旧考试列表为空，正在刷新时不提前说近期无考试', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeExamAgenda(
            now: DateTime.now(),
            exams: const [],
            syncing: true,
          ),
        ),
      ),
    );
    expect(find.text('近两周暂无考试'), findsNothing);
    await t.pump(const Duration(milliseconds: 550));
    expect(find.text('正在同步考试安排…'), findsOneWidget);
  });

  test('旧考试入口和配色合并到倒计时，保留位置，优先保留已设的倒计时配色', () {
    final design = WikiDesign.restore("""{
      "dock": ["home","/study/exams","wallet","/tools/countdown","profile"],
      "areas": {
        "dock:/study/exams": {"accent": 123456},
        "tool:/study/exams": {"accent": 654321},
        "tool:/tools/countdown": {"accent": 112233}
      }
    }""");
    expect(design.dock.ids, ['home', '/tools/countdown', 'wallet', 'profile']);
    expect(DockOrder.catalog, isNot(contains('/study/exams')));
    expect(design.style('dock:/tools/countdown').accent, 123456);
    expect(design.style('tool:/tools/countdown').accent, 112233);
  });

  testWidgets('提醒读取异常仍可查看和刷新教务考试，修复后不会覆盖个人提醒', (t) async {
    var corrupt = true;
    messenger.setMockMethodCallHandler(platform, (call) async {
      if (call.method == 'restore') return saved;
      if (call.method == 'loadCountdowns') {
        return corrupt
            ? 'broken'
            : '[{"name":"个人提醒","startsAt":1900000000000,"note":""}]';
      }
      return null;
    });
    await store.init();
    await t.pumpWidget(MaterialApp(home: CountdownPage(store: store)));
    await t.pumpAndSettle();
    expect(find.text('合成的期末考试'), findsOneWidget);
    expect(find.text('重新读取倒计时'), findsOneWidget);
    expect(find.byTooltip('添加倒计时'), findsNothing);
    corrupt = false;
    await t.tap(find.byTooltip('刷新考试'));
    await t.pumpAndSettle();
    expect(find.text('个人提醒'), findsOneWidget);
    expect(find.text('合成的期末考试'), findsOneWidget);
    expect(school.examRequests, hasLength(2));
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('倒计时切换学期和类别，保留默认首页、失败时的记录和已选条件，退出清空', (t) async {
    t.view.physicalSize = const Size(320, 820);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    const term = '2026-2027-1', old = '2025-2026-2';
    var fail = false;
    final hold = Completer<void>();
    school.respond = (key) async {
      if (key != 'exams') return school.success(key);
      final options = school.examRequests.last;
      if (fail) throw const FoundationException('network_error', '网络超时');
      final semester = options['termID'] ?? term;
      final category = options['categoryID'] ?? '';
      if (category == 'final') await hold.future;
      return <String, dynamic>{
        'state': 'complete',
        'result': {
          'controls': [
            {
              'key': 'termID',
              'value': semester,
              'options': [
                for (final s in [term, old]) {'value': s, 'label': s},
              ],
            },
            {
              'key': 'categoryID',
              'value': category,
              'options': [
                {'value': '', 'label': '全部类别'},
                {'value': 'final', 'label': '期末考试'},
              ],
            },
          ],
          'rows': [
            {
              'title': semester == term
                  ? '默认课程'
                  : category == ''
                  ? '上学期考试'
                  : '筛选后的考试',
              'fields': [
                {'name': '场地', 'value': '合成教室'},
                {'name': '周次', 'value': '17'},
                {'name': '星期', 'value': '三'},
                {'name': '节次', 'value': '3-4'},
                {'name': '课程编号', 'value': 'CS-101'},
              ],
            },
          ],
        },
      };
    };
    await store.init();
    await t.pumpWidget(MaterialApp(home: CountdownPage(store: store)));
    await t.pumpAndSettle();
    expect(find.text('默认课程'), findsOneWidget);
    expect(find.text('第 17 周'), findsOneWidget);
    expect(find.text('星期 三'), findsOneWidget);
    expect(find.text('3-4 节'), findsOneWidget);
    expect(find.text('课程编号 CS-101'), findsOneWidget);
    Future<void> choose(String key, String value) async {
      await t.tap(find.byKey(ValueKey('exam-filter-$key')));
      await t.pumpAndSettle();
      await t.tap(find.text(value).last);
      await t.pump(const Duration(milliseconds: 300));
      await t.pump();
    }

    await choose('termID', old);
    await t.pumpAndSettle();
    expect(find.text('上学期考试'), findsOneWidget);
    expect(store.examSchedule!.single.name, '默认课程');
    await choose('categoryID', '期末考试');
    expect(find.text('上学期考试'), findsOneWidget);
    expect(school.examRequests.last, {'termID': old, 'categoryID': 'final'});
    await t.tap(find.byTooltip('刷新考试'));
    expect(school.examRequests, hasLength(3));
    hold.complete();
    await t.pumpAndSettle();
    expect(find.text('筛选后的考试'), findsOneWidget);
    fail = true;
    await t.tap(find.byTooltip('刷新考试'));
    await t.pumpAndSettle();
    expect(find.text('考试查询失败，请重试'), findsOneWidget);
    expect(find.text('筛选后的考试'), findsOneWidget);
    expect(school.examRequests.last, {'termID': old, 'categoryID': 'final'});
    expect(store.examSchedule!.single.name, '默认课程');
    await store.logout();
    await t.pumpAndSettle();
    expect(find.text('筛选后的考试'), findsNothing);
    expect(find.text(old), findsNothing);
    expect(find.text('登录同步教务考试'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('旧考试链接连点仅打开一份倒计时，游客可用提醒，主动同步才登录', (t) async {
    t.view.physicalSize = const Size(1080, 2376);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    saved['localSaved'] = false;
    saved['token'] = '';
    await store.init();
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => openNative(
                context,
                store,
                '/study/exams',
                '考试安排',
                selectTab: (_) {},
              ),
              child: const Text('查看考试'),
            ),
          ),
        ),
      ),
    );
    final tap = t
        .widget<TextButton>(find.widgetWithText(TextButton, '查看考试'))
        .onPressed!;
    tap();
    tap();
    await t.pumpAndSettle();
    expect(find.byType(CountdownPage), findsOneWidget);
    expect(find.byType(LocalAcademicLogin), findsNothing);
    expect(find.text('添加倒计时'), findsOneWidget);
    final login = t
        .widget<TextButton>(find.widgetWithText(TextButton, '登录同步教务考试'))
        .onPressed!;
    login();
    login();
    await t.pumpAndSettle();
    expect(find.byType(LocalAcademicLogin), findsOneWidget);
    expect(find.byType(FoundationResourcePage), findsNothing);
    expect(school.actions, ['passkey-status']);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byType(LocalAcademicLogin), findsNothing);
    expect(find.text('登录同步教务考试'), findsOneWidget);
    await t.tap(find.text('登录同步教务考试'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, 'demo');
    await t.enterText(find.byType(TextField).last, 'synthetic');
    await t.tap(find.text('登录并保存'));
    await t.pumpAndSettle();
    expect(find.byType(LocalAcademicLogin), findsNothing);
    expect(find.byType(CountdownPage), findsOneWidget);
    expect(find.text('合成的期末考试'), findsOneWidget);
    expect(school.actions.where((key) => key == 'login'), hasLength(1));
    expect(school.actions.where((key) => key == 'exams'), hasLength(1));
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('查看考试'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
