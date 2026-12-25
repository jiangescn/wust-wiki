import 'dart:async';
import 'dart:convert';

import 'academic.dart';
import 'foundation/client.dart';
import 'foundation/platform.dart';
import 'training_plan.dart';

/// This extension only observes the current local timetable owner. It
/// doesn't participate in sign-in, session restoration or password handling.
extension PersonalTrainingPlan on AcademicStore {
  static final _cache = Expando<TrainingPlanCache>();

  TrainingPlanCache? get trainingPlanCache {
    final client = foundation;
    final owner = courseOwner;
    if (token != 'local' || owner.isEmpty || client is! DartFoundationClient) {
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

/// One decrypted document in memory. The platform encrypts the on-device
/// copy. The key uses the same opaque account id as personal timetable data.
class TrainingPlanCache {
  TrainingPlanCache(this._storage, this.owner) : assert(owner != '');

  final FoundationPlatform _storage;
  final String owner;
  String get _key => 'training-plan:v1:$owner';
  int _request = 0;
  Future<TrainingPlan?>? _reading;
  Future<void> _writes = Future.value();
  TrainingPlan? _plan;
  String? _encoded;
  bool _retryWrite = false;
  TrainingPlan? get current => _plan;
  int begin() => ++_request;
  bool latest(int request) => request == _request;

  // Only the reader model crosses the storage boundary. Never persist the
  // service response, form values, actions, URLs or downloadable files.
  static String _encode(TrainingPlan plan) {
    List<List<String>> table(PlanTable data) => [data.columns, ...data.rows];
    return jsonEncode({
      'courses': plan.courses.map(table).toList(),
      'notes': [
        for (final part in plan.notes)
          if (part.table case final grid?) table(grid) else part.text,
      ],
    });
  }

  static TrainingPlan _decode(String source) {
    final data = jsonDecode(source) as Map;
    PlanTable table(Object? value) {
      final grid = (value as List)
          .map((r) => List<String>.from(r as List))
          .toList();
      final columns = grid.first;
      if (columns.isEmpty || grid.any((r) => r.length > columns.length)) {
        throw const FormatException();
      }
      return PlanTable(columns, grid.sublist(1));
    }

    final plan = TrainingPlan.forReading(
      (data['courses'] as List).map(table).toList(),
      [
        for (final value in data['notes'] as List)
          if (value is String)
            PlanPart.text(value)
          else
            PlanPart.grid(table(value)),
      ],
    );
    if (!canSave(plan)) throw const FormatException();
    return plan;
  }

  static bool canSave(TrainingPlan? plan) =>
      plan != null &&
      plan.courses.isNotEmpty &&
      plan.courses.every(
        (t) =>
            t.isCourses &&
            t.rows.any(
              (r) => !t.summary(r) && t.value(r, t.name).trim().isNotEmpty,
            ),
      );

  Future<TrainingPlan?> restore() =>
      _plan != null ? Future.value(_plan) : _reading ??= _read();

  Future<TrainingPlan?> _read() async {
    final request = _request;
    try {
      final source = await _storage.load(_key);
      if (source != null && latest(request) && _plan == null) {
        final restored = _decode(source);
        _plan = restored;
        // Old copies can contain repeated introductory chapters. Compare
        // what the reader actually sees with the next service response.
        _encoded = _encode(restored);
      }
    } on Object {
      // Missing, damaged or inaccessible data should never block the query.
    } finally {
      _reading = null;
    }
    return _plan;
  }

  /// Keep identity on an equal response. Serialize writes so a slow previous
  /// save can never replace a more recent version or resurrect a cleared plan.
  TrainingPlan accept(int request, TrainingPlan plan) {
    if (!latest(request) || !canSave(plan)) {
      throw const FormatException('未收到完整的课程设置总表');
    }
    final source = _encode(plan);
    if (source == _encoded && _plan != null) {
      if (!_retryWrite) return _plan!;
    } else {
      _encoded = source;
      _plan = plan;
    }
    _retryWrite = false;
    _writes = _writes.then((_) async {
      if (source != _encoded) return;
      try {
        await _storage.save(_key, source);
      } on Object {
        // Preserve the in-memory document and retry persistence next time.
        if (_encoded == source) _retryWrite = true;
      }
    });
    return _plan!;
  }

  Future<void> clear() {
    ++_request;
    _plan = null;
    _encoded = null;
    _retryWrite = false;
    _reading = null;
    return _writes = _writes.then((_) async {
      try {
        await _storage.clear(_key);
      } on Object {
        // An unavailable local cache must not block sign-out.
      }
    });
  }
}
