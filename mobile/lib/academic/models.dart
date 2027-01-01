import '../foundation/schedule_ranges.dart';

import '../json_types.dart';

export '../json_types.dart' show Json;

class AcademicApiException extends FormatException {
  const AcademicApiException(
    super.message,
    this.status, {
    this.code,
    this.retryAfter,
    this.details,
  });
  final int status;
  final String? code;
  final int? retryAfter;
  final Json? details;
}

DateTime chinaDay([DateTime? time]) {
  final d = (time ?? DateTime.now()).toUtc().add(const Duration(hours: 8));
  return DateTime.utc(d.year, d.month, d.day);
}

final autumnStart = DateTime.utc(2026, 8, 31);
bool knownTerm(Json r) =>
    (r['schoolYear'] == null ||
        r['schoolYear'] == '' ||
        r['schoolYear'] == '2026-2027') &&
    (r['semester'] == null || r['semester'] == 1);
int? teachingWeek(Json r, DateTime day) =>
    !knownTerm(r) ||
        day.isBefore(autumnStart) ||
        !day.isBefore(DateTime.utc(2027, 8, 31))
    ? null
    : day.difference(autumnStart).inDays ~/ 7 + 1;

/// Split school section lists at gaps. The agenda and the day sheet must
/// not imply that an unoccupied period between two classes is booked.
Iterable<({int start, int end})> consecutiveRanges(List<int> values) sync* {
  for (var index = 0; index < values.length;) {
    final first = values[index++];
    while (index < values.length && values[index] == values[index - 1] + 1) {
      index++;
    }
    yield (start: first, end: values[index - 1]);
  }
}

String formatNumberRanges(List<int> values) =>
    consecutiveRanges(values)
        .map((r) => r.start == r.end ? '${r.start}' : '${r.start}–${r.end}')
        .join('、');

class Lesson {
  final Json data;
  final List<int>? weeks, sections;
  Lesson(this.data)
    : weeks = parseWeeks(data['weeks']?.toString() ?? ''),
      sections = parseSections(data);
  String get name => data['name'] ?? '';
  String get place => data['location'] ?? '';
  // Keep the imported location intact for editing and syncing.
  static final _campusSuffix = RegExp(r'\s*[（(]\s*黄家湖(?:校区)?\s*[）)]\s*$');
  String get timetablePlace => place.replaceFirst(_campusSuffix, '').trim();
  int get day => data['day'] is int ? data['day'] : 0;
  bool get placed =>
      day >= 1 &&
      day <= 7 &&
      sections != null &&
      weeks != null &&
      weeks!.isNotEmpty;
  static List<int>? parseWeeks(String s) => scheduleWeeks(s);

  static List<int>? parseSections(Json d) {
    final s = d['sections'];
    if (s is String)
      return rangeList(
        s
            .replaceAll(RegExp(r'\s'), '')
            .replaceAll(RegExp('[，、]'), ',')
            .replaceAll(RegExp('[–—~～至]'), '-')
            .replaceFirst(RegExp(r'^第'), '')
            .replaceFirst(RegExp(r'节$'), ''),
        30,
      );
    if (d['start'] is! int) return null;
    final start = d['start'] as int,
        end = d['end'] ?? (start + (d['length'] ?? 1) - 1);
    return rangeList('$start-$end', 30);
  }
}
