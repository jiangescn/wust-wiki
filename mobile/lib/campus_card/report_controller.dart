import 'models.dart';
import 'operation.dart';
import 'report.dart';

enum ReportRequest { unchanged, cached, fetch }

/// The card connection runs one request at a time. A changed range invalidates
/// the previous read between pages and redirects the loop to the latest range.
class CardReportController {
  CardReportController({DateTime Function()? now}) : _now = now ?? DateTime.now;

  final DateTime Function() _now;
  final book = ReportBook();
  late ReportRange range = _currentMonth();
  int _revision = 0;
  bool _refresh = false;
  bool compare = false;
  String? compareError;

  ReportRange _currentMonth() {
    final now = _now();
    return ReportRange.at(ReportPeriod.month, now, now);
  }

  void interrupt() => _revision++;

  void stopComparison() {
    interrupt();
    compare = false;
    compareError = null;
  }

  void reset() {
    stopComparison();
    range = _currentMonth();
    _refresh = false;
    book.clear();
  }

  void refresh({bool currentMonth = false}) {
    stopComparison();
    if (currentMonth) range = _currentMonth();
    _refresh = true;
  }

  bool needsResume({required bool interrupted}) =>
      book[range] == null || compare && compareError == null && interrupted;

  ReportRequest select(
    ReportRange next, {
    bool refresh = false,
    bool compare = false,
    bool retry = false,
  }) {
    if (!compare &&
        !refresh &&
        !retry &&
        range.period == next.period &&
        range.dates == next.dates) {
      return ReportRequest.unchanged;
    }
    final cached = !compare && !refresh && book.reuse(next) != null;
    interrupt();
    range = next;
    _refresh = refresh;
    this.compare = compare;
    compareError = null;
    return cached ? ReportRequest.cached : ReportRequest.fetch;
  }

  Future<void> load(
    CardOperation op, {
    required bool Function() onBoard,
    required void Function() changed,
  }) async {
    while (op.current() && onBoard()) {
      final revision = _revision, range = this.range;
      bool active() => op.current() && onBoard() && revision == _revision;
      Future<SpendingReport?> read(
        ReportRange target, {
        bool refresh = false,
      }) => book.load(
        op.client.bills,
        target,
        active: active,
        refresh: refresh,
        progress: (page, pages) {
          final title = compare ? '正在读取${target.label}' : '正在读取账单';
          op.progress(pages == null ? title : '$title · 第 $page/$pages 页');
        },
      );
      try {
        if (!compare) {
          await read(range, refresh: _refresh);
        } else {
          for (int offset = -1; offset >= -4 && active(); offset--) {
            final target = range.shifted(offset, _now());
            if (target == null) break;
            await read(target);
            if (active()) changed();
          }
        }
      } on CardFailure catch (e) {
        if (!op.current()) return;
        if (!op.client.authenticated || requiresSchoolLogin(e)) rethrow;
        if (!active()) continue;
        if (!compare) rethrow;
        compareError = e.message;
      }
      if (active()) return;
    }
  }
}
