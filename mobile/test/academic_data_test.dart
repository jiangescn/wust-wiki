import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic/models.dart';
import 'package:wust_wiki/academic/personal_timetable.dart';
import 'package:wust_wiki/academic/results.dart';
import 'package:wust_wiki/academic/schedule_cache.dart';
import 'package:wust_wiki/personal_schedule.dart';

Json _complete(Json result) => {'state': 'complete', 'result': result};

void main() {
  final now = DateTime.utc(2026, 12, 30);

  test('课表仅恢复完整的七天快照，过期与时钟回拨均拒绝', () {
    final cache = ScheduleCache(() => now);
    final time = now.millisecondsSinceEpoch;
    final encoded = cache.save({'lessons': []}, time)['snapshot'];
    cache.reset();
    expect(cache.restore(encoded, time - 1), isFalse);
    expect(
      cache.restore(encoded, time + ScheduleCache.lifetime.inMilliseconds),
      isFalse,
    );
    expect(cache.restore(encoded, time), isTrue);
    expect(cache.schedule, isNotNull);
    expect(cache.clear()['scheduleCleared'], isTrue);
    expect(cache.canFill(pending: false, force: true), isFalse);
  });

  test('课表清空后立即重查，旧响应不覆盖新结果也不解除新请求', () async {
    final cache = ScheduleCache(() => now);
    final results = AcademicResults(cache, () => now, () {});
    final first = Completer<Json>();
    final next = Completer<Json>();
    final saved = <Json>[];
    Future<Json> load(Completer<Json> response) => results.load(
      'schedule',
      query: () => response.future,
      saveSchedule: (data) async => saved.add(data),
    );
    final pending = load(first);
    expect(load(first), same(pending));
    results.clearScheduleRequests();
    cache.clear();
    final current = load(next);
    first.complete(_complete({'lessons': [], 'source': 'old'}));
    await expectLater(pending, throwsFormatException);
    expect(saved, isEmpty);
    expect(load(next), same(current));
    next.complete(_complete({'lessons': [], 'source': 'current'}));
    await current;
    expect(saved.single['source'], 'current');
    expect(results.busy, isFalse);
  });

  test('异步落盘期间退出账号，原调用不能被当作同步成功', () async {
    final cache = ScheduleCache(() => now);
    final results = AcademicResults(cache, () => now, () {});
    final writing = Completer<void>();
    final done = Completer<void>();
    final request = results.load(
      'schedule',
      query: () async => _complete({'lessons': []}),
      saveSchedule: (data) {
        writing.complete();
        return done.future;
      },
    );
    await writing.future;
    results.switchAccount();
    done.complete();
    await expectLater(request, throwsFormatException);
  });

  test('同一请求键跨账号重新使用，上一份成绩不能写入或清除下一份', () async {
    final cache = ScheduleCache(() => now);
    final results = AcademicResults(cache, () => now, () {});
    final old = Completer<Json>(), next = Completer<Json>();
    Future<Json> load(Completer<Json> response) => results.load(
      'grades',
      query: () => response.future,
      saveSchedule: (_) async => fail('成绩不能写入课表'),
    );
    final pending = load(old);
    results.switchAccount();
    final current = load(next);
    old.complete(
      _complete({
        'courses': [
          {'name': '旧成绩'},
        ],
      }),
    );
    await expectLater(pending, throwsFormatException);
    expect(results.grades, isNull);
    expect(load(next), same(current));
    next.complete(
      _complete({
        'courses': [
          {'name': '新成绩'},
        ],
      }),
    );
    await current;
    expect(results.grades!.single['name'], '新成绩');
  });

  test('同编号个人课程按归属与学期独立编辑，重启后仍可找回', () async {
    String? data;
    PersonalTimetable open() =>
        PersonalTimetable(() async => data, (value) async {
          data = value;
        }, () {})..useTerm({'schoolYear': '2026-2027', 'semester': 1});
    final book = open();
    PersonalCourse course(String owner) => PersonalCourse(
      id: 'same-id',
      term: book.courseTerm,
      owner: owner,
      name: owner,
      times: const [
        PersonalTime(id: 't', day: 1, first: 1, last: 2, weeks: [1]),
      ],
    );
    for (final owner in ['a', 'b']) {
      await book.savePersonalCourse(
        course(owner),
        monday: autumnStart,
        courseOwner: owner,
      );
    }
    await expectLater(
      book.savePersonalCourse(
        course('a'),
        monday: autumnStart,
        courseOwner: 'b',
      ),
      throwsFormatException,
    );
    await book.savePersonalCourse(
      course('a').withTimes([]),
      monday: autumnStart,
      courseOwner: 'a',
    );
    final restored = open();
    await restored.restore();
    expect(restored.lessonsFor('a'), isEmpty);
    expect(restored.lessonsFor('b').single.name, 'b');
    restored.useTerm({'schoolYear': '2026-2027', 'semester': 2});
    expect(restored.lessonsFor('b'), isEmpty);
  });
}
