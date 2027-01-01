import 'package:flutter/material.dart';

import 'lesson_source.dart';
import 'login.dart';
import 'models.dart';

/// Both timetable buttons resume a user-initiated sync once after sign-in.
/// The first query can discover an expired session even with a saved account.
Future<void> syncAcademicSchedule(
  BuildContext context,
  ScheduleSyncSource store,
) async {
  final previous = store.schedule;
  final revision = store.scheduleRevision;
  if (!store.needsLogin) {
    try {
      await store.academicResult('schedule');
      return;
    } on AcademicApiException catch (error) {
      if (error.code == 'cancelled') return;
      if (!store.needsLogin || !store.localAvailable) rethrow;
    }
  }
  if (!context.mounted ||
      !await requestAcademicLogin(context, store) ||
      !context.mounted ||
      revision != store.scheduleRevision) {
    return;
  }
  // Login may already have filled the timetable. Avoid a second fetch, and
  // allow an explicit sync following an intentional cache clear.
  if (store.schedule == null || identical(previous, store.schedule)) {
    await store.academicResult('schedule');
  }
}
