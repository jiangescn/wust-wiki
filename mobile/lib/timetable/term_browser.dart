import '../academic/lesson_source.dart';
import '../academic/models.dart';
import '../academic/schedule_terms.dart';

/// A historical lookup must never replace the store's current timetable.
/// Only keep responses in memory while this view belongs to the same session.
class TermBrowser {
  final _cache = <String, Json>{};
  (WeekSource, int, int, String)? _scope;
  int _generation = 0;
  String? selected, pending;

  String get current => _scope?.$4 ?? '';
  Json? get snapshot => _cache[selected];
  bool get browsing => selected != null;

  static (WeekSource, int, int, String) _key(WeekSource store) => (
    store,
    store.accountRevision,
    store.scheduleRevision,
    scheduleTermOf(store.schedule ?? {}),
  );

  bool bind(WeekSource store) {
    final key = _key(store);
    if (key == _scope) return false;
    final changed = _scope != null;
    _scope = key;
    _cache.clear();
    reset();
    return changed;
  }

  void reset() {
    _generation++;
    pending = null;
    selected = null;
  }

  /// The caller rebuilds after starting and after awaiting. The old timetable
  /// stays visible on cache misses, including after a failed request.
  Future<void> load(WeekSource store, String term) async {
    if (_scope != _key(store) ||
        !availableScheduleTerms(store.schedule).contains(term) ||
        term == current)
      return;
    final generation = ++_generation;
    pending = term;
    if (_cache.containsKey(term)) selected = term;
    bool active() => generation == _generation && _scope == _key(store);
    try {
      final data = await store.academicResult('schedule', scheduleTerm: term);
      if (!active()) return;
      if (scheduleTermOf(data) != term || data['lessons'] is! List) {
        throw const FormatException('课表学期不匹配，请重新同步');
      }
      _cache[term] = data;
      selected = term;
    } catch (_) {
      if (active()) rethrow;
    } finally {
      if (generation == _generation) pending = null;
    }
  }
}
