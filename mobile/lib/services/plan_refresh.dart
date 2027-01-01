import '../json_types.dart';
import '../school_service_result.dart' as service;
import '../training_plan.dart';
import 'plan_cache.dart';

/// A cached plan remains readable during a silent refresh. Only the most
/// recent request for that account may publish a replacement.
class PlanRefresh {
  PlanRefresh(this.cache, {required this.personal, required this.previous})
    : _request = cache?.begin();

  final TrainingPlanCache? cache;
  final int? _request;
  final bool personal;
  final TrainingPlan? previous;
  bool get quiet => personal && previous?.isEmpty == false;

  ({TrainingPlan? plan, Json data})? accept(
    Json safe, {
    required TrainingPlanCache? activeCache,
    required bool hadError,
    required Json? previousData,
  }) {
    final parsed = TrainingPlan.fromResult(safe);
    TrainingPlan? nextPlan;
    if (!parsed.isEmpty &&
        (parsed.courses.isNotEmpty || safe['blocks'] is List)) {
      nextPlan = parsed;
    }
    if (personal) {
      final original = cache;
      if (original != null &&
          (original != activeCache || !original.latest(_request!)))
        return null;
      if (TrainingPlanCache.canSave(nextPlan) && activeCache != null) {
        nextPlan = activeCache.accept(
          _request ?? activeCache.begin(),
          nextPlan!,
        );
      } else if (quiet && TrainingPlanCache.canSave(previous)) {
        throw const FormatException('未收到完整的课程设置总表');
      }
      if (quiet &&
          !hadError &&
          identical(nextPlan, previous) &&
          !_planHasExtras(safe) &&
          !_planHasExtras(previousData))
        return null;
    }
    // The reader owns the grids. Avoid retaining a second copy of the document.
    return (
      plan: nextPlan,
      data: nextPlan == null
          ? safe
          : <String, dynamic>{
              for (final key in const [
                'controls',
                'actions',
                'message',
                'files',
              ])
                if (safe.containsKey(key)) key: safe[key],
            },
    );
  }

  static bool _planHasExtras(Json? result) =>
      service
          .records(result?['controls'])
          .any((c) => !const {'courseName', 'termID'}.contains(c['key'])) ||
      service.records(result?['actions']).isNotEmpty ||
      service.records(result?['files']).isNotEmpty ||
      service.text(result?['message']).isNotEmpty;
}
