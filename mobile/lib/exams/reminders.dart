import 'dart:convert';

import '../exam_schedule.dart';
import '../native_channel.dart';

class PersonalExam {
  const PersonalExam(this.name, this.startsAt, this.note);

  factory PersonalExam.fromJson(Map<String, dynamic> json) => PersonalExam(
    json['name'] as String,
    DateTime.fromMillisecondsSinceEpoch(json['startsAt'] as int),
    json['note'] as String,
  );

  final String name, note;
  final DateTime startsAt;

  Map<String, dynamic> toJson() => {
    'name': name,
    'startsAt': startsAt.millisecondsSinceEpoch,
    'note': note,
  };
}

Future<List<PersonalExam>> readCountdowns() async {
  final raw = await platform.invokeMethod<String>('loadCountdowns');
  final records = jsonDecode(raw ?? '[]') as List<dynamic>;
  return records
      .map((item) => PersonalExam.fromJson(item as Map<String, dynamic>))
      .toList();
}

Future<List<ScheduledExam>> readHomeCountdowns() async => [
  for (final exam in await readCountdowns())
    ScheduledExam.personal(exam.name, exam.startsAt, exam.note),
];

Future<void> saveCountdowns(List<PersonalExam> exams) =>
    platform.invokeMethod<void>('saveCountdowns', jsonEncode(exams));
