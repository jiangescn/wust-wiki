import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Only offer the term and category choices returned by the school. An
/// empty category is the valid “全部” option on some semesters.
class ExamFilter {
  const ExamFilter(this.key, this.label, this.value, this.options);

  final String key, label, value;
  final Map<String, String> options;

  static List<ExamFilter> read(Object? controls) {
    if (controls is! List) return const [];
    final result = <String, ExamFilter>{};
    for (final item in controls.whereType<Map>()) {
      final key = item['key'], options = item['options'];
      if ((key != 'termID' && key != 'categoryID') || options is! List)
        continue;
      final value = item['value']?.toString();
      final choices = <String, String>{
        for (final option in options.whereType<Map>())
          if (option['value'] != null &&
              option['label'] != null &&
              (key != 'termID' || option['value'].toString().isNotEmpty))
            option['value'].toString(): option['label'].toString(),
      };
      if (value == null || !choices.containsKey(value)) continue;
      final label = key == 'termID' ? '学年学期' : '考试类别';
      result[key as String] = ExamFilter(
        key,
        label,
        value,
        Map.unmodifiable(choices),
      );
    }
    return List.unmodifiable(result.values);
  }
}

class ScheduledExam {
  ScheduledExam.fromRow(Map<String, dynamic> row)
    : _personalTime = null,
      name = row['title']?.toString().trim() ?? '',
      fields = {
        for (final field
            in (row['fields'] is List ? row['fields'] as List : const [])
                .whereType<Map<String, dynamic>>())
          if (field['name'] is String && field['value'] != null)
            field['name'] as String: field['value'].toString().trim(),
      };

  ScheduledExam.personal(this.name, DateTime starts, String note)
    : _personalTime = starts,
      fields = {'场地': note};

  final DateTime? _personalTime;
  bool get isPersonal => _personalTime != null;
  final String name;
  final Map<String, String> fields;
  String get time => fields['时间'] ?? '';

  String get venue => [
    if (fields['校区']?.isNotEmpty == true) fields['校区']!,
    if (fields['场地']?.isNotEmpty == true) fields['场地']!,
  ].join(' · ');
  String get seat =>
      fields['座位号']?.isNotEmpty == true ? '座位 ${fields['座位号']}' : '';
  String get room => [venue, seat].where((part) => part.isNotEmpty).join(' · ');

  List<String> get details => [
    if (fields['周次']?.isNotEmpty == true) '第 ${fields['周次']} 周',
    if (fields['星期']?.isNotEmpty == true) '星期 ${fields['星期']}',
    if (fields['节次']?.isNotEmpty == true) '${fields['节次']} 节',
    if (fields['课程编号']?.isNotEmpty == true) '课程编号 ${fields['课程编号']}',
  ];

  late final DateTime? startsAt = _personalTime ?? _startTime(time);

  // A room or seat correction should not deselect a saved exam. Keep names,
  // notes and venue details out of the home layout preferences.
  late final String selectionId = sha256
      .convert(
        utf8.encode(
          jsonEncode([name.trim(), startsAt?.millisecondsSinceEpoch]),
        ),
      )
      .toString();

  String get key => [
    fields['学年学期'],
    fields['课程编号'],
    name,
    time,
    room,
    fields['周次'],
    fields['星期'],
    fields['节次'],
  ].join('\u0000');

  static DateTime? _startTime(String text) {
    final match = RegExp(
      r'^(\d{4})[-/](\d{1,2})[-/](\d{1,2})[\sT]+(\d{1,2}):(\d{2})(?!\d)',
    ).firstMatch(text);
    if (match == null) return null;
    final year = int.parse(match[1]!),
        month = int.parse(match[2]!),
        day = int.parse(match[3]!);
    final hour = int.parse(match[4]!), minute = int.parse(match[5]!);
    final date = DateTime.utc(year, month, day, hour, minute);
    if (date.month != month ||
        date.day != day ||
        date.hour != hour ||
        date.minute != minute)
      return null;
    return date.subtract(const Duration(hours: 8));
  }
}

List<ScheduledExam> readScheduledExams(Object? rows) {
  if (rows is! List) return const [];
  final unique = <String, ScheduledExam>{};
  for (final row in rows.whereType<Map<String, dynamic>>()) {
    final exam = ScheduledExam.fromRow(row);
    if (exam.name.isNotEmpty) unique[exam.key] = exam;
  }
  return List.unmodifiable(unique.values);
}

List<ScheduledExam> upcomingExams(
  List<ScheduledExam> exams,
  DateTime now, {
  Duration? within,
}) {
  final end = within == null ? null : now.add(within);
  return [
    for (final exam in exams)
      if (exam.startsAt case final startsAt?)
        if (!startsAt.isBefore(now) && (end == null || startsAt.isBefore(end)))
          exam,
  ]..sort((a, b) => a.startsAt!.compareTo(b.startsAt!));
}

/// Personal reminders use the same name + instant rule as the countdown page.
/// Prefer the school's room/seat data when both sources describe one exam.
List<ScheduledExam> mergeHomeExams(
  List<ScheduledExam> school,
  List<ScheduledExam> manual,
) {
  final unique = <String, ScheduledExam>{};
  for (final exam in [...school, ...manual]) {
    if (exam.startsAt == null || exam.name.isEmpty) continue;
    unique.putIfAbsent(exam.selectionId, () => exam);
  }
  return unique.values.toList();
}

class HomeExamFilter {
  const HomeExamFilter({
    this.days = 14,
    this.selection,
    bool manual = true,
    this.includePersonal = true,
  }) : manual = manual && selection != null;
  final int days;
  // Keep the last picks when temporarily switching to a rolling window.
  // An empty selection is intentional. A null selection has never been edited.
  final Set<String>? selection;
  final bool includePersonal, manual;
  String get label => manual
      ? '自选考试'
      : switch (days) {
          7 => '近一周考试',
          14 => '近两周考试',
          _ => '近 $days 天考试',
        };

  factory HomeExamFilter.restore(Object? raw) {
    if (raw is! Map) return const HomeExamFilter();
    final days = raw['days'], ids = raw['ids'];
    return HomeExamFilter(
      days: days is int ? days.clamp(1, 180) : 14,
      selection: ids is List ? Set.unmodifiable(ids.whereType<String>()) : null,
      manual: raw['manual'] != false,
      includePersonal: raw['personal'] != false,
    );
  }

  Map<String, Object> toJson() => {
    'days': days,
    'personal': includePersonal,
    if (selection != null) ...{'ids': selection!.toList(), 'manual': manual},
  };

  List<ScheduledExam> visible(List<ScheduledExam> exams, DateTime now) =>
      upcomingExams(
        exams
            .where(
              (exam) => manual
                  ? selection!.contains(exam.selectionId)
                  : includePersonal || !exam.isPersonal,
            )
            .toList(),
        now,
        within: manual ? null : Duration(days: days),
      );
}
