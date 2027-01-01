import 'dart:convert';

import 'models.dart';

/// Only the current term is persisted. Clearing must also invalidate any
/// in-flight fetch, without invalidating the account or its grades.
class ScheduleCache {
  ScheduleCache(this._now);
  static const lifetime = Duration(days: 7);
  final DateTime Function() _now;
  Json? schedule;
  List<Lesson> lessons = [];
  int savedUntil = 0;
  int revision = 0;
  bool cleared = false;
  bool due = false;
  DateTime? lastAttempt;

  bool canFill({required bool pending, bool force = false}) {
    if (cleared || schedule != null) return false;
    final last = lastAttempt;
    if (force || last == null || pending) {
      return true;
    }
    final elapsed = _now().difference(last);
    return elapsed.isNegative || elapsed >= const Duration(minutes: 1);
  }

  bool restore(String? snapshot, int now) {
    final cached = jsonDecode(snapshot ?? 'null');
    if (cached is! Json ||
        cached['result'] is! Json ||
        cached['result']['lessons'] is! List ||
        cached['expiresAt'] is! int ||
        cached['fetchedAt'] is! int ||
        cached['expiresAt'] != cached['fetchedAt'] + lifetime.inMilliseconds ||
        cached['fetchedAt'] > now ||
        cached['expiresAt'] <= now) {
      return false;
    }
    accept(cached['result'], cached['expiresAt']);
    return true;
  }

  void accept(Json data, int until) {
    lessons = (data['lessons'] as List)
        .whereType<Json>()
        .map(Lesson.new)
        .toList();
    schedule = data;
    due = false;
    cleared = false;
    savedUntil = until;
  }

  Json save(Json data, int now) {
    accept(data, now + lifetime.inMilliseconds);
    return {
      'scheduleCleared': false,
      'snapshot': jsonEncode({
        'version': 1,
        'fetchedAt': now,
        'expiresAt': savedUntil,
        'result': data,
      }),
    };
  }

  void reset() {
    schedule = null;
    lessons = [];
    savedUntil = 0;
  }

  Json clear() {
    revision++;
    due = false;
    cleared = true;
    reset();
    return {'snapshot': '', 'scheduleCleared': true};
  }
}
