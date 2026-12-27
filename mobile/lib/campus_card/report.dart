import 'access.dart';
import 'details.dart';
import 'models.dart';
import 'transactions.dart';

enum ReportPeriod {
  week('周报'),
  month('月报'),
  year('年报'),
  custom('自定义');

  const ReportPeriod(this.label);
  final String label;
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
int _daysBetween(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
String reportDay(DateTime date) => '${date.month}/${date.day}';

/// Inclusive calendar dates, matching the H5 bill filters. A partial current
/// month still steps back to the entire preceding calendar month.
class ReportRange {
  const ReportRange._(this.period, this.start, this.end);
  final ReportPeriod period;
  final DateTime start, end;

  factory ReportRange.at(ReportPeriod period, DateTime at, DateTime today) {
    final first = switch (period) {
      ReportPeriod.week => DateTime(at.year, at.month, at.day + 1 - at.weekday),
      ReportPeriod.month => DateTime(at.year, at.month),
      ReportPeriod.year => DateTime(at.year),
      ReportPeriod.custom => throw ArgumentError('自定义日期需要起止日期'),
    };
    final last = switch (period) {
      ReportPeriod.week => DateTime(first.year, first.month, first.day + 6),
      ReportPeriod.month => DateTime(first.year, first.month + 1, 0),
      _ => DateTime(first.year, 12, 31),
    };
    if (first.isAfter(today)) throw ArgumentError('请选择今天或之前的日期');
    return ReportRange._(
      period,
      first,
      last.isAfter(today) ? _day(today) : last,
    );
  }

  factory ReportRange.custom(DateTime start, DateTime end) {
    checkTradeDates(start, end, 0);
    return ReportRange._(ReportPeriod.custom, _day(start), _day(end));
  }

  int get days => _daysBetween(start, end) + 1;
  (DateTime, DateTime) get dates => (start, end);

  ReportRange? shifted(int count, DateTime today) {
    final first = switch (period) {
      ReportPeriod.week => DateTime(
        start.year,
        start.month,
        start.day + 7 * count,
      ),
      ReportPeriod.month => DateTime(start.year, start.month + count),
      ReportPeriod.year => DateTime(start.year + count),
      ReportPeriod.custom => DateTime(
        start.year,
        start.month,
        start.day + count * days,
      ),
    };
    if (first.year < 2000 || first.isAfter(today)) return null;
    if (period == ReportPeriod.custom) {
      final last = DateTime(first.year, first.month, first.day + days - 1);
      if (last.isAfter(today)) return null;
      return ReportRange.custom(first, last);
    }
    return ReportRange.at(period, first, today);
  }

  String get label => switch (period) {
    ReportPeriod.month => '${start.year}年${start.month}月',
    ReportPeriod.year => '${start.year}年',
    _ when days == 1 => cardDate(start),
    _ =>
      '${start.year}/${reportDay(start)} – ${start.year == end.year ? reportDay(end) : "${end.year}/${reportDay(end)}"}',
  };

  String get shortLabel => switch (period) {
    ReportPeriod.month => '${start.month}月',
    ReportPeriod.year => '${start.year}',
    ReportPeriod.custom when days > 91 =>
      '${start.year % 100}/${reportDay(start)}',
    _ => reportDay(start),
  };
}

String reportAmount(int fen) =>
    '${fen.abs() ~/ 100}.${(fen.abs() % 100).toString().padLeft(2, '0')}';

final _decimal = RegExp(r'^([+-]?)(\d+)(?:\.(\d{1,2})0*)?$');
final _stamp = RegExp(
  r'^(\d{4})([-/.]?)(\d{1,2})\2(\d{1,2})(?:[ T]?(\d{2}):?(\d{2})(?::?(\d{2})(?:\.\d+)?)?)?$',
);

// Keep both the integer arithmetic and chart conversions within exact range.
const _maxFen = 9007199254740991;

class ReportEntry {
  const ReportEntry._(
    this.date,
    this.hasTime,
    this.fen,
    this.type,
    this.merchant,
  );
  final DateTime date;
  final bool hasTime;
  final int fen;
  final String type;
  final String? merchant;
  String get title => merchant ?? type;
  String group(bool byMerchant) => byMerchant ? merchant ?? '未知商户' : type;
  String get timestamp => hasTime
      ? "${cardDate(date)} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}"
      : cardDate(date);

  factory ReportEntry.parse(CardTransaction row, ReportRange range) {
    final money = _decimal.firstMatch(row.amount ?? '');
    final stamp = _stamp.firstMatch(row.date.trim());
    if (money == null || stamp == null) invalidCardData();
    final magnitude = int.tryParse(
      "${money[2]}${(money[3] ?? '').padRight(2, '0')}",
    );
    if (magnitude == null || magnitude > _maxFen) invalidCardData();
    final fen = money[1] == '-' ? -magnitude : magnitude;
    int part(int i) => int.parse(stamp[i] ?? '0');
    final year = part(1), month = part(3), day = part(4);
    final date = DateTime(year, month, day, part(5), part(6), part(7));
    if (date.year != year ||
        date.month != month ||
        date.day != day ||
        date.hour != part(5) ||
        date.minute != part(6) ||
        date.second != part(7) ||
        date.isBefore(range.start) ||
        _day(date).isAfter(range.end)) {
      invalidCardData();
    }
    return ReportEntry._(
      date,
      stamp[5] != null,
      fen,
      row.summary ?? '未分类',
      row.merchant,
    );
  }
}

typedef ReportGroup = ({String name, int fen});
typedef ReportPoint = ({String label, int fen});

/// Both directions come from the same completed snapshot. Preserve legitimate
/// repeated charges, since merchant and time together aren't a transaction ID.
class ReportSide {
  ReportSide._(this.entries) {
    entries.sort((a, b) {
      final order = b.fen.abs().compareTo(a.fen.abs());
      return order != 0 ? order : b.date.compareTo(a.date);
    });
    for (final e in entries) {
      total += e.fen.abs();
      if (total > _maxFen) invalidCardData();
    }
  }

  final List<ReportEntry> entries;
  int total = 0;
  late final types = _group(false);
  late final merchants = _group(true);

  List<ReportGroup> _group(bool byMerchant) {
    final sums = <String, int>{};
    for (final e in entries) {
      final key = e.group(byMerchant);
      sums[key] = (sums[key] ?? 0) + e.fen.abs();
    }
    return [for (final e in sums.entries) (name: e.key, fen: e.value)]
      ..sort((a, b) {
        final order = b.fen.compareTo(a.fen);
        return order != 0 ? order : a.name.compareTo(b.name);
      });
  }

  List<ReportPoint> trend(ReportRange range) {
    final months = range.period == ReportPeriod.year || range.days > 91;
    final step = !months && range.days > 31 ? 7 : 1;
    final start = range.start;
    int index(DateTime d) => months
        ? (d.year - start.year) * 12 + d.month - start.month
        : _daysBetween(start, d) ~/ step;
    final totals = List.filled(index(range.end) + 1, 0);
    for (final e in entries) {
      totals[index(e.date)] += e.fen.abs();
    }
    return List.generate(totals.length, (i) {
      if (months) {
        final month = DateTime(start.year, start.month + i);
        final label = start.year == range.end.year
            ? '${month.month}月'
            : '${month.year}/${month.month}';
        return (label: label, fen: totals[i]);
      }
      final first = DateTime(start.year, start.month, start.day + i * step);
      final last = DateTime(first.year, first.month, first.day + step - 1);
      final label = step == 1
          ? reportDay(first)
          : '${reportDay(first)}–${reportDay(last.isAfter(range.end) ? range.end : last)}';
      return (label: label, fen: totals[i]);
    });
  }
}

class SpendingReport {
  SpendingReport(List<ReportEntry> entries)
    : expense = ReportSide._(entries.where((e) => e.fen < 0).toList()),
      income = ReportSide._(entries.where((e) => e.fen > 0).toList());

  final ReportSide expense, income;
  ReportSide side(bool incoming) => incoming ? income : expense;
}

typedef BillQuery = Future<CardBills> Function(
  DateTime,
  DateTime,
  CardBillType,
  int,
);

/// Scoped to the signed-in card page. Only complete results enter the cache.
/// A period switch or account change stops pagination after the current call.
class ReportBook {
  final _loaded = <(DateTime, DateTime), SpendingReport>{};
  SpendingReport? operator [](ReportRange range) => _loaded[range.dates];
  void clear() => _loaded.clear();

  // A complete month also answers a week wholly inside it. Never stitch
  // partial pages or two snapshots taken at different times together.
  SpendingReport? reuse(ReportRange range) {
    final key = range.dates;
    final hit = _loaded.remove(key);
    if (hit != null) return _loaded[key] = hit;
    final covering = _loaded.keys
        .where(
          (dates) =>
              !dates.$1.isAfter(range.start) && !dates.$2.isBefore(range.end),
        )
        .lastOrNull;
    if (covering == null) return null;
    final source = _loaded[covering]!;
    final until = DateTime(range.end.year, range.end.month, range.end.day + 1);
    return _remember(
      range,
      SpendingReport([
        for (final side in [source.expense, source.income])
          for (final entry in side.entries)
            if (!entry.date.isBefore(range.start) && entry.date.isBefore(until))
              entry,
      ]),
    );
  }

  SpendingReport _remember(ReportRange range, SpendingReport report) {
    _loaded.remove(range.dates);
    // Keep two complete five-column views (month and week) hot.
    if (_loaded.length >= 10) _loaded.remove(_loaded.keys.first);
    return _loaded[range.dates] = report;
  }

  Future<SpendingReport?> load(
    BillQuery query,
    ReportRange range, {
    required bool Function() active,
    required void Function(int page, int? pages) progress,
    bool refresh = false,
  }) async {
    final key = range.dates;
    if (!active()) return null;
    if (!refresh) {
      final hit = reuse(range);
      if (hit != null) return hit;
    }
    final entries = <ReportEntry>[];
    int? pages;
    for (int page = 0; ; page++) {
      progress(page + 1, pages);
      final result = await query(
        range.start,
        range.end,
        CardBillType.all,
        page,
      );
      if (!active()) return null;
      pages ??= result.pages;
      if (result.page != page ||
          result.pages != pages ||
          pages < 0 ||
          pages > 1001 ||
          (pages == 0 && result.items.isNotEmpty) ||
          (result.items.isEmpty && pages > 1)) {
        throw const CardFailure('incomplete_report', '账单分页有变化，请重新加载。');
      }
      for (final row in result.items) {
        entries.add(ReportEntry.parse(row, range));
      }
      if (!result.hasNext) break;
    }
    final report = SpendingReport(entries);
    if (refresh) {
      // Don't reuse a stale week after refreshing the month, or vice versa.
      _loaded.removeWhere(
        (dates, _) => !dates.$1.isAfter(key.$2) && !dates.$2.isBefore(key.$1),
      );
    }
    return _remember(range, report);
  }
}
