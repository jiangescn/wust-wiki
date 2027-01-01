import 'dart:async';

import 'models.dart';
import 'schedule_cache.dart';

/// One pending query per (resource, term). A cleared request must never
/// complete a replacement, including a new login to the same account.
class AcademicResults {
  AcademicResults(this._schedule, this._now, this._changed);

  final ScheduleCache _schedule;
  final DateTime Function() _now;
  final void Function() _changed;
  final _pending = <(String, String?), Future<Json>>{};
  List<Json>? grades;

  bool get busy => _pending.isNotEmpty;
  bool get syncingSchedule => _pending.containsKey(('schedule', null));

  void clearScheduleRequests() =>
      _pending.removeWhere((key, _) => key.$1 == 'schedule');

  void switchAccount() {
    grades = null;
    _pending.clear();
  }

  Future<Json> load(
    String resource, {
    String? term,
    required Future<Json> Function() query,
    required Future<void> Function(Json data) saveSchedule,
  }) {
    assert(term == null || resource == 'schedule');
    final key = (resource, term);
    final pending = _pending[key];
    if (pending != null) return pending;
    final current = resource == 'schedule' && term == null;
    if (current) _schedule.lastAttempt = _now();
    late final Future<Json> request;
    final revision = _schedule.revision;
    void check() {
      if (resource == 'schedule' && revision != _schedule.revision) {
        throw const FormatException('已清除课表，取消本次同步');
      }
      if (!identical(_pending[key], request))
        throw const FormatException('学校账号已切换');
    }

    Future<Json> fetch() async {
      final response = await query();
      check();
      if (response['state'] != 'complete' || response['result'] is! Json) {
        throw FormatException(response['message'] ?? '教务查询尚未完成');
      }
      final data = response['result'] as Json;
      switch (resource) {
        case 'schedule':
          if (data['lessons'] is! List) throw const FormatException('课表读取失败');
          if (term == null) {
            await saveSchedule(data);
            check();
          } else if ('${data['schoolYear']}-${data['semester']}' != term) {
            throw const FormatException('学校返回的课表学期与所选学期不一致');
          }
        case 'grades':
          if (data['courses'] is! List) throw const FormatException('成绩读取失败');
          grades = (data['courses'] as List).cast<Json>();
          _changed();
      }
      return data;
    }

    request = fetch().whenComplete(() {
      if (identical(_pending[key], request)) {
        _pending.remove(key);
        if (current && _schedule.schedule == null) _changed();
      }
    });
    _pending[key] = request;
    if (current && _schedule.schedule == null) {
      scheduleMicrotask(() {
        if (identical(_pending[key], request)) _changed();
      });
    }
    return request;
  }
}
