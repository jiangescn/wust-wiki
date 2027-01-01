import 'package:flutter/material.dart';

import '../academic/models.dart';
import '../archive_motion.dart';
import '../balanced_text.dart';
import '../course_tile.dart';
import '../expressive.dart';
import '../personal_schedule.dart';
import '../wiki_motion.dart';
import '../wiki_style.dart';
import 'week_labels.dart';

/// The week grid, day heading and home agenda all open this same sheet.
Future<void> showCourseDetails(
  BuildContext context, {
  required Map<String, int> colors,
  required List<Lesson> lessons,
  required int week,
  required int day,
  int? from,
  int? to,
  required List times,
  required String campus,
  required void Function(Lesson, bool)? onManage,
}) async {
  final action = await showWikiSheet<(Lesson, bool)>(
    context,
    (_) => _CourseDetails(
      colors: colors,
      lessons: lessons,
      week: week,
      day: day,
      from: from,
      to: to,
      times: times,
      campus: campus,
      canManage: onManage != null,
    ),
  );
  if (action != null && context.mounted) onManage?.call(action.$1, action.$2);
}

class _CourseDetails extends StatelessWidget {
  final Map<String, int> colors;
  const _CourseDetails({
    required this.colors,
    required this.lessons,
    required this.week,
    required this.day,
    required this.from,
    required this.to,
    required this.times,
    required this.campus,
    required this.canManage,
  });
  final List<Lesson> lessons;
  final int week, day;
  final int? from, to;
  final List times;
  final String campus;
  final bool canManage;

  String dayTimes(Lesson lesson) {
    final labels = [
      for (final range in consecutiveRanges(lesson.sections!))
        if (range.end <= times.length)
          '${times[range.start - 1][0]}–${times[range.end - 1][1]}'
        else
          '第 ${range.start == range.end ? range.start : "${range.start}–${range.end}"} 节',
    ];
    return '${labels.join('、')} · ${campus}作息';
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final from = this.from, to = this.to;
    final time = from != null && to != null && to <= times.length
        ? '${times[from - 1][0]}–${times[to - 1][1]}'
        : '';
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .74,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            ArchivePart(
              start: .12,
              end: .78,
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    from == null
                        ? '${weekDayLabels[day - 1]} · 第 $week 周'
                        : '${weekDayLabels[day - 1]} · 第 ${from == to ? from : "$from–$to"} 节',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
            if (time.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: ArchivePart(
                  start: .20,
                  end: .90,
                  travel: const Offset(-8, 0),
                  child: Text(
                    MediaQuery.textScalerOf(context).scale(14) > 21
                        ? '$time\n${campus}作息'
                        : '$time · ${campus}作息',
                    style: TextStyle(color: c.onSurfaceVariant),
                  ),
                ),
              ),
            const SizedBox(height: 14),
            if (lessons.isEmpty) const ArchiveText('当天没有已安排的课程'),
            for (final l in lessons)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: WikiStyle.classic(context)
                        ? c.surfaceContainerLow
                        : c.panel,
                    border: WikiStyle.classic(context)
                        ? Border.all(color: c.outlineVariant)
                        : null,
                    borderRadius: BorderRadius.circular(
                      WikiStyle.classic(context) ? 14 : 24,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 4,
                              height: 20,
                              decoration: BoxDecoration(
                                color: courseCellColors(
                                  context.design,
                                  c,
                                  l.name,
                                  colors[l.name]!,
                                  classic: WikiStyle.classic(context),
                                ).accent,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ArchivePart(
                                start: .28,
                                end: .96,
                                travel: const Offset(-8, 0),
                                child: BalancedText(
                                  l.name,
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            if (WikiStyle.classic(context))
                              Text(
                                l.weeks!.contains(week) ? '本周' : '其他周',
                                style: TextStyle(
                                  color: c.onSurfaceVariant,
                                  fontSize: 12,
                                ),
                              )
                            else
                              Container(
                                decoration: BoxDecoration(
                                  color: l.weeks!.contains(week)
                                      ? c.primaryContainer
                                      : c.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                child: ArchiveText(
                                  l.weeks!.contains(week) ? '本周' : '其他周',
                                  style: Theme.of(context).textTheme.labelMedium
                                      ?.copyWith(
                                        color: l.weeks!.contains(week)
                                            ? c.onPrimaryContainer
                                            : c.onSurfaceVariant,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        for (final e in <String, String>{
                          if (l case final PersonalLesson personal)
                            '来源': personal.sourceLabel,
                          if (l case PersonalLesson(
                            time: PersonalTime(:final date?),
                          ))
                            '上课日期': dateLabel(date),
                          if (from == null) '时间': dayTimes(l),
                          if (l.timetablePlace.isNotEmpty)
                            '教室': l.timetablePlace,
                          if ((l.data['teacher'] ?? '')
                              .toString()
                              .trim()
                              .isNotEmpty)
                            '教师': l.data['teacher'].toString(),
                          if ((l.data['teachingClass'] ?? '')
                              .toString()
                              .trim()
                              .isNotEmpty)
                            '教学班': l.data['teachingClass'].toString(),
                          if ((l.data['campus'] ?? '')
                              .toString()
                              .trim()
                              .isNotEmpty)
                            '校区': l.data['campus'].toString(),
                          if ((l.data['group'] ?? '')
                              .toString()
                              .trim()
                              .isNotEmpty)
                            '分组': l.data['group'].toString(),
                          '周次': l is PersonalLesson
                              ? formatNumberRanges(l.weeks!)
                              : '${l.data['weeks']}',
                          if (from == null ||
                              l.day != day ||
                              l.sections!.first != from ||
                              l.sections!.last != to ||
                              l.sections!.length != to! - from + 1)
                            '节次':
                                '${weekDayLabels[l.day - 1]} · 第 ${formatNumberRanges(l.sections!)} 节',
                          if (l case PersonalLesson(:final course)
                              when course.note.isNotEmpty)
                            '备注': course.note,
                        }.entries)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ArchiveText(
                                  e.key,
                                  style: TextStyle(color: c.onSurfaceVariant),
                                ),
                                const SizedBox(width: 14),
                                Expanded(child: BalancedText(e.value)),
                              ],
                            ),
                          ),
                        if (canManage)
                          Wrap(
                            spacing: 8,
                            children: [
                              TextButton.icon(
                                onPressed: () =>
                                    Navigator.pop(context, (l, false)),
                                icon: const Icon(Icons.add, size: 18),
                                label: const ArchiveText('添加上课时间'),
                              ),
                              if (l is PersonalLesson)
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, (l, true)),
                                  child: const ArchiveText('编辑时段'),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
