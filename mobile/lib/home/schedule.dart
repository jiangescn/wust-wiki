import 'package:flutter/material.dart';

import '../academic/timetable_source.dart' show TimetableSource;
import '../archive_motion.dart';
import '../balanced_text.dart';
import '../blog_surface.dart';
import '../course_editor.dart';
import '../course_tile.dart';
import '../daily_timeline.dart';
import '../expressive.dart';
import '../home_layout.dart';
import '../json_types.dart';
import '../native_data.dart';
import '../page_effect.dart';
import '../responsive_layout.dart';
import '../timetable/course_details.dart';
import '../wiki_motion.dart';
import '../wiki_style.dart';
import 'schedule_agenda.dart';

typedef AgendaSelection = ({DateTime anchor, DateTime date});

class HomeSchedule extends StatelessWidget {
  const HomeSchedule({
    super.key,
    required this.store,
    required this.now,
    required this.selection,
    required this.refreshingToday,
    required this.onSelect,
    required this.syncToday,
    required this.fullSchedule,
    required this.builder,
  });
  final TimetableSource store;
  final DateTime now;
  final AgendaSelection? selection;
  final bool refreshingToday;
  final ValueChanged<AgendaSelection> onSelect;
  final VoidCallback syncToday, fullSchedule;
  final Widget Function(
    int? week,
    List<DailySegment> segments,
    Widget Function(HomeLayout, WikiDesign) timetable,
  )
  builder;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final classic = WikiStyle.classic(context);
    Widget _classicPanel(Widget child, {Color? fill}) => Material(
      color: fill ?? colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );

    final selection = this.selection;
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 22;
    final anchor = DateTime.utc(now.year, now.month, now.day);
    final lessons = store.displayedLessons;
    final design = context.design;
    final tablet = WikiPageWidth.tablet(context);
    final showWeek =
        tablet &&
        design.showDate &&
        !store.homeLayout.hiddenPanels.contains(HomePanel.schedule) &&
        (store.schedule != null || lessons.isNotEmpty) &&
        store.courseWeekOn(anchor) != null;
    final days = <AgendaDay>[];
    for (var i = 0; i < (showWeek ? 7 : 1); i++) {
      final date = anchor.add(Duration(days: i));
      final week = store.courseWeekOn(date);
      if (i > 0 && week == null) break;
      days.add(AgendaDay(date, week, lessons));
    }
    final selected = selection != null && selection.anchor == anchor
        ? days.firstWhere(
            (day) => day.date == selection.date,
            orElse: () => days.first,
          )
        : days.first;
    final isToday = selected == days.first;
    final week = selected.week;
    final slots = selected.slots;
    final showStrip = days.length > 1;
    final title = isToday
        ? '今日课表'
        : selected.date.difference(anchor).inDays == 1
        ? '明日课表'
        : '${selected.weekday}课表';
    final visibleCourses = {
      for (final day in days)
        for (final slot in day.slots) slot.lesson.name,
    };
    final courseNames =
        lessons
            .where((l) => classic || l.placed)
            .map((lesson) => lesson.name)
            .toSet()
            .toList()
          ..sort();

    final courseAccents = {
      for (final (i, name) in courseNames.indexed)
        if (visibleCourses.contains(name))
          name: design
              .resolve(
                WikiDesign.course(name),
                colors,
                parent: ColorZone.lessons,
                fill: colors.panel,
                fallbackAccent: design.courses.palette != CoursePalette.original
                    ? coursePaletteTone(
                        colors,
                        i,
                        design.courses,
                        classic: classic,
                      ).accent
                    : classic
                    ? blogTint(
                        context,
                        const [220.0, 178.0, 266.0, 32.0, 154.0, 342.0][i % 6],
                      )
                    : courseTone(colors, i).accent,
              )
              .accent,
    };
    final status = !store.initialized
        ? 'loading'
        : store.schedule == null && lessons.isEmpty
        ? 'missing'
        : week == null
        ? 'unknown'
        : 'ready';
    final uncertain = lessons.any(
      (l) => !l.placed && (l.day == 0 || l.day == selected.date.weekday),
    );
    final syncingToday = refreshingToday || store.syncingSchedule;
    final message = switch (status) {
      'missing' => syncingToday ? '正在同步课表…' : '课表尚未同步',
      'loading' => '正在读取课表',
      'unknown' => '当前教学周待确认',
      _ =>
        uncertain
            ? '部分排课时间待确认'
            : isToday
            ? '今日无课'
            : '当天无课',
    };
    return FutureBuilder<Json>(
      future: nativeData,
      builder: (_, snapshot) {
        final times = snapshot.data?['times']?[store.campus] as List? ?? [];
        final nowMinute = now.hour * 60 + now.minute;
        final byDay = {
          for (final day in {selected, days.first})
            day: [
              for (final slot in day.slots)
                (
                  lesson: slot.lesson,
                  sections: slot.start == slot.end
                      ? '第 ${slot.start} 节'
                      : '第 ${slot.start}–${slot.end} 节',
                  start: slot.start <= times.length
                      ? times[slot.start - 1][0] as String?
                      : null,
                  end: slot.end <= times.length
                      ? times[slot.end - 1][1] as String?
                      : null,
                  accent: courseAccents[slot.lesson.name] ?? colors.primary,
                ),
            ],
        };
        final periods = byDay[selected]!;
        List<DailySegment> segmentsFor(AgendaDay day) {
          final segments = <DailySegment>[];
          for (final period in byDay[day]!) {
            final start = clockMinutes(period.start),
                end = clockMinutes(period.end);
            if (start != null && end != null && start < end) {
              segments.add((start: start, end: end, color: period.accent));
            }
          }
          return segments;
        }

        final segments = segmentsFor(selected);
        // The clock and the editor preview always describe the actual day.
        final todaySegments = isToday ? segments : segmentsFor(days.first);
        final timing = dailyTiming(segments, nowMinute);
        Widget timetable(HomeLayout layout, WikiDesign style) {
          final agenda = style.resolve(
            ColorZone.agenda,
            colors,
            fill: classic ? colors.surface : colors.panel,
          );
          final upcoming = periods.indexWhere(
            (p) => (clockMinutes(p.end) ?? 1440) > nowMinute,
          );
          final focus = periods.isEmpty
              ? null
              : upcoming == -1
              ? periods.last
              : periods[upcoming];
          final compact = periods.indexed
              .where(
                (item) =>
                    periods.length <= 2 ||
                    item.$2.sections == focus?.sections ||
                    (item.$2.start != null && item.$2.start == focus?.start),
              )
              .toList();
          Widget rowsFor(bool all) {
            final rows = all ? periods.indexed.toList() : compact;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, period) in rows) ...[
                  if (i != rows.first.$1)
                    classic
                        ? const Divider(height: 1)
                        : const SizedBox(height: 2),
                  ArchivePart.staggered(
                    i + 2,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(design.corner(14)),
                      onTap: () => showCourseDetails(
                        context,
                        colors: {
                          for (final (n, name) in courseNames.indexed) name: n,
                        },
                        lessons: [period.lesson],
                        week: week!,
                        day: selected.date.weekday,
                        from: slots[i].start,
                        to: slots[i].end,
                        times: times,
                        campus: store.campus == 'qingshan' ? '青山' : '黄家湖',
                        onManage: (source, edit) => openCourseEditor(
                          context,
                          store,
                          week,
                          source: source,
                          edit: edit,
                        ),
                      ),
                      child: TodayPeriodRow(
                        lesson: period.lesson,
                        sections: period.sections,
                        start: period.start,
                        end: period.end,
                        now: isToday ? nowMinute : null,
                        accent: agenda.accentChanged
                            ? agenda.emphasis
                            : period.accent,
                        next:
                            isToday &&
                            timing.nextStart != null &&
                            clockMinutes(period.start) == timing.nextStart,
                        inClass: isToday && timing.inClass,
                        compact: tablet && slots.length > 1,
                      ),
                    ),
                  ),
                ],
              ],
            );
          }

          final dayBody = ArchiveBatch(
            revision: selected.date,
            scene: MotionScene.cards,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (layout.timeline && slots.isNotEmpty)
                  DailyTimeline(
                    segments: segments,
                    now: isToday ? nowMinute : null,
                  ),
                if (isToday && compact.length < periods.length)
                  TodayAgenda(
                    count: periods.length,
                    compact: rowsFor(false),
                    full: rowsFor(true),
                    largeText: largeText,
                    openByDefault:
                        tablet &&
                        periods.length <= 3 &&
                        MediaQuery.sizeOf(context).height >= 740 &&
                        MediaQuery.textScalerOf(context).scale(16) <= 19,
                  )
                else
                  rowsFor(true),
                if (showStrip && slots.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Center(child: ArchiveText(message)),
                  ),
              ],
            ),
          );
          final timeline = AreaContent(
            agenda,
            child: !showStrip
                ? dayBody
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AgendaDates(
                        days: days,
                        selected: selected,
                        accents: courseAccents,
                        onSelect: (date) {
                          if (date == selected.date) return;
                          onSelect((anchor: anchor, date: date));
                        },
                      ),
                      const SizedBox(height: 5),
                      AnimatedSize(
                        alignment: Alignment.topCenter,
                        duration:
                            WikiMotion.reduced(context) ||
                                pageEffectOf(context, MotionScene.cards) ==
                                    PageEffect.none
                            ? Duration.zero
                            : design.transitions.duration(
                                const Duration(milliseconds: 220),
                              ),
                        curve: WikiMotion.ease,
                        child: dayBody,
                      ),
                    ],
                  ),
          );
          final syncAction = TextButton.icon(
            onPressed: syncingToday ? null : syncToday,
            icon: const Icon(Icons.sync_rounded),
            label: BalancedText(
              store.needsVerification
                  ? '继续验证并同步'
                  : store.needsLogin
                  ? '登录并同步课表'
                  : '同步课表',
            ),
          );
          if (classic) {
            return _classicPanel(
              Padding(
                padding: tablet
                    ? const EdgeInsets.symmetric(horizontal: 16, vertical: 8)
                    : const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ArchivePart.staggered(
                      0,
                      child: ScheduleHeader(
                        title: title,
                        date: selected.date,
                        segments: todaySegments,
                        layout: layout,
                        now: now,
                        week: week,
                        onOpen: fullSchedule,
                      ),
                    ),
                    if (status == 'missing') syncAction,
                    const SizedBox(height: 9),
                    if (showStrip || slots.isNotEmpty)
                      ColoredBox(
                        color: agenda.fillChanged
                            ? agenda.fill
                            : Colors.transparent,
                        child: timeline,
                      ),
                    if (!showStrip && slots.isEmpty ||
                        slots.isNotEmpty && uncertain)
                      ArchivePart(
                        start: .32,
                        end: 1,
                        travel: const Offset(-5, 0),
                        child: Text(
                          message,
                          style: TextStyle(color: colors.onSurfaceVariant),
                        ),
                      ),
                  ],
                ),
              ),
              fill: Color.alphaBlend(
                colors.primary.withValues(alpha: .055),
                colors.surface,
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ArchivePart.staggered(
                0,
                child: ScheduleHeader(
                  title: title,
                  date: selected.date,
                  segments: todaySegments,
                  layout: layout,
                  week: week,
                  now: now,
                  message: !showStrip && slots.isEmpty ? message : null,
                  onOpen: fullSchedule,
                ),
              ),
              if (status == 'missing') syncAction,
              if (showStrip || slots.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Material(
                    color: agenda.fill,
                    borderRadius: segmentCorners(
                      1,
                      2,
                      outside: design.corner(30),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: timeline,
                    ),
                  ),
                ),
              if (slots.isNotEmpty && uncertain)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: ArchiveText(
                    message,
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                ),
            ],
          );
        }

        return builder(days.first.week, todaySegments, timetable);
      },
    );
  }
}
