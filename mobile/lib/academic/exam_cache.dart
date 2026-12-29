import '../exam_schedule.dart';
import 'models.dart';

/// The home page and the countdown share the school's default exam list.
/// Filtered queries bypass this cache. It never persists across accounts.
class ExamCache {
  ExamCache(this._now);

  final DateTime Function() _now;
  static const lifetime = Duration(minutes: 15);
  int _revision = 0;
  Future<Json>? _pending;
  Json? _result;
  DateTime? _lastRequest;
  bool _failed = false;
  List<ExamFilter> _filters = const [];
  List<ScheduledExam>? schedule;

  int get revision => _revision;
  bool get loading => _pending != null;
  bool get failed => _failed;
  DateTime? get lastRequest => _lastRequest;
  List<ExamFilter> get filters => _filters;

  bool matches(Json options) =>
      options.isEmpty ||
      (options.length == _filters.length &&
          _filters.every((item) => options[item.key] == item.value));

  bool recent(DateTime now) {
    final last = _lastRequest;
    if (last == null) return false;
    final elapsed = now.difference(last);
    return !elapsed.isNegative && elapsed < lifetime;
  }

  Json? get current => !loading && !failed && recent(_now()) ? _result : null;

  void clear() {
    _revision++;
    _pending = null;
    _result = null;
    _lastRequest = null;
    _filters = const [];
    schedule = null;
    _failed = false;
  }

  // Login or the shared session check can fail before the request starts.
  void markMissing() {
    if (schedule == null) _failed = true;
  }

  Future<Json> load(
    Future<Json> Function() fetch, {
    required void Function(bool failed) onComplete,
  }) {
    final pending = _pending;
    if (pending != null) return pending;
    final revision = _revision;
    _lastRequest = _now();
    _failed = false;
    return _pending = fetch()
        .then((result) {
          final rows = result['rows'];
          if (rows is! List) throw const FormatException('考试安排读取失败');
          if (revision == _revision) {
            final exams = readScheduledExams(rows);
            if (rows.isNotEmpty && exams.isEmpty) {
              throw const FormatException('考试安排缺少课程信息');
            }
            schedule = exams;
            _failed = false;
            _result = result;
            _lastRequest = _now();
            _filters = ExamFilter.read(result['controls']);
          }
          return result;
        })
        .onError<Object>((error, trace) {
          if (revision == _revision) _failed = true;
          Error.throwWithStackTrace(error, trace);
        })
        .whenComplete(() {
          if (revision == _revision) {
            _pending = null;
            onComplete(_failed);
          }
        });
  }
}
