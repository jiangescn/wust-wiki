import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/campus_directory.dart';
import 'package:wust_wiki/course_grade_stats_page.dart';
import 'package:wust_wiki/course_grade_stats_service.dart';
import 'package:wust_wiki/course_grade_timeline.dart';
import 'package:wust_wiki/foundation/transport.dart';
import 'package:wust_wiki/geetest_verification.dart';
import 'package:wust_wiki/native_pages.dart';
import 'package:wust_wiki/wiki_page.dart';

const _current = '2026-2027-1';
const _previous = '2025-2026-2';
const _first = '2025-2026-1';
const _previousLabel = '2025-2026 学年 第二学期';
const _captchaId = '1234567890abcdef1234567890abcdef';
final _challengeId = List.filled(48, 'a').join();

class _StatisticsTransport extends SchoolTransport {
  final requests = <Json>[];

  @override
  Future<SchoolResponse> send(
    Uri uri, {
    String method = 'GET',
    Map<String, String>? form,
    List<MapEntry<String, String>>? formFields,
    Object? jsonBody,
    Map<String, String> headers = const {},
    bool followRedirects = true,
  }) async {
    expect(uri.host, 'schedule.wiki.jianges.com');
    expect(uri.path, '/api/course-grade-stats');
    expect(method, 'POST');
    expect(followRedirects, false);
    expect(headers.keys, unorderedEquals(['Origin', 'Accept']));
    final body = jsonBody as Json;
    requests.add(body);
    final data = switch (body['action']) {
      'directory' => {
        'courses': [
          {'courseName': '程序设计基础', 'teacherName': '王晓峰'},
          {'courseName': '程序设计实验', 'teacherName': '王晓峰'},
        ],
      },
      'challenge' => {'challengeId': _challengeId, 'captchaId': _captchaId},
      'query' => {
        'stats': {
          'status': 'available',
          'mean': 87.5,
          'median': 90,
          'passRate': .95,
          'fullGpaRate': .4,
        },
      },
      _ => throw StateError('Unexpected statistics action'),
    };
    return SchoolResponse(
      status: 200,
      uri: uri,
      bytes: Uint8List.fromList(utf8.encode(jsonEncode(data))),
    );
  }
}

class _LegacyChallengeTransport extends SchoolTransport {
  _LegacyChallengeTransport({
    this.frameStatus = 200,
    this.validFrame = true,
    this.redirect = false,
  });
  final int frameStatus;
  final bool validFrame, redirect;
  final methods = <String>[];
  @override
  Future<SchoolResponse> send(
    Uri uri, {
    String method = 'GET',
    Map<String, String>? form,
    List<MapEntry<String, String>>? formFields,
    Object? jsonBody,
    Map<String, String> headers = const {},
    bool followRedirects = true,
  }) async {
    methods.add(method);
    expect(followRedirects, false);
    expect(headers.containsKey('Authorization'), false);
    if (method == 'GET') {
      expect(uri.queryParameters, {
        'parent': 'https://wiki.wustacm.com',
        'challenge': _challengeId,
      });
    }
    return SchoolResponse(
      status: method == 'POST' ? 200 : frameStatus,
      uri: redirect && method == 'GET'
          ? Uri.https('example.test', '/unexpected')
          : uri,
      bytes: Uint8List.fromList(
        utf8.encode(
          method == 'POST'
              ? jsonEncode({'challengeId': _challengeId})
              : validFrame
              ? 'window.initGeetest4({ captchaId: "$_captchaId", product: "bind" }, captcha => {});'
              : '<html>Expired</html>',
        ),
      ),
    );
  }
}

class _StudentStore extends AcademicStore {
  _StudentStore({this.previousTermError}) {
    token = 'local';
    gradeCourses = [
      {'name': '大学英语', 'score': '优秀', 'term': _current},
      {'name': '高等数学', 'score': '0', 'term': _first},
      {'name': '高等数学', 'score': '88', 'attempt': '补考', 'term': _first},
    ];
    acceptCache({
      'schoolYear': '2026-2027',
      'semester': 1,
      'lessons': [
        {'name': '大学英语', 'teacher': '本学期教师'},
      ],
      'controls': [
        {
          'key': 'termID',
          'options': [
            for (final term in [_current, _previous, _first, '1999-2000-1'])
              {'value': term},
          ],
        },
      ],
    }, DateTime.now().millisecondsSinceEpoch + 60000);
  }

  final releaseHistory = Completer<void>();
  final reads = <String>[];
  final int? previousTermError;

  @override
  Future<Json> sendAcademic(Json body, String bearer) async {
    expect(bearer, 'local');
    expect(body['resource'], 'schedule');
    final term = (body['options'] as Json)['termID'] as String;
    reads.add(term);
    await releaseHistory.future;
    final status = previousTermError;
    if (term == _previous && status != null) {
      throw AcademicApiException('学校课表暂不可用', status);
    }
    return {
      'state': 'complete',
      'result': {
        'schoolYear': term.substring(0, 9),
        'semester': int.parse(term[10]),
        'lessons': [
          if (term == _previous)
            {'name': '体育', 'teacher': '体育教师'}
          else
            {'name': '高等数学', 'teacher': '数学教师'},
        ],
      },
    };
  }
}

void main() {
  test('旧后端从已绑定的公开验证页读取ID，不需要部署或转发学校凭据', () async {
    final transport = _LegacyChallengeTransport();
    final service = CourseGradeStatsService(transport: transport);
    addTearDown(service.close);
    final challenge = await service.challenge((
      course: (courseName: '合成课程', teacherName: '合成教师'),
      term: '',
    ));
    expect(challenge.verification.captchaId, _captchaId);
    expect(challenge.verification.scene, GeeTestScene.courseGradeStats);
    expect(transport.methods, ['POST', 'GET']);
  });

  for (final transport in [
    _LegacyChallengeTransport(frameStatus: 404),
    _LegacyChallengeTransport(validFrame: false),
    _LegacyChallengeTransport(redirect: true),
  ]) {
    test(
      '无效、过期或跳转的旧验证页拒绝放行 ${transport.frameStatus}/${transport.validFrame}/${transport.redirect}',
      () async {
        final service = CourseGradeStatsService(transport: transport);
        addTearDown(service.close);
        await expectLater(
          service.challenge((
            course: (courseName: '合成课程', teacherName: '合成教师'),
            term: '',
          )),
          throwsFormatException,
        );
        expect(transport.methods, ['POST', 'GET']);
      },
    );
  }
  testWidgets(
    'search, cancel verification, and switch cached terms at 320 px',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 820);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final store = AcademicStore();
      final transport = _StatisticsTransport();
      final service = CourseGradeStatsService(transport: transport);
      addTearDown(store.dispose);
      addTearDown(service.close);

      final proof = GeeTestProof.fromJson({
        'lot_number': 'fixture-lot',
        'captcha_output': 'fixture-output',
        'pass_token': 'fixture-pass',
        'gen_time': '1796475377',
      });
      var prompts = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: CourseGradeStatsPage(
            store: store,
            service: service,
            verify: (_, challenge) async {
              expect(challenge.scene, GeeTestScene.courseGradeStats);
              expect(challenge.captchaId, _captchaId);
              return ++prompts == 1 ? null : proof;
            },
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), '程序设计 王晓峰');
      await tester.pump();
      await tester.tap(find.text('查找课程'));
      await tester.pumpAndSettle();

      expect(transport.requests.single, {
        'action': 'directory',
        'keyword': '程序设计 王晓峰',
      });
      expect(find.text('程序设计基础'), findsOneWidget);
      expect(find.text('程序设计实验'), findsOneWidget);
      expect(find.text('中位数'), findsNWidgets(2));
      expect(find.text('--'), findsNWidgets(8));
      await tester.tap(find.text('查询').first);
      await tester.pumpAndSettle();
      expect(transport.requests.map((body) => body['action']), [
        'directory',
        'challenge',
      ]);

      await tester.tap(find.text('查询').first);
      await tester.pumpAndSettle();
      expect(transport.requests[2], {
        'action': 'challenge',
        'courseName': '程序设计基础',
        'teacherName': '王晓峰',
        'term': '',
      });
      expect(transport.requests.last, {
        'action': 'query',
        'challengeId': _challengeId,
        'proof': proof.toJson(),
      });
      for (final metric in ['87.50', '90.00', '95.0%', '40.0%']) {
        expect(find.text(metric), findsOneWidget);
      }

      final statsFilter = find.byKey(const ValueKey('统计学期'));
      await tester.tap(statsFilter);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(MenuItemButton, _previousLabel));
      await tester.pumpAndSettle();
      expect(find.text('90.00'), findsNothing);
      expect(find.text('查询'), findsNWidgets(2));

      await tester.tap(statsFilter);
      await tester.pumpAndSettle();
      await tester.tap(find.text('历年汇总').last);
      await tester.pumpAndSettle();
      expect(find.text('90.00'), findsOneWidget);
      expect(transport.requests.length, 4);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'personal grades render before historical timetables and keep the weekly cache',
    (tester) async {
      final store = _StudentStore();
      addTearDown(store.dispose);
      await tester.pumpWidget(
        MaterialApp(home: CourseGradeStatsPage(store: store)),
      );
      await tester.tap(find.text('我的课程'));
      await tester.pumpAndSettle();

      expect(find.text('优秀'), findsOneWidget);
      expect(find.text('本学期教师'), findsOneWidget);
      expect(find.text('正在读取往年课表…'), findsOneWidget);
      expect(store.reads, [_previous]);
      store.releaseHistory.complete();
      await tester.pumpAndSettle();

      expect(store.reads, [_previous, _first]);
      expect(store.courseTerm, _current);
      expect(find.text('体育'), findsOneWidget);
      expect(find.text('体育教师'), findsOneWidget);
      expect(find.text('正在读取往年课表…'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('课表学期')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(MenuItemButton, _previousLabel));
      await tester.pumpAndSettle();
      expect(find.text('大学英语'), findsNothing);
      expect(find.text('体育'), findsOneWidget);
      expect(find.text('我的成绩'), findsOneWidget);
      expect(find.text('--'), findsNWidgets(5));
      expect(find.text('历年汇总'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final status in [502, 429]) {
    testWidgets('historical timetable error $status keeps previous results', (
      tester,
    ) async {
      final store = _StudentStore(previousTermError: status);
      addTearDown(store.dispose);
      store.releaseHistory.complete();
      await tester.pumpWidget(
        MaterialApp(home: CourseGradeStatsPage(store: store)),
      );
      await tester.tap(find.text('我的课程'));
      await tester.pumpAndSettle();
      expect(store.reads, [_previous, if (status == 502) _first]);
      expect(find.text('优秀'), findsOneWidget);
      expect(find.text('正在读取往年课表…'), findsNothing);
      expect(find.text('重试'), findsNothing);
      expect(find.text('刷新课程'), findsNothing);
      expect(
        status == 502 ? find.textContaining('课表暂未读到') : find.text('学校课表暂不可用'),
        findsOneWidget,
      );
    });
  }

  testWidgets('我的课程跟随课表刷新，切换标签后也更新且不重复读取历史课表', (tester) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(platform, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(platform, null));
    final store = _StudentStore();
    addTearDown(store.dispose);
    store.releaseHistory.complete();
    await tester.pumpWidget(
      MaterialApp(home: CourseGradeStatsPage(store: store)),
    );
    await tester.tap(find.text('我的课程'));
    await tester.pumpAndSettle();
    expect(find.text('本学期教师'), findsOneWidget);
    await store.saveSchedule({
      ...store.schedule!,
      'lessons': [
        {'name': '大学英语', 'teacher': '刷新后的教师'},
      ],
    });
    await tester.pumpAndSettle();
    expect(find.text('刷新后的教师'), findsOneWidget);
    expect(find.text('本学期教师'), findsNothing);
    expect(find.text('刷新课程'), findsNothing);
    expect(find.text('重试'), findsNothing);
    expect(store.reads, [_previous, _first]);
    await tester.tap(find.text('搜索课程'));
    await tester.pumpAndSettle();
    await store.saveSchedule({
      ...store.schedule!,
      'lessons': [
        {'name': '大学英语', 'teacher': '标签外刷新教师'},
      ],
    });
    await tester.pumpAndSettle();
    await tester.tap(find.text('我的课程'));
    await tester.pumpAndSettle();
    expect(find.text('标签外刷新教师'), findsOneWidget);
    expect(find.text('刷新后的教师'), findsNothing);
    store.gradeCourses = [
      {'name': '大学英语', 'term': _current, 'score': '91'},
    ];
    store.notifyListeners();
    await tester.pumpAndSettle();
    expect(find.text('91'), findsOneWidget);
    expect(find.text('优秀'), findsNothing);
    await store.clearSchedule();
    await tester.pumpAndSettle();
    expect(find.text('标签外刷新教师'), findsNothing);
    expect(find.text('91'), findsOneWidget);
    expect(store.reads, [_previous, _first]);
    expect(tester.takeException(), isNull);
  });

  test('同名课程按分组关联，缺少唯一对应时不猜教师', () {
    final grades = [
      {'name': '数学', 'term': _first, 'code': 'A', 'group': 'A', 'score': '95'},
      {'name': '数学', 'term': _first, 'code': 'A', 'group': 'B', 'score': '62'},
    ];
    final rows = courseGradeTimeline(grades, {
      _first: [
        {'name': '数学', 'teacher': '甲', 'group': '(分组A)'},
        {'name': '数学', 'teacher': '乙', 'group': '（分组B）'},
      ],
    })[_first]!;
    expect(rows.map((r) => (r.teacherName, r.scores.single.score)), [
      ('甲', '95'),
      ('乙', '62'),
    ]);
    final ambiguous = courseGradeTimeline(grades, {
      _first: [
        {'name': '数学', 'teacher': '甲'},
      ],
    })[_first]!;
    expect(ambiguous.first.scores, isEmpty);
    expect(ambiguous.skip(1).expand((r) => r.scores).map((s) => s.score), [
      '95',
      '62',
    ]);
  });

  test('ambiguous teaching classes keep the original transcript rows', () {
    final rows = courseGradeTimeline(
      [
        {'name': '数学', 'term': _first, 'code': 'A', 'score': '88'},
        {
          'name': '数学',
          'term': _first,
          'code': 'B',
          'score': '0',
          'attempt': '补考',
        },
      ],
      {
        _first: [
          {'name': '数学', 'teacher': '教师甲', 'teachingClass': '甲班'},
          {'name': '数学', 'teacher': '教师乙', 'teachingClass': '乙班'},
        ],
      },
    )[_first]!;
    expect(
      rows
          .where((row) => row.target != null)
          .every((row) => row.scores.isEmpty),
      isTrue,
    );
    expect(
      rows.where((row) => row.target == null).expand((row) => row.scores),
      [(score: '88', attempt: ''), (score: '0', attempt: '补考')],
    );
  });

  testWidgets('校园学习入口支持横滑、直接登录和返回原先的课程列表', (tester) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      platform,
      (call) async =>
          call.method == 'restore' ? {'localAvailable': true} : null,
    );
    addTearDown(() => messenger.setMockMethodCallHandler(platform, null));
    final store = AcademicStore();
    await store.init();
    final scroll = ScrollController();
    addTearDown(store.dispose);
    addTearDown(scroll.dispose);
    await tester.runAsync(() async => await nativeData);
    WikiTab? tab;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: CampusDirectory(
              controller: scroll,
              onOpen: (entry) => openNative(
                context,
                store,
                entry.path,
                entry.label,
                selectTab: (value) => tab = value,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, '学习'));
    await tester.pumpAndSettle();
    final entry = find.text('平均分');
    await tester.scrollUntilVisible(
      entry,
      180,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byType(CourseGradeStatsPage), findsOneWidget);
    await tester.fling(find.byType(TabBarView), const Offset(-550, 0), 1200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('学校统一认证'));
    await tester.pumpAndSettle();
    expect(find.text('统一认证密码'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tab, isNull);
    expect(find.byType(CourseGradeStatsPage), findsOneWidget);
    expect(find.text('学校统一认证'), findsOneWidget);
    await tester.fling(find.byType(TabBarView), const Offset(550, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.text('查找课程'), findsOneWidget);
  });
}
