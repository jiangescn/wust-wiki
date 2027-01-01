import 'dart:async';

import 'academic/session.dart';
import 'foundation/api.dart';
import 'services/plan_cache.dart';

export 'services/plan_cache.dart';

/// This extension only observes the current local timetable owner. It
/// doesn't participate in sign-in, session restoration or password handling.
extension PersonalTrainingPlan on SchoolSession {
  static final _cache = Expando<TrainingPlanCache>();

  TrainingPlanCache? get trainingPlanCache {
    final client = foundation;
    final owner = courseOwner;
    if (token != 'local' || owner.isEmpty || client is! DeviceFoundationApi) {
      return null;
    }
    final existing = _cache[this];
    if (existing != null && existing.owner == owner) return existing;
    final cache = _cache[this] = TrainingPlanCache(client.platform, owner);
    void onAccountChanged() {
      if (token == 'local' && courseOwner == owner) return;
      removeListener(onAccountChanged);
      if (_cache[this] == cache) _cache[this] = null;
      unawaited(cache.clear());
    }

    addListener(onAccountChanged);
    return cache;
  }
}
