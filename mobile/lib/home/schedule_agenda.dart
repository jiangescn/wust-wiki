import 'package:flutter/material.dart';

import '../academic/models.dart';
import '../archive_motion.dart';
import '../balanced_text.dart';
import '../daily_timeline.dart';
import '../expressive.dart';
import '../home_clock.dart';
import '../home_layout.dart';
import '../page_effect.dart';
import '../personal_schedule.dart';
import '../responsive_layout.dart';
import '../wiki_motion.dart';
import '../wiki_style.dart';

class ScheduleHeader extends StatelessWidget {
  const ScheduleHeader({
    required this.week,
    required this.now,
    required this.onOpen,
    required this.layout,
    required this.segments,
    this.title = '今日课表',
    this.date,
    this.preview = false,
    this.message,
    super.key,
  });
  final int? week;
  final DateTime now;
  final VoidCallback onOpen;
  final HomeLayout layout;
  final List<DailySegment> segments;
  final String title;
  final DateTime? date;
  final bool preview;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final classic = WikiStyle.classic(context);
    final design = context.design;
    final tones = design.resolve(
      ColorZone.schedule,
      colors,
      fill: classic ? colors.surface : colors.primaryContainer,
      ink: classic ? colors.onSurface : colors.onPrimaryContainer,
    );
    final ink = tones.ink;
    final face = layout.clock(classic: classic);
    final hasClock = face != ClockFace.hidden;
    final short =
        !preview &&
        WikiPageWidth.tablet(context) &&
        MediaQuery.sizeOf(context).height < 800;
    final day = date ?? now;
    final scaled = MediaQuery.textScalerOf(context).scale(14);
    return Material(
      clipBehavior: Clip.antiAlias,
      color: classic && !tones.fillChanged && !preview
          ? Colors.transparent
          : tones.fill,
      borderRadius: classic
          ? BorderRadius.circular(design.corner(10))
          : message == null && !preview
          ? segmentCorners(0, 2, outside: design.corner(30))
          : BorderRadius.circular(design.corner(30)),
      child: Semantics(
        button: true,
        hint: '打开完整课表',
        child: InkWell(
          key: ValueKey(preview ? 'schedule-preview' : 'schedule-link'),
          onTap: onOpen,
          child: Padding(
            padding: classic
                ? const EdgeInsets.symmetric(vertical: 4)
                : EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: short ? 10 : 16,
                  ),
            child: LayoutBuilder(
              builder: (context, box) {
                final side =
                    ((box.maxWidth - 12 * scaled).clamp(
                              78.0,
                              short ? 96.0 : 108.0,
                            ) *
                            layout.clockSize)
                        .clamp(54.0, box.maxWidth.clamp(54.0, 148.0));
                final vertical =
                    hasClock && box.maxWidth - side - 12 < 9 * scaled + 22;
                final leading = layout.clockLeading;
                final caption = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (classic && design.showDate)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: BalancedText(
                          '${day.month}月${day.day}日  星期${'一二三四五六日'[day.weekday - 1]}',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: tones.accentChanged
                                ? tones.emphasis
                                : tones.fillChanged
                                ? ink
                                : colors.primary,
                          ),
                        ),
                      ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Semantics(
                            header: true,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: ArchiveText(
                                title,
                                maxLines: 1,
                                style: theme.textTheme.headlineMedium?.copyWith(
                                  fontSize: classic ? 23 : 27,
                                  fontWeight: FontWeight.w800,
                                  color: ink,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        if (!preview)
                          Icon(
                            Icons.chevron_right_rounded,
                            color: tones.accentChanged ? tones.emphasis : ink,
                          ),
                      ],
                    ),
                    if (week != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: ArchiveText(
                          '第 $week 周',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: tones.accentChanged ? tones.emphasis : ink,
                          ),
                        ),
                      ),
                    if (!preview)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: ArchiveText(
                            '完整课表',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: tones.accentChanged ? tones.emphasis : ink,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    if (message != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: BalancedText(
                          message!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: ink,
                          ),
                        ),
                      ),
                  ],
                );
                if (!hasClock) return caption;
                final clock = HomeClock(
                  face,
                  now,
                  side: side,
                  segments: segments,
                );
                if (vertical) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: leading
                            ? Alignment.centerLeft
                            : Alignment.centerRight,
                        child: clock,
                      ),
                      const SizedBox(height: 6),
                      caption,
                    ],
                  );
                }
                return Row(
                  children: [
                    if (leading) ...[clock, const SizedBox(width: 12)],
                    Expanded(child: caption),
                    if (!leading) ...[const SizedBox(width: 12), clock],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// One week of local lessons, anchored at today. A selection may cross the
/// teaching-week boundary or the end of the current term.
typedef AgendaSlot = ({Lesson lesson, int start, int end});

class AgendaDay {
  AgendaDay(this.date, this.week, Iterable<Lesson> courses) {
    for (final lesson in courses) {
      if (!lesson.placed ||
          lesson.day != date.weekday ||
          !lesson.weeks!.contains(week))
        continue;
      for (final range in consecutiveRanges(lesson.sections!)) {
        slots.add((lesson: lesson, start: range.start, end: range.end));
      }
    }
    slots.sort((a, b) => a.start.compareTo(b.start));
  }

  final DateTime date;
  final int? week;
  final slots = <AgendaSlot>[];
  String get weekday => '周${'一二三四五六日'[date.weekday - 1]}';
}

class AgendaDates extends StatelessWidget {
  const AgendaDates({
    required this.days,
    required this.selected,
    required this.onSelect,
    required this.accents,
    super.key,
  });

  final List<AgendaDay> days;
  final AgendaDay selected;
  final ValueChanged<DateTime> onSelect;
  final Map<String, Color> accents;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tone = AreaContent.accentOf(context);
    final accent = tone?.emphasis ?? colors.primary;
    final fill = tone?.accent ?? colors.primary;
    final onFill = tone?.onAccent ?? colors.onPrimary;
    final duration =
        WikiMotion.reduced(context) ||
            pageEffectOf(context, MotionScene.cards) == PageEffect.none
        ? Duration.zero
        : context.design.transitions.duration(
            const Duration(milliseconds: 180),
          );

    Widget cell(AgendaDay day) {
      final date = day.date;
      final active = selected == day;
      final today = day == days.first;
      final label = today ? '今天' : day.weekday;
      final ink = active
          ? onFill
          : today
          ? accent
          : colors.onSurface;
      final radius = BorderRadius.circular(context.design.corner(18));
      return Expanded(
        child: Semantics(
          selected: active,
          button: true,
          label:
              '${date.month}月${date.day}日 $label，${day.slots.isEmpty ? '无课' : '${day.slots.length} 个时段'}',
          child: Material(
            animationDuration: duration,
            color: active ? fill : fill.withValues(alpha: 0),
            borderRadius: radius,
            child: InkWell(
              key: ValueKey('home-day-${date.weekday}'),
              borderRadius: radius,
              onTap: () => onSelect(date),
              child: ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 7,
                    horizontal: 2,
                  ),
                  child: Column(
                    children: [
                      ArchiveText(
                        label,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: active || today
                              ? ink
                              : colors.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: ArchiveText(
                          date.day == 1 ? '${date.month}/1' : '${date.day}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: ink,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      SizedBox(
                        height: 5,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          spacing: 3,
                          children: [
                            for (final slot in day.slots.take(5))
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: active
                                      ? ink
                                      : tone?.accentChanged == true
                                      ? accent
                                      : accents[slot.lesson.name] ?? accent,
                                ),
                                child: const SizedBox.square(dimension: 5),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      key: const ValueKey('home-week-strip'),
      children: [for (final day in days) cell(day)],
    );
  }
}

/// Only this part of today's card depends on the user's expansion choice.
class TodayAgenda extends StatefulWidget {
  const TodayAgenda({
    required this.count,
    required this.compact,
    required this.full,
    required this.largeText,
    this.openByDefault = false,
    super.key,
  });
  final int count;
  final Widget compact, full;
  final bool largeText, openByDefault;
  @override
  State<TodayAgenda> createState() => _TodayAgendaState();
}

class _TodayAgendaState extends State<TodayAgenda> {
  bool? _expanded;
  bool get expanded => _expanded ?? widget.openByDefault;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      WikiSwap(
        key: const ValueKey('home-today-content'),
        showSecond: expanded,
        first: widget.compact,
        second: widget.full,
      ),
      TextButton(
        onPressed: () => setState(() => _expanded = !expanded),
        child: BalancedText(
          expanded
              ? '收起今日课表'
              : widget.largeText
              ? '全部 ${widget.count} 个时段'
              : '展开今日全部 ${widget.count} 个时段',
        ),
      ),
    ],
  );
}

class TodayPeriodRow extends StatelessWidget {
  const TodayPeriodRow({
    required this.lesson,
    required this.sections,
    required this.start,
    required this.end,
    required this.now,
    required this.accent,
    required this.next,
    this.inClass = false,
    this.compact = false,
  });
  final Lesson lesson;
  final String sections;
  final int? now;
  final bool next, inClass, compact;
  final Color accent;
  final String? start, end;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final hasTime = start != null && end != null;
    final design = context.design;
    final stacked = MediaQuery.textScalerOf(context).scale(14) > 20;
    final teacher = lesson.data['teacher']?.toString().trim() ?? '';
    final place = lesson.timetablePlace;
    final startMinute = clockMinutes(start), endMinute = clockMinutes(end);
    final now = this.now;
    final active = now != null && periodInProgress(startMinute, endMinute, now);
    final finished = now != null && endMinute != null && now >= endMinute;
    final until = startMinute == null || now == null ? null : startMinute - now;
    final focus =
        active ||
        (now != null &&
            !inClass &&
            next &&
            startMinute != null &&
            endMinute != null &&
            startMinute < endMinute &&
            startMinute > now &&
            startMinute - now <= 30);
    final status = active
        ? '上课中'
        : next && until != null && until > 0
        ? [
            if (until >= 60) '${until ~/ 60} 小时',
            if (until % 60 != 0) '${until % 60} 分钟',
            '后开始',
          ].join(' ').replaceFirst(' 后开始', '后开始')
        : null;
    Widget courseTitle(TextStyle? style) {
      final name = BalancedText(lesson.name, style: style);
      if (status == null) return name;
      final emphasis = TextStyle(
        color: !focus
            ? colors.onSurfaceVariant
            : WikiStyle.classic(context)
            ? colors.primary
            : colors.onPrimaryContainer,
        fontWeight: focus ? FontWeight.w800 : FontWeight.w500,
      );
      final line = TextSpan(
        style: DefaultTextStyle.of(context).style.merge(style),
        children: [
          TextSpan(text: '$status · ', style: emphasis),
          TextSpan(text: lesson.name),
        ],
      );
      return LayoutBuilder(
        builder: (context, box) {
          // Keep the compact row when it fits. A long countdown must never
          // push the course name beyond the right edge of the card.
          final measure = TextPainter(
            text: line,
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            locale: Localizations.maybeLocaleOf(context),
            maxLines: 1,
          );
          try {
            measure.layout(maxWidth: box.maxWidth);
            if (!measure.didExceedMaxLines) return Text.rich(line);
          } finally {
            measure.dispose();
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              name,
              BalancedText(
                status,
                style: Theme.of(context).textTheme.labelMedium?.merge(emphasis),
              ),
            ],
          );
        },
      );
    }

    if (WikiStyle.classic(context)) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: compact ? 4 : 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 8, top: 6),
              child: Icon(
                Icons.circle,
                size: 8,
                color: finished ? accent.withValues(alpha: .54) : accent,
              ),
            ),
            SizedBox(
              width: MediaQuery.textScalerOf(context)
                  .scale(55)
                  .clamp(68.0, 98.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ArchiveText(
                    hasTime ? start! : sections,
                    style: TextStyle(
                      color: finished ? colors.onSurfaceVariant : accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (hasTime)
                    ArchiveText(
                      end!,
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  courseTitle(
                    Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: finished
                          ? colors.onSurfaceVariant
                          : colors.onSurface,
                    ),
                  ),
                  BalancedText(
                    [
                      if (hasTime) sections,
                      if (design.showRooms && place.isNotEmpty) place,
                      if (design.showTeachers && teacher.isNotEmpty) teacher,
                      if (lesson case final PersonalLesson course)
                        course.sourceLabel,
                    ].join(' · '),
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    final font = Theme.of(context).textTheme;
    return Container(
      padding: EdgeInsets.symmetric(
        vertical: design.spacing(compact ? 5 : 10),
        horizontal: 10,
      ),
      decoration: BoxDecoration(
        color: focus ? colors.primaryContainer : null,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            margin: const EdgeInsets.only(right: 10),
            height: 34,
            width: 5,
            decoration: BoxDecoration(
              color: finished ? accent.withValues(alpha: .55) : accent,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          if (!stacked)
            SizedBox(
              width: MediaQuery.textScalerOf(context)
                  .scale(57)
                  .clamp(57.0, 92.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ArchiveText(
                    hasTime ? start! : sections,
                    style: font.titleMedium?.copyWith(
                      color: focus
                          ? colors.onPrimaryContainer
                          : finished
                          ? colors.onSurfaceVariant
                          : colors.onSurface,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (hasTime)
                    ArchiveText(
                      end!,
                      style: font.bodySmall?.copyWith(
                        color: focus
                            ? colors.onPrimaryContainer
                            : colors.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (stacked)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: ArchiveText(
                      hasTime ? '$start–$end' : sections,
                      style: font.labelMedium?.copyWith(
                        color: focus
                            ? colors.onPrimaryContainer
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                courseTitle(
                  font.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: focus
                        ? colors.onPrimaryContainer
                        : finished
                        ? colors.onSurfaceVariant
                        : colors.onSurface,
                  ),
                ),
                BalancedText(
                  [
                    if (hasTime) sections,
                    if (design.showRooms && place.isNotEmpty) place,
                    if (design.showTeachers && teacher.isNotEmpty) teacher,
                    if (lesson case final PersonalLesson course)
                      course.sourceLabel,
                  ].join(' · '),
                  style: font.bodySmall?.copyWith(
                    color: focus
                        ? colors.onPrimaryContainer
                        : colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
