import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/local_academic.dart';
import 'package:wust_wiki/school_key_reminder.dart';
import 'package:wust_wiki/foundation/client.dart';
import 'package:wust_wiki/foundation/transport.dart';
import 'package:wust_wiki/foundation/academic_parsers.dart';
import 'package:wust_wiki/grade_results.dart';
import 'package:wust_wiki/week.dart';
import 'foundation/academic_fixtures.dart';

class FakeFoundation implements FoundationApi {
  FakeFoundation(this.handler, {this.savedKey = true, this.savedOtp = true});
  bool savedKey, savedOtp;
  int? remindAt;
  final Future<Json> Function(Json) handler;
  @override
  Future<Json> request(Json input) {
    if (input['action'] == 'otp' && savedOtp) {
      return Future.value({'state': 'bound', 'registered': true});
    }
    if (input['action'] == 'passkey' &&
        {'status', 'reminder'}.contains(input['command'])) {
      return Future.value({
        'state': 'ready',
        'registered': savedKey,
        'enabled': savedKey,
        'account': 'synthetic-account',
        if (remindAt != null) 'remindAt': remindAt,
      });
    }
    return handler(input);
  }

  @override
  void cancel() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  late FakeFoundation foundation;
  var failLogin = false;
  setUp(() {
    calls.clear();
    failLogin = false;
    foundation = FakeFoundation((input) async {
      if (failLogin) throw const FoundationException('query_failed', '合成登录失败');
      calls.add(MethodCall('academic', input));
      final query = input['action'] == 'query';
      return {
        'academicVerified': true,
        'state': query ? 'complete' : 'authenticated',
        if (query)
          'result': {
            if (input['resource'] == 'schedule') 'lessons': <Json>[],
            if (input['resource'] == 'grades')
              'courses': <Json>[
                {'name': '合成课程', 'score': 93},
              ],
            'rows': [
              {
                'title': '合成考试',
                'fields': [
                  {'name': '场地', 'value': '测试教室'},
                ],
              },
            ],
          },
      };
    });
    messenger.setMockMethodCallHandler(platform, (call) async {
      calls.add(call);
      if (call.method == 'restore')
        return {'localAvailable': true, 'localSaved': true, 'token': 'local'};
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(platform, null));

  test('后台恢复期间成绩和考试查询等待同一次学校复核', () async {
    final inspection = Completer<Json>();
    final actions = <String>[];
    final store = AcademicStore(
      foundation: FakeFoundation((input) async {
        actions.add(
          input['action'] == 'query'
              ? input['resource'] as String
              : input['action'] as String,
        );
        if (input['action'] == 'inspect') return inspection.future;
        return {
          'state': 'complete',
          'result': {
            if (input['resource'] == 'grades') 'courses': <Json>[],
            if (input['resource'] == 'exams') 'rows': <Json>[],
          },
        };
      }),
    );
    addTearDown(store.dispose);
    await store.init();
    final restore = store.restoreLocalSession();
    final grades = store.academicResult('grades');
    final exams = store.queryService('exams');
    final repeatedResume = store.restoreLocalSession();
    await Future<void>.delayed(Duration.zero);
    expect(actions, ['inspect']);
    inspection.complete({'state': 'authenticated', 'unifiedVerified': true});
    await Future.wait<Object?>([restore, grades, exams, repeatedResume]);
    expect(actions.where((action) => action == 'inspect'), hasLength(1));
    expect(actions, containsAll(['grades', 'exams']));
    expect(store.unifiedVerified, true);
  });

  test('后台学校复核失败时不抢先发起成绩查询，允许下次重试', () async {
    final inspection = Completer<Json>();
    var inspections = 0, queries = 0;
    final store = AcademicStore(
      foundation: FakeFoundation((input) async {
        if (input['action'] == 'inspect') {
          inspections++;
          return inspection.future;
        }
        queries++;
        return {
          'state': 'complete',
          'result': {'courses': <Json>[]},
        };
      }),
    );
    addTearDown(store.dispose);
    await store.init();
    final failure = throwsA(
      isA<AcademicApiException>().having(
        (error) => error.code,
        'code',
        'network_timeout',
      ),
    );
    final restore = expectLater(store.restoreLocalSession(), failure);
    final grades = expectLater(store.academicResult('grades'), failure);
    inspection.completeError(
      const FoundationException('network_timeout', '合成网络超时'),
    );
    await Future.wait([restore, grades]);
    expect(inspections, 1);
    expect(queries, 0);
    expect(store.loggedIn, true);
  });

  test('退出账号后迟到的后台复核结果不能恢复已登录状态', () async {
    final inspection = Completer<Json>();
    final store = AcademicStore(
      foundation: FakeFoundation((_) => inspection.future),
    );
    addTearDown(store.dispose);
    await store.init();
    final restored = expectLater(
      store.restoreLocalSession(),
      throwsA(
        isA<AcademicApiException>().having(
          (error) => error.code,
          'code',
          'cancelled',
        ),
      ),
    );
    await store.remember('', 0);
    inspection.complete({'state': 'authenticated', 'unifiedVerified': true});
    await restored;
    expect(store.loggedIn, false);
    expect(store.unifiedVerified, false);
  });

  testWidgets('绑定 OTP 前中断重启不恢复成已登录，可续接保存的会话', (tester) async {
    messenger.setMockMethodCallHandler(platform, (call) async {
      if (call.method == 'restore')
        return {'localAvailable': true, 'localSaved': true, 'token': ''};
      return null;
    });
    final requests = <String>[];
    final store = AcademicStore(
      foundation: FakeFoundation((input) async {
        requests.add(input['action'] as String);
        if (input['action'] == 'otp')
          return {
            'state': 'verification',
            'methods': ['phone'],
          };
        return {'state': 'authenticated', 'unifiedVerified': true};
      }, savedOtp: false),
    );
    await store.init();
    expect(store.loggedIn, false);
    await tester.pumpWidget(
      MaterialApp(
        home: LocalAcademicLogin(store, onLegacy: () {}, onClose: () {}),
      ),
    );
    await tester.tap(find.text('恢复已保存的登录'));
    await tester.pumpAndSettle();
    expect(store.loggedIn, false);
    expect(find.text('绑定安全令牌'), findsOneWidget);
    expect(requests, ['inspect', 'otp']);
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });

  for (final enable in [false, true]) {
    testWidgets('校内首次登录必须绑定 OTP，${enable ? '主动启用后才登记密钥' : '可稍后登记密钥'}', (
      tester,
    ) async {
      final actions = <String>[];
      var now = DateTime(2026, 12, 5, 12);
      late FakeFoundation native;
      native = FakeFoundation(
        (input) async {
          final action = input['action'] as String;
          actions.add(
            action == 'passkey'
                ? input['command'] as String
                : action == 'otp'
                ? 'otp-${input['command']}'
                : action,
          );
          if (action == 'otp') {
            if (input['command'] == 'verify') {
              expect(input['code'], '654321');
              native.savedOtp = true;
              return {'state': 'bound', 'registered': true};
            }
            return {
              'state': 'verification',
              'setup': true,
              'enrollment': true,
              'methods': ['phone'],
              if (input['command'] == 'send') 'retryAfter': 60,
            };
          }
          if (action == 'passkey') {
            if (input['command'] == 'verify') {
              expect(input['method'], 'phone');
              expect(input['code'], '123456');
              native.savedKey = true;
              return {'state': 'registered', 'registered': true};
            }
            return {
              'state': 'verification',
              'methods': ['phone'],
            };
          }
          return {
            'state': action == 'query' ? 'complete' : 'authenticated',
            if (action == 'query')
              'result': {
                if (input['resource'] == 'schedule') 'lessons': <Json>[],
                if (input['resource'] == 'grades') 'courses': <Json>[],
              },
          };
        },
        savedKey: false,
        savedOtp: false,
      );
      final store = AcademicStore(foundation: native);
      native.remindAt = now
          .add(const Duration(minutes: 3))
          .millisecondsSinceEpoch;
      await store.init();
      await tester.pumpWidget(
        MaterialApp(
          home: SchoolKeyReminder(
            store,
            now: () => now,
            child: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          LocalAcademicLogin(store, onLegacy: () {}),
                    ),
                  ),
                  child: const Text('打开学校登录'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('打开学校登录'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'synthetic-account');
      await tester.enterText(find.byType(TextField).last, 'synthetic-password');
      await tester.tap(find.text('登录并保存'));
      await tester.pumpAndSettle();
      expect(store.loggedIn, false);
      expect(find.text('绑定安全令牌'), findsOneWidget);
      expect(actions, ['login', 'otp-begin']);
      await tester.tap(find.text('发送验证码'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '654321');
      await tester.tap(find.text('绑定并登录'));
      await tester.pumpAndSettle();
      expect(store.loggedIn, true);
      expect(find.text('打开学校登录'), findsOneWidget);
      expect(find.text('学校统一认证'), findsNothing);
      expect(find.text('本机免密登录'), findsNothing);
      now = now.add(const Duration(minutes: 3));
      await tester.pump(const Duration(minutes: 3));
      await tester.pumpAndSettle();
      expect(find.text('本机免密登录'), findsOneWidget);
      expect(actions, [
        'login',
        'otp-begin',
        'otp-send',
        'otp-verify',
        'query',
        'query',
      ]);
      expect(store.schedule, isNotNull);
      expect(store.gradeCourses, isNotNull);
      if (!enable) {
        await tester.tap(find.text('稍后'));
        await tester.pumpAndSettle();
        expect(find.text('本机免密登录'), findsNothing);
        expect(actions, [
          'login',
          'otp-begin',
          'otp-send',
          'otp-verify',
          'query',
          'query',
        ]);
        expect(store.loggedIn, true);
      } else {
        await tester.tap(find.text('启用'));
        await tester.pumpAndSettle();
        expect(find.text('学校需要验证身份，完成后自动继续'), findsOneWidget);
        expect(actions.contains('send'), false);
        await tester.enterText(find.byType(TextField).last, '123456');
        await tester.tap(find.text('验证并继续'));
        await tester.pumpAndSettle();
        expect(store.loggedIn, true);
        expect(find.text('打开学校登录'), findsOneWidget);
        expect(actions.where({'register', 'verify'}.contains).toList(), [
          'register',
          'verify',
        ]);
      }
      await tester.pumpWidget(const SizedBox());
      store.dispose();
    });
  }

  for (final resource in ['schedule', 'grades', 'credits']) {
    testWidgets('$resource 认证可取消，失败后重试成功回到原任务', (tester) async {
      await tester.runAsync(() async => await nativeData);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      messenger.setMockMethodCallHandler(
        platform,
        (call) async =>
            call.method == 'restore' ? {'localAvailable': true} : null,
      );
      var logins = 0;
      final queries = <String>[];
      final store = AcademicStore(
        foundation: FakeFoundation((input) async {
          if (input['action'] == 'login') {
            if (++logins == 1)
              throw const FoundationException('query_failed', '模拟请求失败');
            return {
              'state': 'authenticated',
              'unifiedVerified': true,
              'academicVerified': true,
            };
          }
          final query = input['resource'] as String;
          if (query == 'credits' && logins == 0) {
            throw const FoundationException('login_required', '登录后查看主修进度');
          }
          queries.add(query);
          return {
            'state': 'complete',
            'result': switch (query) {
              'credits' => parseAcademicCredits(academicCreditsFixture()),
              'schedule' => {'lessons': <Json>[]},
              'grades' => {
                'courses': <Json>[
                  {'name': '合成课程', 'score': 93, 'term': academicTerm},
                ],
              },
              _ => throw StateError(query),
            },
          };
        }),
      );
      addTearDown(store.dispose);
      await store.init();
      final page = switch (resource) {
        'schedule' => Scaffold(
          body: ListenableBuilder(
            listenable: store,
            builder: (_, _) => WeekPage(store),
          ),
        ),
        'grades' => AcademicQuery(store, 'grades'),
        _ => FoundationResourcePage(store, 'credits', '主修进度'),
      };
      await tester.pumpWidget(MaterialApp(home: page));
      await tester.pumpAndSettle();
      Future<void> login() async {
        await tester.tap(
          find.text(resource == 'schedule' ? '登录并同步课表' : '学校统一认证'),
        );
        await tester.pumpAndSettle();
        expect(find.byType(LocalAcademicLogin), findsOneWidget);
        expect(find.textContaining('密码在本机加密保存'), findsOneWidget);
      }

      await login();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(LocalAcademicLogin), findsNothing);
      expect(logins, 0);
      await login();
      await tester.enterText(find.byType(TextField).first, 'synthetic-account');
      await tester.enterText(find.byType(TextField).last, 'synthetic-password');
      await tester.ensureVisible(find.text('登录并保存'));
      await tester.tap(find.text('登录并保存'));
      await tester.pumpAndSettle();
      expect(find.text('模拟请求失败'), findsOneWidget);
      expect(logins, 1);
      await tester.ensureVisible(find.text('登录并保存'));
      await tester.tap(find.text('登录并保存'));
      await tester.pumpAndSettle();
      expect(logins, 2);
      expect(find.byType(LocalAcademicLogin), findsNothing);
      expect(queries.where((value) => value == resource), hasLength(1));
      if (resource == 'schedule') expect(find.text('本学期暂无排课'), findsOneWidget);
      if (resource == 'grades')
        expect(find.byType(GradeResults), findsOneWidget);
      if (resource == 'credits') expect(find.text('完成概览'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('首次登录说明耗时，慢请求期间保留当前步骤与取消入口', (tester) async {
    final pending = Completer<Json>();
    final store = AcademicStore(
      foundation: FakeFoundation((_) => pending.future),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: LocalAcademicLogin(store, onLegacy: () {}, onClose: () {}),
      ),
    );
    expect(find.textContaining('首次登录可能较慢'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'synthetic-account');
    await tester.enterText(find.byType(TextField).last, 'synthetic-password');
    await tester.tap(find.text('登录并保存'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('正在登录统一认证'), findsOneWidget);
    expect(find.textContaining('已等待'), findsOneWidget);
    expect(find.text('取消登录'), findsOneWidget);
    pending.completeError(const FoundationException('cancelled', '已取消登录'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });

  testWidgets('学校已绑定但本机没有令牌时，直接以短信验证为主要操作', (tester) async {
    final actions = <Json>[];
    final store = AcademicStore(
      foundation: FakeFoundation((input) async {
        actions.add(input);
        throw const FoundationException(
          'mfa_required',
          '请完成校外验证',
          details: {
            'enrollment': false,
            'hasToken': false,
            'phone': '138****0000',
            'smsSent': false,
            'automatic': false,
            'retryAfter': 0,
          },
        );
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: LocalAcademicLogin(store, onLegacy: () {}, onClose: () {}),
      ),
    );
    await tester.enterText(find.byType(TextField).first, 'synthetic-account');
    await tester.enterText(find.byType(TextField).last, 'synthetic-password');
    await tester.tap(find.text('登录并保存'));
    await tester.pumpAndSettle();
    expect(find.text('6 位动态码'), findsNothing);
    expect(find.text('令牌丢失？短信验证'), findsNothing);
    final send = find.widgetWithText(FilledButton, '发送验证码');
    expect(send, findsOneWidget);
    expect(actions, hasLength(1));
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(actions.last['action'], 'mfa-send-code');
    expect(actions.last['recover'], true);
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });

  testWidgets('校外首次绑定保留会话，短信完成后自动加载课表和成绩', (tester) async {
    final actions = <String>[];
    final store = AcademicStore(
      foundation: FakeFoundation((input) async {
        actions.add(input['action'] as String);
        if (input['action'] == 'login') {
          throw const FoundationException(
            'mfa_required',
            '请完成校外验证',
            details: {
              'enrollment': true,
              'phone': '138****0000',
              'smsSent': false,
              'retryAfter': 0,
            },
          );
        }
        if (input['action'] == 'mfa-send-code')
          return {
            'prompt': {
              'enrollment': true,
              'phone': '138****0000',
              'smsSent': true,
              'retryAfter': 120,
            },
          };
        if (input['action'] == 'mfa-complete') {
          expect(input['smsCode'], '123456');
          return {
            'state': 'authenticated',
            'unifiedVerified': true,
            'username': 'synthetic-account',
          };
        }
        return {
          'state': 'complete',
          'result': {'lessons': <Json>[], 'courses': <Json>[]},
        };
      }, savedKey: false),
    );
    var closed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: LocalAcademicLogin(
          store,
          onLegacy: () {},
          onClose: () => closed = true,
        ),
      ),
    );
    await tester.enterText(find.byType(TextField).first, 'synthetic-account');
    await tester.enterText(find.byType(TextField).last, 'synthetic-password');
    await tester.tap(find.text('登录并保存'));
    await tester.pumpAndSettle();
    expect(find.text('绑定安全令牌'), findsOneWidget);
    expect(find.text('统一认证密码'), findsNothing);
    await tester.tap(find.text('发送验证码'));
    await tester.pumpAndSettle();
    expect(find.textContaining('s').evaluate(), isNotEmpty);
    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.text('绑定并登录'));
    await tester.pumpAndSettle();
    expect(closed, true);
    expect(actions, [
      'login',
      'mfa-send-code',
      'mfa-complete',
      'query',
      'query',
    ]);
    expect(store.loggedIn, true);
    expect(find.text('稍后'), findsNothing);
    expect(store.schedule, isNotNull);
    expect(store.gradeCourses, isNotNull);
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });

  testWidgets('已有令牌只输入动态码，验证失败可更正，不重新提交密码', (tester) async {
    final actions = <String>[];
    final store = AcademicStore(
      foundation: FakeFoundation((input) async {
        actions.add(input['action'] as String);
        throw FoundationException(
          input['action'] == 'login' ? 'mfa_required' : 'mfa_rejected',
          input['action'] == 'login' ? '请完成校外验证' : '动态码未通过，请重试',
          details: const {
            'enrollment': false,
            'smsSent': false,
            'retryAfter': 0,
          },
        );
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: LocalAcademicLogin(store, onLegacy: () {}, onClose: () {}),
      ),
    );
    await tester.enterText(find.byType(TextField).first, 'synthetic-account');
    await tester.enterText(find.byType(TextField).last, 'synthetic-password');
    await tester.tap(find.text('登录并保存'));
    await tester.pumpAndSettle();
    expect(find.text('6 位动态码'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.text('继续登录'));
    await tester.pumpAndSettle();
    expect(find.text('动态码未通过，请重试'), findsOneWidget);
    expect(actions, ['login', 'mfa-complete']);
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });

  test('重启恢复本机凭据，首次查询先校验，再通过本机接口查询', () async {
    final store = AcademicStore(foundation: foundation);
    await store.init();
    expect(store.localAvailable, isTrue);
    expect(store.token, 'local');
    expect(store.localVerified, isFalse);
    await store.api('query', store.token, resource: 'exams');
    final actions = calls
        .where((call) => call.method == 'academic')
        .map((call) => (call.arguments as Map)['action']);
    expect(actions, ['inspect', 'query']);
    expect(store.localVerified, isTrue);
    await store.logout();
    expect(store.loggedIn, isFalse);
    expect(store.schedule, isNull);
    expect(
      (calls.lastWhere((call) => call.method == 'academic').arguments
          as Map)['action'],
      'logout',
    );
  });

  test('本机凭据已删除时不恢复遗留登录标记', () async {
    messenger.setMockMethodCallHandler(
      platform,
      (call) async => call.method == 'restore'
          ? {'token': 'local', 'localAvailable': true, 'localSaved': false}
          : null,
    );
    final store = AcademicStore(foundation: foundation);
    await store.init();
    expect(store.loggedIn, isFalse);
  });

  test('校园 TGT 缺失时保留教务已验证状态与课表', () async {
    final store = AcademicStore(
      foundation: FakeFoundation((_) async {
        throw const FoundationException('tgt_required', '需要学校授权');
      }),
    );
    await store.init();
    store.localVerified = true;
    store.acceptCache({
      'lessons': <Json>[],
    }, DateTime.now().millisecondsSinceEpoch + 60000);
    await expectLater(
      store.queryService('library'),
      throwsA(
        isA<AcademicApiException>().having(
          (e) => e.code,
          'code',
          'tgt_required',
        ),
      ),
    );
    expect(store.loggedIn, isTrue);
    expect(store.localVerified, isTrue);
    expect(store.schedule, isNotNull);
    store.dispose();
  });

  test('切换账号失败不显示前一个账号的课表或已验证状态', () async {
    final store = AcademicStore(foundation: foundation);
    await store.init();
    store.acceptCache({
      'lessons': <Json>[
        {'name': '旧账号合成课程'},
      ],
    }, DateTime.now().millisecondsSinceEpoch + 60000);
    store.localVerified = true;
    failLogin = true;
    await expectLater(
      store.loginLocal('other-synthetic-account', 'synthetic-password'),
      throwsA(isA<AcademicApiException>()),
    );
    expect(store.schedule, isNull);
    expect(store.loggedIn, isFalse);
    expect(store.localVerified, isFalse);
  });

  testWidgets('密码隐藏输入并交给本机模块，成功后清空输入', (tester) async {
    final store = AcademicStore(foundation: foundation);
    await store.init();
    var closed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: LocalAcademicLogin(
          store,
          onLegacy: () {},
          onClose: () => closed = true,
        ),
      ),
    );
    final fields = find.byType(TextField);
    expect(tester.widget<TextField>(fields.at(1)).obscureText, isTrue);
    await tester.enterText(fields.at(0), 'synthetic-account');
    await tester.enterText(fields.at(1), 'synthetic-password');
    await tester.tap(find.text('登录并保存'));
    await tester.pumpAndSettle();
    final login = calls.firstWhere(
      (call) =>
          call.method == 'academic' &&
          (call.arguments as Map)['action'] == 'login',
    );
    expect((login.arguments as Map)['username'], 'synthetic-account');
    expect((login.arguments as Map)['password'], 'synthetic-password');
    expect(tester.widget<TextField>(fields.at(1)).controller!.text, isEmpty);
    expect(closed, isTrue);
    expect(
      calls
          .where((call) => call.method == 'academic')
          .map((call) => (call.arguments as Map)['resource'])
          .whereType<String>(),
      ['schedule', 'grades'],
    );
    expect(store.schedule, isNotNull);
    expect(store.gradeCourses?.single['name'], '合成课程');
    await store.logout();
    expect(store.gradeCourses, isNull);
  });

  testWidgets('密码错误后清空密码并在输入框提示修改，不发起重试', (tester) async {
    var requests = 0;
    final store = AcademicStore(
      foundation: FakeFoundation((input) async {
        requests++;
        throw const FoundationException(
          'credentials_rejected',
          'synthetic rejection',
        );
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: LocalAcademicLogin(store, onLegacy: () {}, onClose: () {}),
      ),
    );
    final fields = find.byType(TextField);
    await tester.enterText(fields.first, '123456');
    await tester.enterText(fields.last, 'rejected-fixture');
    await tester.tap(find.text('登录并保存'));
    await tester.pumpAndSettle();
    expect(find.text('账号或密码错误，请修改后重新登录'), findsOneWidget);
    expect(tester.widget<TextField>(fields.last).controller!.text, isEmpty);
    expect(find.text('取消登录'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    expect(requests, 1);
  });

  testWidgets('原学校网页与微信入口保留', (tester) async {
    final store = AcademicStore(foundation: foundation);
    await store.init();
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: LocalAcademicLogin(store, onLegacy: () => opened = true),
      ),
    );
    await tester.ensureVisible(find.text('学校网页 / 微信登录'));
    await tester.tap(find.text('学校网页 / 微信登录'));
    await tester.pump();
    expect(opened, isTrue);
  });

  testWidgets('新增考试页面显示学校字段，查询走本机接口', (tester) async {
    final store = AcademicStore(foundation: foundation);
    await store.init();
    await tester.pumpWidget(
      MaterialApp(home: FoundationResourcePage(store, 'exams', '考试安排')),
    );
    await tester.pumpAndSettle();
    expect(find.text('合成考试'), findsOneWidget);
    expect(find.textContaining('测试教室'), findsOneWidget);
    expect(
      calls.where(
        (call) =>
            call.method == 'academic' &&
            (call.arguments as Map)['resource'] == 'exams',
      ),
      hasLength(1),
    );
  });
}
