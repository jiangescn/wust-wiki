import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../balanced_text.dart';
import '../blog_surface.dart';
import '../exam_schedule.dart';
import '../expressive.dart';
import '../wiki_style.dart';

class ExamSingleLine extends StatelessWidget {
  const ExamSingleLine(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: child,
  );
}

class SchoolExamRow extends StatelessWidget {
  const SchoolExamRow(this.exam, {required this.now, super.key});

  final ScheduledExam exam;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final colors = context.design.resolve(
      ColorZone.countdown,
      c,
      fill: WikiStyle.classic(context) ? c.surface : c.panel,
    );
    final details = exam.details;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: BlogPanel(
        SelectionArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ExamDetails(exam: exam, now: now, tones: colors),
              if (details.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      for (final part in details)
                        ExamSingleLine(
                          ArchiveText(
                            part,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: colors.muted),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        quiet: true,
        zone: ColorZone.countdown,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    );
  }
}

/// Shared by the countdown, its settings preview, and expanded home exams.
/// The right column keeps the same edge even when a title needs multiple lines.
class ExamDetails extends StatelessWidget {
  const ExamDetails({
    required this.exam,
    required this.now,
    required this.tones,
    this.zone = ColorZone.countdown,
    this.menu,
    this.countdown,
    super.key,
  });

  final ScheduledExam exam;
  final DateTime now;
  final AreaColors tones;
  final ColorZone zone;
  final Widget? menu, countdown;

  static final _clock = RegExp(r'^\d{4}[-/]\d{1,2}[-/]\d{1,2}[\sT]+(.+)$');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final type = theme.textTheme;
    final start = exam.startsAt;
    final remaining = start?.difference(now);
    final upcoming = remaining != null && remaining > Duration.zero;
    final timeInk = tones.accentChanged || theme.brightness == Brightness.dark
        ? tones.emphasis
        : tones.ink;
    final title = BalancedText(
      exam.name,
      style: type.titleMedium?.copyWith(
        color: tones.ink,
        fontWeight: FontWeight.w700,
      ),
    );
    final info = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (menu == null)
          title
        else
          Row(
            children: [
              Flexible(child: title),
              menu!,
            ],
          ),
        if (exam.room.isNotEmpty) ...[
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 2,
            children: [
              if (exam.venue.isNotEmpty)
                BalancedText(
                  exam.venue,
                  style: type.bodySmall?.copyWith(color: tones.muted),
                ),
              if (exam.seat.isNotEmpty)
                ExamSingleLine(
                  ArchiveText(
                    exam.seat,
                    style: type.bodySmall?.copyWith(color: tones.muted),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
    final date = exam.isPersonal
        ? start?.toLocal()
        : start?.toUtc().add(const Duration(hours: 8));
    final hours = switch (date) {
      null => exam.time.isEmpty ? '时间待公布' : exam.time,
      _ when exam.isPersonal => examClockTime(context, date),
      _ => _clock.firstMatch(exam.time)?.group(1) ?? exam.time,
    };
    final schedule = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (date != null)
          ExamSingleLine(
            ArchiveText(
              '${date.year}年${date.month}月${date.day}日',
              textAlign: TextAlign.end,
              style: type.bodySmall?.copyWith(color: tones.muted),
            ),
          ),
        ExamSingleLine(
          ArchiveText(
            hours,
            textAlign: TextAlign.end,
            style: type.labelLarge?.copyWith(
              color: date == null ? tones.muted : timeInk,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
    final badge = upcoming
        ? countdown ??
              ExamTimeBadge(remaining, zone: zone, manual: menu != null)
        : menu == null
        ? null
        : ArchiveText(
            '已到时间',
            style: type.labelMedium?.copyWith(color: tones.muted),
          );
    final timing = Column(
      key: const ValueKey('exam-timing'),
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (badge != null) ...[
          ExamSingleLine(badge),
          const SizedBox(height: 5),
        ],
        schedule,
      ],
    );
    return LayoutBuilder(
      builder: (context, bounds) {
        final scale = MediaQuery.textScalerOf(context);
        if (bounds.maxWidth < scale.scale(222)) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              info,
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerRight, child: timing),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: info),
            const SizedBox(width: 12),
            SizedBox(
              width: scale.scale(112).clamp(0.0, bounds.maxWidth * .44),
              child: timing,
            ),
          ],
        );
      },
    );
  }
}

class ExamTimeBadge extends StatelessWidget {
  const ExamTimeBadge(
    this.remaining, {
    this.zone = ColorZone.countdown,
    this.manual = false,
    super.key,
  });
  final ColorZone zone;
  final bool manual;

  final Duration remaining;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final custom = context.design.style(zone).accent;
    final classic = WikiStyle.classic(context);
    final fill = custom == null
        ? ColorZone.defaultAccent(zone, colors, classic: classic)
        : opaque(custom);
    final ink = custom == null
        ? ColorZone.onExamAccent(colors, classic: classic)
        : readableInk(fill, colors.onPrimary);
    final (count, unit) = remaining.inDays > 0
        ? (remaining.inDays, '天')
        : remaining.inHours > 0
        ? (remaining.inHours, '小时')
        : (
            (remaining.inMilliseconds / Duration.millisecondsPerMinute).ceil(),
            '分钟',
          );
    final digits = theme.textTheme.headlineSmall?.copyWith(
      color: ink,
      fontWeight: FontWeight.w800,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(
          WikiStyle.classic(context) ? 12 : 22,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: manual
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ArchiveText('$count', style: digits),
                  const SizedBox(width: 4),
                  ArchiveText(
                    unit,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              )
            : Text.rich(
                TextSpan(
                  text: '还有 ',
                  children: [
                    TextSpan(text: '$count', style: digits),
                    TextSpan(text: ' $unit'),
                  ],
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                softWrap: false,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
  }
}

String examClockTime(BuildContext context, DateTime value) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(value),
      alwaysUse24HourFormat: true,
    );
