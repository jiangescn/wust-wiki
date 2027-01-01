import 'meter.dart';
import 'models.dart';
import 'operation.dart';

/// Meter choice and readings are scoped to a single card owner. No location
/// is remembered until the paired circuit query has completed successfully.
class MeterController {
  MeterSnapshot? reading;
  MeterPlace? room;
  String? error;
  bool loaded = false;
  bool choosing = false;
  List<MeterPlace> choices = const [];
  List<MeterPlace> path = const [];

  void reset() {
    reading = null;
    room = null;
    error = null;
    loaded = false;
    _endSelection();
  }

  void _endSelection() {
    choosing = false;
    choices = const [];
    path = const [];
  }

  Future<void> refresh(
    CardOperation op, {
    required bool selectIfMissing,
  }) async {
    if (!op.current()) return;
    op.progress('正在查询电量');
    try {
      final saved = room;
      final next = saved == null
          ? await MeterPlace.current(op.client, op.current)
          : await saved.read(op.client, op.current);
      if (!op.current()) return;
      error = null;
      reading = next;
      if (next == null && selectIfMissing) {
        await browse(op, const []);
        if (!op.current()) return;
      } else {
        _endSelection();
      }
    } on CardFailure catch (failure) {
      if (!op.current()) return;
      if (!op.client.authenticated || requiresSchoolLogin(failure)) rethrow;
      reading = null;
      error = failure.message;
    }
    loaded = true;
  }

  Future<void> browse(CardOperation op, List<MeterPlace> ancestors) async {
    if (!op.current()) return;
    op.progress('正在读取电表位置');
    final next = await MeterPlace.choices(
      op.client,
      ancestors.lastOrNull,
      op.current,
    );
    if (!op.current()) return;
    if (ancestors.isNotEmpty && next.length == 1 && next.single.isCircuitPair) {
      return _select(op, next.single);
    }
    path = List.unmodifiable(ancestors);
    choices = next;
    choosing = true;
    error = null;
  }

  Future<void> choose(CardOperation op, MeterPlace choice) =>
      choice.end ? _select(op, choice) : browse(op, [...path, choice]);

  Future<void> _select(CardOperation op, MeterPlace choice) async {
    if (!op.current()) return;
    op.progress(choice.cooling == null ? '正在查询电量' : '正在查询插座和空调电费');
    final next = await choice.read(op.client, op.current);
    if (!op.current() || next == null) return;
    room = choice;
    reading = next;
    loaded = true;
    _endSelection();
    error = null;
  }
}
