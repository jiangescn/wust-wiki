import 'delayed_loading.dart';
import 'wiki_motion.dart';
import 'balanced_text.dart';
import 'home_clock.dart';
import 'home_layout.dart';

import 'package:flutter/material.dart';

import 'expressive.dart';

import 'academic.dart' show Lesson;
import 'countdown.dart';
import 'daily_timeline.dart';
import 'exam_schedule.dart';
import 'wiki_style.dart';
import 'personal_schedule.dart';

class ScheduleHeader extends StatelessWidget {
  const ScheduleHeader({
    required this.week,
    required this.now,
    required this.onOpen,
    required this.layout,
    required this.segments,
    this.preview = false,
    this.message,
    super.key,
  });
  final int? week;
  final DateTime now;
  final VoidCallback onOpen;
  final HomeLayout layout;
  final List<DailySegment> segments;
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
                : const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: LayoutBuilder(
              builder: (context, box) {
                final side =
                    ((box.maxWidth - 12 * scaled).clamp(78.0, 108.0) *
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
                          '${now.month}月${now.day}日  星期${'一二三四五六日'[now.weekday - 1]}',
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
                              child: Text(
                                '今日课表',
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
                        child: Text(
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
                          child: Text(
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

/// The exam request can complete after the home tools are already tappable.
/// Reserve the same space for loading, an empty week, and the next exam.
/// Only this part of today's card depends on the user's expansion choice.
class TodayAgenda extends StatefulWidget {
  const TodayAgenda({
    required this.count,
    required this.compact,
    required this.full,
    required this.largeText,
    super.key,
  });
  final int count;
  final Widget compact, full;
  final bool largeText;
  @override
  State<TodayAgenda> createState() => _TodayAgendaState();
}

class _TodayAgendaState extends State<TodayAgenda> {
  bool expanded = false;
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
        onPressed: () => setState(() => expanded = !expanded),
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

class HomeExamAgenda extends StatefulWidget {
  const HomeExamAgenda({
    required this.now,
    this.filter = const HomeExamFilter(),
    this.known = true,
    required this.exams,
    this.failed = false,
    this.progress,
    this.onRetry,
    required this.syncing,
    super.key,
  });
  final DateTime now;
  final HomeExamFilter filter;
  final bool known;
  final List<ScheduledExam>? exams;
  final bool failed, syncing;
  final VoidCallback? onRetry;
  final Widget? progress;

  @override
  State<HomeExamAgenda> createState() => _HomeExamAgendaState();
}

class _HomeExamAgendaState extends State<HomeExamAgenda> {
  bool expanded = false;

  @override
  void didUpdateWidget(HomeExamAgenda oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.exams == null) expanded = false;
  }

  @override
  Widget build(BuildContext context) {
    final next = widget.filter.visible(widget.exams ?? const [], widget.now);
    final open = expanded && next.isNotEmpty;
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, exam) in next.indexed) ...[
          if (index > 0) const Divider(height: 1),
          if (index == 0)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(() => expanded = false),
              child: Row(
                children: [
                  Expanded(
                    child: HomeExamRow(
                      exam: exam,
                      now: widget.now,
                      detailed: true,
                    ),
                  ),
                  const Icon(
                    Icons.keyboard_arrow_up,
                    size: 20,
                    semanticLabel: '收起考试安排',
                  ),
                ],
              ),
            )
          else
            HomeExamRow(exam: exam, now: widget.now, detailed: true),
        ],
        if (next.length > 1)
          Center(
            child: TextButton(
              onPressed: () => setState(() => expanded = false),
              child: const Text('收起考试安排'),
            ),
          ),
      ],
    );
    final pendingTime =
        widget.exams?.where((exam) => exam.startsAt == null).length ?? 0;
    final height = 24 + MediaQuery.textScalerOf(context).scale(16) * 3.4;
    final summary = SizedBox(
      height: height,
      child: next.isEmpty
          ? Align(
              alignment: Alignment.centerLeft,
              child: widget.syncing && pendingTime == 0
                  ? widget.progress ??
                        const DelayedLoading(child: Text('正在同步考试安排…'))
                  : widget.failed && !widget.syncing
                  ? TextButton.icon(
                      onPressed: widget.onRetry,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('同步失败，点击重试'),
                    )
                  : (widget.exams == null || !widget.known) && pendingTime == 0
                  ? const SizedBox.shrink()
                  : BalancedText(
                      pendingTime > 0
                          ? '$pendingTime 场考试时间待确认'
                          : widget.filter.manual
                          ? '暂无待考的自选考试'
                          : widget.filter.days == 14
                          ? '近两周暂无考试'
                          : '近 ${widget.filter.days} 天暂无考试',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
            )
          : InkWell(
              onTap: () => setState(() => expanded = true),
              borderRadius: BorderRadius.circular(10),
              child: Row(
                children: [
                  Expanded(
                    child: HomeExamRow(
                      exam: next.first,
                      now: widget.now,
                      summaryCount: next.length,
                    ),
                  ),
                  const Icon(
                    Icons.keyboard_arrow_down,
                    size: 20,
                    semanticLabel: '展开考试安排',
                  ),
                ],
              ),
            ),
    );
    return WikiSwap(
      key: const ValueKey('home-exam-content'),
      showSecond: open,
      first: summary,
      second: details,
    );
  }
}

class HomeExamRow extends StatelessWidget {
  const HomeExamRow({
    required this.exam,
    required this.now,
    this.summaryCount,
    this.detailed = false,
    super.key,
  });
  final int? summaryCount;
  final bool detailed;

  final ScheduledExam exam;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tones = context.design.resolve(
      ColorZone.exams,
      theme.colorScheme,
      fill: WikiStyle.classic(context)
          ? theme.colorScheme.surface
          : theme.colorScheme.panel,
    );
    if (detailed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: ExamDetails(
          exam: exam,
          now: now,
          tones: tones,
          zone: ColorZone.exams,
        ),
      );
    }
    final start = exam.startsAt!;
    final compact = summaryCount != null;
    final large =
        !compact &&
        (MediaQuery.textScalerOf(context).scale(14) > 19 ||
            MediaQuery.textScalerOf(context).scale(16) *
                    exam.name.runes.length >
                (MediaQuery.sizeOf(context).width - 78) * .6);
    final local = start.toUtc().add(const Duration(hours: 8));
    final date = '${local.month}月${local.day}日';
    final time = clockLabel(local.hour * 60 + local.minute);
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BalancedText(
          exam.name,
          maxLines: compact ? 1 : null,
          overflow: compact ? TextOverflow.ellipsis : null,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        if (exam.room.isNotEmpty)
          BalancedText(
            exam.room,
            style: secondary,
            maxLines: compact ? 1 : null,
            overflow: compact ? TextOverflow.ellipsis : null,
          ),
        if (compact && summaryCount! > 1)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('共 $summaryCount 场', style: secondary, maxLines: 1),
          ),
      ],
    );
    final badge = FittedBox(
      fit: BoxFit.scaleDown,
      child: ExamTimeBadge(start.difference(now), zone: ColorZone.exams),
    );
    final dateLabel = Text(
      '$date $time',
      textAlign: TextAlign.end,
      style: tones.accentChanged
          ? secondary?.copyWith(
              color: tones.emphasis,
              fontWeight: FontWeight.w700,
            )
          : secondary,
    );
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 4 : 8),
      child: large
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                details,
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [badge, dateLabel],
                ),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: details),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      badge,
                      const SizedBox(height: 4),
                      FittedBox(fit: BoxFit.scaleDown, child: dateLabel),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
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
  });
  final Lesson lesson;
  final String sections;
  final int now;
  final bool next, inClass;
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
    final active = periodInProgress(startMinute, endMinute, now);
    final finished = endMinute != null && now >= endMinute;
    final until = startMinute == null ? null : startMinute - now;
    final focus =
        active ||
        (!inClass &&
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
        padding: const EdgeInsets.symmetric(vertical: 8),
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
                  Text(
                    hasTime ? start! : sections,
                    style: TextStyle(
                      color: finished ? colors.onSurfaceVariant : accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (hasTime)
                    Text(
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
        vertical: design.spacing(10),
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
                  Text(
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
                    Text(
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
                    child: Text(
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
