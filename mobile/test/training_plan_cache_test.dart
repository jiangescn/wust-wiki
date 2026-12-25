import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/foundation/client.dart';
import 'package:wust_wiki/foundation/platform.dart';
import 'package:wust_wiki/foundation_service_page.dart';
import 'package:wust_wiki/training_plan.dart';
import 'package:wust_wiki/training_plan_cache.dart';
import 'package:wust_wiki/training_plan_view.dart';

import 'plan_fixture.dart';

class _Disk implements FoundationPlatform {
  final values = <String, String>{};
  int reads = 0, writes = 0;
  Completer<void>? writing;
  bool unavailable = false;
  @override
  Future<String?> load(String key) async {
    reads++;
    if (unavailable) throw const FormatException();
    return values[key];
  }

  @override
  Future<void> save(String key, String value) async {
    writes++;
    if (writing != null) await writing!.future;
    if (unavailable) throw const FormatException();
    values[key] = value;
  }

  @override
  Future<void> clear(String key) async => values.remove(key);
  @override
  Future<Json> invoke(String operation, [Json arguments = const {}]) =>
      throw StateError('Unexpected platform operation $operation');
}

class _Account extends AcademicStore {
  _Account(_Disk disk, this.owner)
    : super(foundation: DartFoundationClient(disk)) {
    initialized = true;
    token = 'local';
  }
  String owner;
  @override
  String get courseOwner => owner;
  void changeOwner(String next) {
    owner = next;
    if (next.isEmpty) token = '';
    notifyListeners();
  }

  final requests = <Completer<Json>>[];
  @override
  Future<Json> queryService(String resource, {Json options = const {}}) {
    if (resource != 'training-plan') throw StateError(resource);
    final request = Completer<Json>();
    requests.add(request);
    return request.future;
  }

  @override
  void cancelServiceQuery() {}
}

class _RestoringAccount extends _Account {
  _RestoringAccount(_Disk disk) : super(disk, '') {
    initialized = false;
    token = '';
  }
  final ready = Completer<void>();
  @override
  Future<void> init() async {
    await ready.future;
    initialized = true;
    token = 'local';
    changeOwner('restored');
  }
}

Json fixture([String label = '旧版说明']) {
  final data = planFixture();
  final blocks = data['blocks'] as List;
  blocks.first['text'] = label;
  blocks.addAll(<Json>[
    for (int i = 0; i < 30; i++)
      {'type': 'paragraph', 'text': '第 $i 段合成内容，可用于测试长文阅读位置。'},
  ]);
  data['unrelated'] = 'do-not-persist';
  data['body'] = 'duplicate text is ignored';
  return data;
}

Future<void> open(WidgetTester t, _Account account) async {
  await t.pumpWidget(
    MaterialApp(
      home: FoundationServicePage(
        key: UniqueKey(),
        store: account,
        resource: 'training-plan',
        title: '我的培养方案',
        allPlans: (_) => const Scaffold(body: Text('目录')),
      ),
    ),
  );
  await t.pump();
  await t.pump(const Duration(milliseconds: 20));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('已有离线副本在联网前合并重复开篇，相同响应不写盘也不换阅读对象', () async {
    final disk = _Disk();
    final source = fixture();
    final cover = [
      '示例专业培养方案',
      '一、专业介绍',
      'Introduction. ' * 42,
      '二、培养目标',
      '专业培养目标的说明。' * 18,
    ];
    (source['blocks'] as List).insertAll(0, <Json>[
      for (final line in [...cover, '本段保留'])
        {'type': 'paragraph', 'text': line},
    ]);
    final original = TrainingPlan.fromResult(source);
    final previous = TrainingPlan(original.courses, [
      ...original.notes.take(cover.length),
      for (final part in original.notes)
        if (part.text.startsWith('Introduction'))
          PlanPart.text(part.text.replaceAll(' ', ''))
        else
          part,
    ]);
    final cache = TrainingPlanCache(disk, 'same');
    cache.accept(cache.begin(), previous);
    await Future<void>.delayed(Duration.zero);
    final reopened = TrainingPlanCache(disk, 'same');
    final offline = (await reopened.restore())!;
    expect(offline.notes.map((n) => n.text), original.notes.map((n) => n.text));
    expect(reopened.accept(reopened.begin(), original), same(offline));
    await Future<void>.delayed(Duration.zero);
    expect(disk.writes, 1);
  });

  test(
    'only normalized document data is cached; invalid copies are ignored',
    () async {
      final disk = _Disk();
      final cache = TrainingPlanCache(disk, 'fixture');
      final source = fixture()
        ..['controls'] = [
          {'key': 'unrelated', 'value': 'hidden-input'},
        ]
        ..['actions'] = [
          {
            'options': {'planHref': 'private-url'},
          },
        ]
        ..['files'] = [
          {'base64': 'hidden-pdf'},
        ];
      final plan = TrainingPlan.fromResult(source);
      cache.accept(cache.begin(), plan);
      await Future<void>.delayed(Duration.zero);
      final encoded = disk.values.values.single;
      for (final word in [
        'do-not-persist',
        'duplicate text',
        'hidden-input',
        'private-url',
        'hidden-pdf',
      ]) {
        expect(encoded, isNot(contains(word)));
      }
      final restored = await TrainingPlanCache(disk, 'fixture').restore();
      expect(restored!.courses.single.columns, plan.courses.single.columns);
      expect(restored.courses.single.rows, plan.courses.single.rows);
      expect(
        restored.notes.where((p) => p.table != null).single.table!.rows,
        plan.notes.where((p) => p.table != null).single.table!.rows,
      );
      expect(restored.notes.first.text, '旧版说明');
      expect(await TrainingPlanCache(disk, 'other').restore(), isNull);
      for (final text in [
        'bogus',
        '[]',
        '{"courses":[[]],"notes":[]}',
        '{"courses":[[["课程名称"],[4]]],"notes":[null]}',
      ]) {
        disk.values[disk.values.keys.single] = text;
        expect(await TrainingPlanCache(disk, 'fixture').restore(), isNull);
      }
    },
  );

  test(
    'late replies are rejected and logout drains an outstanding write',
    () async {
      final disk = _Disk()..writing = Completer<void>();
      final cache = TrainingPlanCache(disk, 'fixture');
      final early = cache.begin(), current = cache.begin();
      final plan = TrainingPlan.fromResult(fixture('新版本'));
      cache.accept(current, plan);
      await Future<void>.delayed(Duration.zero);
      expect(disk.writes, 1);
      expect(
        () => cache.accept(early, TrainingPlan.fromResult(fixture())),
        throwsFormatException,
      );
      expect(cache.current, same(plan));
      final clearing = cache.clear();
      expect(cache.current, isNull);
      disk.writing!.complete();
      await clearing;
      expect(disk.values, isEmpty);
    },
  );

  testWidgets(
    'cached page remains interactive, identical refresh leaves reader untouched, changes update in place',
    (t) async {
      final disk = _Disk();
      final first = _Account(disk, 'one');
      await open(t, first);
      first.requests.single.complete(fixture());
      await t.pumpAndSettle();
      expect(disk.writes, 1);
      await open(t, first);
      expect(first.requests.length, 2);
      expect(disk.reads, 1);
      expect(find.text('课程设置总表'), findsOneWidget);
      first.requests.last.complete(fixture());
      await t.pumpAndSettle();
      expect(disk.writes, 1);
      final restarted = _Account(disk, 'one');
      await open(t, restarted);
      expect(disk.reads, 2);
      expect(restarted.requests, hasLength(1));
      expect(find.text('课程设置总表'), findsOneWidget);
      expect(find.text('取消查询'), findsNothing);
      await t.enterText(find.byKey(const ValueKey('plan-search')), 'DEMO-101');
      await t.pumpAndSettle();
      await t.tap(find.text('方案正文'));
      await t.pumpAndSettle();
      expect(find.text('旧版说明'), findsOneWidget);
      final reader = find.byType(TrainingPlanReader);
      final before = t.widget<TrainingPlanReader>(reader);
      final state = t.state(reader);
      final list = find.byKey(const PageStorageKey('plan-prose'));
      await t.drag(list, const Offset(0, -310));
      await t.pumpAndSettle();
      final pos = t.widget<ListView>(list).controller!;
      final y = pos.offset;
      expect(y, greaterThan(200));
      restarted.requests.single.complete(
        fixture()..['body'] = 'changed server wrapper',
      );
      await t.pumpAndSettle();
      expect(t.widget<TrainingPlanReader>(reader), same(before));
      expect(pos.offset, y);
      expect(disk.writes, 1);
      await t.tap(find.byTooltip('刷新'));
      await t.pump();
      expect(find.text('方案正文'), findsOneWidget);
      restarted.requests.last.complete(fixture('新版说明'));
      await t.pumpAndSettle();
      expect(t.state(reader), same(state));
      expect(pos.offset, y);
      expect(disk.writes, 2);
      expect(
        t.widget<TrainingPlanReader>(reader).plan.notes.first.text,
        '新版说明',
      );
      await t.tap(find.text('课程设置总表'));
      await t.pumpAndSettle();
      expect(
        t
            .widget<TextField>(find.byKey(const ValueKey('plan-search')))
            .controller!
            .text,
        'DEMO-101',
      );
      expect(restarted.requests, hasLength(2));
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'network, incomplete replies and unavailable disk cannot erase a good plan',
    (t) async {
      final disk = _Disk()..unavailable = true;
      final store = _Account(disk, 'owner');
      await open(t, store);
      store.requests.single.complete(fixture());
      await t.pumpAndSettle();
      expect(find.text('课程设置总表'), findsOneWidget);
      final inMemory = store.trainingPlanCache!.current;
      disk.unavailable = false;
      await open(t, store);
      store.requests.last.complete(fixture());
      await t.pumpAndSettle();
      expect(disk.values, isNotEmpty);
      expect(store.trainingPlanCache!.current, same(inMemory));
      final saved = disk.values.values.single;
      for (final result in [
        null,
        {'rows': <Json>[]},
        {'rows': 'broken'},
        {
          'rows': <Json>[],
          'blocks': [
            {'text': 'partial'},
          ],
        },
      ]) {
        await open(t, store);
        expect(find.text('课程设置总表'), findsOneWidget);
        if (result == null) {
          store.requests.last.completeError(const FormatException('模拟断网'));
        } else {
          store.requests.last.complete(result);
        }
        await t.pumpAndSettle();
        expect(find.text('课程设置总表'), findsOneWidget);
        expect(find.byIcon(Icons.cloud_off_outlined), findsOneWidget);
        expect(disk.values.values.single, saved);
      }
      await t.tap(find.byIcon(Icons.cloud_off_outlined));
      await t.pump();
      store.requests.last.complete(fixture());
      await t.pumpAndSettle();
      expect(find.byIcon(Icons.cloud_off_outlined), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'a direct launch waits for the local owner before the first query',
    (t) async {
      final disk = _Disk();
      final store = _RestoringAccount(disk);
      await open(t, store);
      expect(store.requests, isEmpty);
      store.ready.complete();
      // Flush owner restoration and cache lookup before timing the loader.
      await t.pump();
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 240));
      expect(store.requests, hasLength(1));
      expect(find.text('取消查询'), findsOneWidget);
      store.requests.single.complete(fixture());
      await t.pumpAndSettle();
      expect(disk.writes, 1);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('account changes while refreshing cannot mix documents', (
    t,
  ) async {
    final disk = _Disk();
    final store = _Account(disk, 'first');
    await open(t, store);
    store.requests.single.complete(fixture());
    await t.pumpAndSettle();
    await open(t, store);
    final old = store.requests.last;
    store.changeOwner('second');
    await t.pump();
    await t.pump();
    expect(find.byType(TrainingPlanReader), findsNothing);
    expect(disk.values, isEmpty);
    expect(store.requests, hasLength(3));
    store.requests.last.complete(fixture('第二位读者'));
    await t.pumpAndSettle();
    old.complete(fixture('过时的结果'));
    await t.pumpAndSettle();
    expect(disk.values.values.single, contains('第二位读者'));
    expect(disk.values.values.single, isNot(contains('过时的结果')));
    expect(
      t
          .widget<TrainingPlanReader>(find.byType(TrainingPlanReader))
          .plan
          .notes
          .first
          .text,
      '第二位读者',
    );
    store.changeOwner('');
    await t.pumpAndSettle();
    expect(disk.values, isEmpty);
    expect(find.byType(TrainingPlanReader), findsNothing);
    expect(t.takeException(), isNull);
  });
}
