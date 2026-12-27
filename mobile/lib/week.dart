import 'responsive_layout.dart';
import 'week_menu.dart';
import 'balanced_text.dart';
import 'school_operation_status.dart';
import 'foundation/progress.dart';

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'academic.dart';
import 'blog_surface.dart';
import 'expressive.dart';
import 'archive_motion.dart';
import 'wiki_motion.dart';
import 'wiki_page.dart';
import 'local_academic.dart';
import 'course_editor.dart';
import 'course_tile.dart';
import 'course_style_editor.dart';
import 'wiki_style.dart';
import 'wiki_glass.dart';
import 'personal_schedule.dart';

const _days = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

class WeekPage extends StatefulWidget {
  final AcademicStore store;
  final int todayRequest;
  final Future<void> Function(WikiDesign)? onDesign;
  const WeekPage(this.store, {this.todayRequest = 0, this.onDesign, super.key});
  @override
  State<WeekPage> createState() => _WeekState();
}

class _WeekState extends State<WeekPage> with TickerProviderStateMixin {
  late final weekMotion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 175),
    value: 1,
  );
  late final strip = AnimationController(
    vsync: this,
    duration: WikiMotion.enter,
    reverseDuration: WikiMotion.exit,
  );
  late final stripEase = strip.drive(CurveTween(curve: Curves.easeOutCubic));
  late final touch = _CourseTouch(this);
  final dragOffset = ValueNotifier<double>(0);
  double slideFrom = 0;
  int? outgoingWeek;
  bool fadeWeek = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      weekMotion.value = 1;
      dragOffset.value = 0;
      strip.value = picking ? 1 : 0;
      touch.clear();
    }
  }

  @override
  void didUpdateWidget(covariant WeekPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The home agenda explicitly points at today. Dock switches preserve browsing.
    if (widget.todayRequest == oldWidget.todayRequest) return;
    chosen = null;
    picking = false;
    outgoingWeek = null;
    strip.value = 0;
    weekMotion.value = 1;
    dragOffset.value = drag = 0;
    touch.clear();
  }

  @override
  void dispose() {
    weekMotion.dispose();
    dragOffset.dispose();
    strip.dispose();
    touch.dispose();
    super.dispose();
  }

  void moveStrip(bool open) {
    if (MediaQuery.disableAnimationsOf(context)) {
      strip.value = open ? 1 : 0;
    } else if (open) {
      strip.forward();
    } else {
      strip.reverse();
    }
  }

  void toggleStrip() {
    setState(() => picking = !picking);
    moveStrip(picking);
  }

  int? chosen;
  int weekVisit = 0;
  double drag = 0;
  bool picking = false;
  FoundationProgress? syncProgress;
  bool get syncing => syncProgress != null;

  Future<void> sync() async {
    final store = widget.store;
    if (syncing) return;
    setState(
      () => syncProgress = FoundationProgress(
        message: '正在查询课表',
        startedAt: DateTime.now(),
        activeCount: 1,
        resource: 'schedule',
      ),
    );
    try {
      await syncAcademicSchedule(context, store);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e is FormatException ? e.message : '同步失败，请检查网络后重试。'),
          ),
        );
    } finally {
      if (mounted) setState(() => syncProgress = null);
    }
  }

  Future<void> customize({Lesson? lesson, int? index, int? week}) async {
    final store = widget.store;
    final save = widget.onDesign;
    if (save == null) return;
    final current = context.design;
    final WikiDesign? next;
    var manage = false;
    if (lesson == null) {
      next = await Navigator.of(context).push<WikiDesign>(
        MaterialPageRoute(
          builder: (_) => CourseStyleEditor(
            initial: current,
            lessons: store.displayedLessons.where((l) => l.placed).toList(),
          ),
        ),
      );
    } else {
      final result = await editCourseLook(
        context,
        design: current,
        course: lesson,
        index: index!,
        canManage: store.initialized,
      );
      next = result?.design;
      manage = result?.manage ?? false;
    }
    if (next != null && mounted && next.encode() != current.encode()) {
      final WikiDesign pending = next;
      Future<bool> commit() async {
        if (!mounted || !identical(context.design, current)) return false;
        try {
          await save(pending);
          return true;
        } on Exception {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text('课表样式保存失败'),
                action: SnackBarAction(label: '重试', onPressed: commit),
              ),
            );
          }
          return false;
        }
      }

      if (!await commit()) return;
    }
    if (manage && mounted && lesson != null) {
      await editCourse(week!, source: lesson, edit: lesson is PersonalLesson);
    }
  }

  Future<void> option(String value) async {
    final store = widget.store;
    if (value == 'style') {
      await customize();
    } else if (value == 'export') {
      await Navigator.of(context).push(
        WikiRoute(
          FoundationResourcePage(store, 'raw-schedule', '导出原始课表'),
          MediaQuery.disableAnimationsOf(context),
        ),
      );
    } else if (value == 'clear') {
      final clear = await showWikiDialog<bool>(
        context,
        (ctx) => AlertDialog(
          title: const Text('清除教务缓存？'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('清除'),
            ),
          ],
        ),
      );
      if (clear == true && mounted) await store.clearSchedule();
    } else {
      await store.saveCampus(value);
    }
  }

  void select(int? selection, {double? swipe}) {
    final current = widget.store.courseWeekOn(chinaDay()) ?? 1;
    final previous = chosen ?? current, next = selection ?? current;
    setState(() {
      chosen = selection;
      if (swipe == null && previous != next) weekVisit++;
      picking = false;
    });
    moveStrip(false);
    if (previous != next) {
      touch.clear();
      if (MediaQuery.disableAnimationsOf(context)) {
        weekMotion.value = 1;
      } else {
        final side = next > previous ? 1.0 : -1.0;
        slideFrom = swipe == null ? side * .10 : side + swipe;
        outgoingWeek = swipe == null ? null : previous;
        fadeWeek = true;
        weekMotion.forward(from: 0);
      }
    }
  }

  void returnToWeek() {
    if (dragOffset.value == 0) return;
    slideFrom = dragOffset.value;
    outgoingWeek = null;
    fadeWeek = false;
    weekMotion.forward(from: 0);
    dragOffset.value = 0;
  }

  Future<void> editCourse(
    int week, {
    Lesson? source,
    bool edit = false,
    CourseSlot? slot,
  }) async {
    if (!mounted || !widget.store.initialized) return;
    await openCourseEditor(
      context,
      widget.store,
      week,
      source: source,
      edit: edit,
      slot: slot,
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store, term = store.schedule ?? {};
    final today = chinaDay();
    final current = store.courseWeekOn(today);
    final week = chosen ?? current ?? 1;
    final allLessons = store.displayedLessons;
    final lessons = allLessons.where((l) => l.placed).toList();
    final names = lessons.map((l) => l.name).toSet().toList()..sort();
    final courseColors = {for (final (i, name) in names.indexed) name: i};
    final lastWeek = lessons.fold<int>(
      math.max(20, week),
      (m, l) => math.max(m, l.weeks!.last),
    );
    final sections = lessons.fold<int>(
      10,
      (m, l) => math.max(m, l.sections!.last),
    );
    final colors = Theme.of(context).colorScheme;
    final start = store.courseWeekStart(week);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final wide = WikiPageWidth.wide(context);
    final axis = wide
        ? 56.0
        : MediaQuery.sizeOf(context).width < 350
        ? 40.0
        : 45.0;
    final titleBar = context.design.resolve(
      ColorZone.weekBar,
      colors,
      parent: ColorZone.appBar,
      fill: Theme.of(context).scaffoldBackgroundColor,
    );
    final headerStyle = TextStyle(
      color: titleBar.muted,
      fontSize: 12,
      fontWeight: FontWeight.w500,
    );
    final year = term['schoolYear']?.toString() ?? '';
    final semester = term['semester']?.toString() ?? '';
    final campus = store.campus == 'qingshan' ? '青山' : '黄家湖';
    final classic = WikiStyle.classic(context);
    final headerSubtitle = [
      if (year.isNotEmpty) year,
      if (semester.isNotEmpty) '第${semester}学期',
      campus + '作息',
    ].join(' · ');
    final subtitleBelow =
        MediaQuery.sizeOf(context).width -
            (current != null && current != week ? 214 : 166) <
        MediaQuery.textScalerOf(context).scale(12) * 17;
    final subtitle = ArchivePart(
      start: .24,
      end: .94,
      travel: const Offset(-5, 0),
      child: BalancedText(headerSubtitle, style: headerStyle),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredBox(
          color: titleBar.fill,
          child: IconTheme.merge(
            data: IconThemeData(
              color: titleBar.accentChanged ? titleBar.emphasis : titleBar.ink,
            ),
            child: Padding(
              padding: classic
                  ? const EdgeInsets.fromLTRB(14, 8, 6, 6)
                  : const EdgeInsets.fromLTRB(16, 8, 6, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Flexible(
                        fit: FlexFit.tight,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Tooltip(
                              message: '选择教学周',
                              child: InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: toggleStrip,
                                child: Container(
                                  constraints: const BoxConstraints(
                                    minHeight: 48,
                                  ),
                                  alignment: Alignment.centerLeft,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 4,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: ArchivePart(
                                          travel: const Offset(-9, 0),
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerLeft,
                                            child: Text(
                                              '第 $week 周',
                                              maxLines: 1,

                                              style: TextStyle(
                                                fontSize: classic ? 27 : 30,
                                                fontWeight: FontWeight.w800,
                                                height: 1.15,
                                                color: titleBar.ink,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      RotationTransition(
                                        turns: stripEase.drive(
                                          Tween(begin: 0.0, end: .5),
                                        ),
                                        child: classic
                                            ? Icon(
                                                Icons.keyboard_arrow_down,
                                                color: colors.primary,
                                                size: 22,
                                              )
                                            : Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 5,
                                                    ),
                                                child: CircleAvatar(
                                                  radius: 13,
                                                  backgroundColor:
                                                      colors.primaryContainer,
                                                  foregroundColor:
                                                      colors.onPrimaryContainer,
                                                  child: const Icon(
                                                    Icons
                                                        .keyboard_arrow_down_rounded,
                                                    size: 22,
                                                  ),
                                                ),
                                              ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            if (!subtitleBelow) subtitle,
                          ],
                        ),
                      ),
                      if (current != null && current != week)
                        IconButton(
                          tooltip: '回到本周',
                          onPressed: () => select(null),
                          icon: const Icon(Icons.today_outlined),
                        ),
                      IconButton(
                        style: classic
                            ? null
                            : IconButton.styleFrom(
                                backgroundColor: titleBar.accent,
                                foregroundColor: titleBar.onAccent,
                              ),
                        tooltip: '添加课程',
                        onPressed: store.initialized
                            ? () => editCourse(week)
                            : null,
                        icon: const Icon(Icons.add),
                      ),
                      IconButton(
                        style: classic
                            ? null
                            : IconButton.styleFrom(
                                backgroundColor: colors.surfaceContainerHigh,
                                foregroundColor: colors.onSurface,
                              ),
                        tooltip: '同步课表',
                        onPressed: syncing ? null : sync,
                        icon: const Icon(Icons.sync_rounded),
                      ),
                      WeekMenu(
                        campus: store.campus,
                        canClear: store.schedule != null,
                        canExport: store.loggedIn,
                        canCustomize: widget.onDesign != null,
                        onSelected: option,
                      ),
                    ],
                  ),
                  if (subtitleBelow) subtitle,
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SchoolOperationStatus(
            store.foundation,
            fallback: syncProgress,
            resources: syncProgress == null
                ? const {}
                : const {'inspect', 'schedule'},
          ),
        ),
        AnimatedBuilder(
          animation: strip,
          child: _WeekPicker(
            selected: week,
            current: current,
            total: lastWeek,
            lessons: lessons,
            select: select,
          ),
          builder: (context, child) => strip.isDismissed
              ? const SizedBox.shrink()
              : ExcludeSemantics(
                  excluding: !picking,
                  child: IgnorePointer(
                    ignoring: !picking,
                    child: SizeTransition(
                      alignment: Alignment.topCenter,
                      sizeFactor: stripEase,
                      child: child,
                    ),
                  ),
                ),
        ),
        if (lessons.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 3),
            child: ArchivePart.staggered(
              2,
              child: BlogPanel(
                InkWell(
                  onTap: store.schedule == null && !syncing ? sync : null,
                  borderRadius: BorderRadius.circular(12),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.calendar_month_outlined,
                            color: colors.primary,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ArchiveText(
                              store.schedule == null
                                  ? store.syncingSchedule || syncing
                                        ? '正在同步课表…'
                                        : store.needsVerification
                                        ? '继续验证并同步'
                                        : store.needsLogin
                                        ? '登录并同步课表'
                                        : '同步课表'
                                  : allLessons.isEmpty
                                  ? '本学期暂无排课'
                                  : '排课时间待确认',
                              style: TextStyle(
                                color: colors.onSurface,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          if (store.schedule == null)
                            Icon(Icons.chevron_right, color: colors.primary),
                        ],
                      ),
                    ),
                  ),
                ),
                padding: EdgeInsets.zero,
              ),
            ),
          ),
        ArchivePart.staggered(
          1,
          child: _DateHeader(
            axis: axis,
            start: start,
            today: today,
            openDay: (day) async {
              final data = await nativeData;
              if (!context.mounted) return;
              final items =
                  lessons
                      .where((l) => l.day == day && l.weeks!.contains(week))
                      .toList()
                    ..sort(
                      (a, b) => a.sections!.first.compareTo(b.sections!.first),
                    );
              await showCourseDetails(
                context,
                lessons: items,
                colors: courseColors,
                week: week,
                day: day,
                times: data['times'][store.campus] as List,
                campus: campus,
                onManage: store.initialized
                    ? (lesson, edit) =>
                          editCourse(week, source: lesson, edit: edit)
                    : null,
              );
            },
          ),
        ),
        Expanded(
          child: FutureBuilder<Json>(
            future: nativeData,
            builder: (context, snapshot) {
              final times =
                  snapshot.data?['times']?[store.campus] as List? ?? [];
              final extra = allLessons.where((l) => !l.placed);
              final notes = (term['notes'] as List?) ?? [];
              return LayoutBuilder(
                builder: (context, bounds) {
                  final gridWidth = math.max(1.0, bounds.maxWidth - axis);
                  final reduced = MediaQuery.disableAnimationsOf(context);
                  final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
                  final unit = math.max(
                    (bounds.maxHeight / 10).clamp(wide ? 42.0 : 54.0, 83.0),
                    (wide ? 42.0 : 55.0) * scale.clamp(1.0, 1.65),
                  );
                  Widget columns(int page) => Row(
                    children: [
                      for (int day = 1; day <= 7; day++)
                        Expanded(
                          child: ArchivePart.staggered(
                            day - 1,
                            child: _DayColumn(
                              touch: touch,
                              colors: courseColors,
                              week: page,
                              day: day,
                              sections: sections,
                              unit: unit,
                              times: times,
                              lessons: lessons
                                  .where(
                                    (l) =>
                                        l.day == day &&
                                        (l is! PersonalLesson &&
                                                context
                                                    .design
                                                    .courses
                                                    .otherWeeks ||
                                            l.weeks!.contains(page)),
                                  )
                                  .toList(),
                              campus: campus,
                              onLook: widget.onDesign == null
                                  ? null
                                  : (lesson) => customize(
                                      lesson: lesson,
                                      index: courseColors[lesson.name],
                                      week: page,
                                    ),
                              onAdd: store.initialized
                                  ? (slot) => editCourse(page, slot: slot)
                                  : null,
                              onManage: store.initialized
                                  ? (lesson, edit) => editCourse(
                                      page,
                                      source: lesson,
                                      edit: edit,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                    ],
                  );
                  final adjacent = {
                    if (week > 1) week - 1: columns(week - 1),
                    if (week < lastWeek) week + 1: columns(week + 1),
                    if (outgoingWeek case final int previous)
                      previous: columns(previous),
                  };
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onHorizontalDragStart: (_) {
                      drag = 0;
                      dragOffset.value = 0;
                      weekMotion.value = 1;
                    },
                    onHorizontalDragUpdate: (e) {
                      drag += e.delta.dx;
                      if (!reduced) {
                        final atEdge = drag > 0 ? week == 1 : week == lastWeek;
                        dragOffset.value =
                            (drag / gridWidth * (atEdge ? .2 : 1)).clamp(
                              atEdge ? -.12 : -1.0,
                              atEdge ? .12 : 1.0,
                            );
                      }
                    },
                    onHorizontalDragCancel: returnToWeek,
                    onHorizontalDragEnd: (e) {
                      final velocity = e.primaryVelocity ?? 0;
                      final distance = drag.abs() > 40
                          ? drag
                          : velocity.abs() > 430
                          ? velocity
                          : 0;
                      final next = (week + (distance < 0 ? 1 : -1)).clamp(
                        1,
                        lastWeek,
                      );
                      if (distance == 0 || next == week) {
                        returnToWeek();
                      } else {
                        select(next, swipe: dragOffset.value);
                        dragOffset.value = 0;
                      }
                    },
                    child: ListView(
                      children: [
                        SizedBox(
                          height: unit * sections,
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: Row(
                                  children: [
                                    SizedBox(width: axis),
                                    for (int day = 1; day <= 7; day++)
                                      Expanded(
                                        child: ColoredBox(
                                          color:
                                              start != null &&
                                                  start.add(
                                                        Duration(days: day - 1),
                                                      ) ==
                                                      today
                                              ? colors.primary.withValues(
                                                  alpha: dark ? .11 : .065,
                                                )
                                              : Colors.transparent,
                                          child: const SizedBox.expand(),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              for (int s = 0; s < sections; s += 2)
                                Positioned(
                                  top: s * unit,
                                  left: 0,
                                  right: 0,
                                  child: Divider(
                                    height: 1,
                                    thickness: .7,
                                    color: colors.outlineVariant.withValues(
                                      alpha: .65,
                                    ),
                                  ),
                                ),
                              Positioned.fill(
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: axis,
                                      child: Column(
                                        children: [
                                          for (int i = 0; i < sections; i += 2)
                                            SizedBox(
                                              height:
                                                  unit *
                                                  math.min(2, sections - i),
                                              child: _TimeRange(
                                                first: i,
                                                end: math.min(
                                                  i + 1,
                                                  sections - 1,
                                                ),
                                                times: times,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      child: ClipRect(
                                        child: AnimatedBuilder(
                                          animation: Listenable.merge([
                                            weekMotion,
                                            dragOffset,
                                          ]),
                                          child: RepaintBoundary(
                                            child: ArchiveBatch(
                                              revision: (
                                                weekVisit,
                                                store.scheduleRevision,
                                                store.campus,
                                              ),
                                              child: columns(week),
                                            ),
                                          ),
                                          builder: (_, child) {
                                            final progress = Curves.easeOutCubic
                                                .transform(weekMotion.value);
                                            final settling = progress < 1;
                                            final shift = settling
                                                ? slideFrom * (1 - progress)
                                                : dragOffset.value;
                                            final previous =
                                                settling && fadeWeek
                                                ? outgoingWeek
                                                : null;
                                            final companion =
                                                previous ??
                                                (fadeWeek && settling
                                                    ? null
                                                    : shift < 0
                                                    ? week + 1
                                                    : shift > 0
                                                    ? week - 1
                                                    : null);
                                            final side = previous == null
                                                ? (shift < 0 ? 1 : -1)
                                                : (previous < week ? -1 : 1);
                                            final other = adjacent[companion];
                                            final incomingOpacity =
                                                previous != null
                                                ? 1 - .20 * shift.abs()
                                                : .80 + .20 * progress;
                                            return Stack(
                                              fit: StackFit.expand,
                                              children: [
                                                if (other != null)
                                                  Transform.translate(
                                                    offset: Offset(
                                                      (shift + side) *
                                                          gridWidth,
                                                      0,
                                                    ),
                                                    child: Opacity(
                                                      opacity: previous != null
                                                          ? 1
                                                          : .80 +
                                                                .20 *
                                                                    shift.abs(),
                                                      child: IgnorePointer(
                                                        child: ExcludeSemantics(
                                                          child: other,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                Transform.translate(
                                                  key: const ValueKey(
                                                    'week-course-plane',
                                                  ),
                                                  offset: Offset(
                                                    shift * gridWidth,
                                                    0,
                                                  ),
                                                  child: Opacity(
                                                    opacity:
                                                        settling && fadeWeek
                                                        ? incomingOpacity
                                                        : 1,
                                                    child: AbsorbPointer(
                                                      absorbing: shift != 0,
                                                      child: child!,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        ..._extras(extra, notes, week),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  List<Widget> _extras(Iterable<Lesson> lessons, List notes, int week) => [
    for (final l in lessons)
      ListTile(
        leading: const Icon(Icons.event_note_outlined),
        title: ArchiveText(l.name),
        subtitle: ArchiveText(
          '排课时间待确认 · ${l.data['weeks'] ?? ''} ${l.timetablePlace}',
        ),
        trailing: IconButton(
          tooltip: '添加上课时间',
          onPressed: widget.store.initialized
              ? () => editCourse(week, source: l)
              : null,
          icon: const Icon(Icons.add),
        ),
      ),
    for (final n in notes)
      ListTile(
        leading: const Icon(Icons.notes_outlined),
        title: ArchiveText(n.toString()),
      ),
  ];
}

class _DateHeader extends StatelessWidget {
  final double axis;
  final DateTime? start;
  final DateTime today;
  final ValueChanged<int> openDay;
  const _DateHeader({
    required this.openDay,
    required this.axis,
    required this.start,
    required this.today,
  });
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        children: [
          SizedBox(
            width: axis,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ArchiveText(
                  start != null ? '${start!.month}月' : '节次',
                  maxLines: 1,
                  style: TextStyle(
                    color: c.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ),
          for (int d = 0; d < 7; d++)
            Expanded(
              child: Builder(
                builder: (_) {
                  final date = start?.add(Duration(days: d)),
                      active = date == today;
                  final col = active ? c.onPrimary : c.onSurface;
                  return Tooltip(
                    message: '查看${_days[d]}全天课程',
                    child: InkWell(
                      onTap: () => openDay(d + 1),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        margin: const EdgeInsets.symmetric(
                          horizontal: 1,
                          vertical: 2,
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: 6,
                          horizontal: 1,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? c.primary
                              : WikiStyle.classic(context)
                              ? null
                              : c.surfaceContainer,
                          borderRadius: BorderRadius.circular(
                            WikiStyle.classic(context)
                                ? 10
                                : active
                                ? 28
                                : 14,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: ArchiveText(
                                _days[d],
                                style: TextStyle(
                                  color: col,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            if (date != null)
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: ArchiveText(
                                  '${date.month}/${date.day}',
                                  style: TextStyle(
                                    color: active ? col : c.onSurfaceVariant,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _TimeRange extends StatelessWidget {
  final int first, end;
  final List times;
  const _TimeRange({
    required this.first,
    required this.end,
    required this.times,
  });
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    Widget label(String value) => FittedBox(
      fit: BoxFit.scaleDown,
      child: ArchiveText(
        value,
        maxLines: 1,
        style: TextStyle(
          color: c.onSurfaceVariant,
          fontSize: WikiPageWidth.wide(context) ? 13 : 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    return Semantics(
      label: '第 ${first + 1} 至 ${end + 1} 节',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            label(first < times.length ? times[first][0] : '第${first + 1}节'),
            Container(
              width: 1,
              height: 10,
              color: c.outlineVariant,
              margin: const EdgeInsets.symmetric(vertical: 3),
            ),
            label(end < times.length ? times[end][1] : '第${end + 1}节'),
          ],
        ),
      ),
    );
  }
}

class _WeekPicker extends StatefulWidget {
  const _WeekPicker({
    required this.selected,
    required this.current,
    required this.total,
    required this.lessons,
    required this.select,
  });
  final int selected, total;
  final int? current;
  final List<Lesson> lessons;
  final ValueChanged<int> select;
  @override
  State<_WeekPicker> createState() => _WeekPickerState();
}

class _WeekPickerState extends State<_WeekPicker> {
  static const _itemWidth = 58.0;
  static const _edge = 4.0;
  late final scroll = ScrollController();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !scroll.hasClients) return;
      scroll.jumpTo(
        (_edge +
                (widget.selected - .5) * _itemWidth -
                scroll.position.viewportDimension / 2)
            .clamp(0, scroll.position.maxScrollExtent)
            .toDouble(),
      );
    });
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final height = 58.0 + MediaQuery.textScalerOf(context).scale(14);
    return SizedBox(
      height: height,
      child: ListView.builder(
        controller: scroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: _edge),
        itemCount: widget.total,
        itemExtent: _itemWidth,
        itemBuilder: (ctx, i) {
          final n = i + 1,
              selected = n == widget.selected,
              current = n == widget.current;
          final occupied = <int>{
            for (final l in widget.lessons)
              if (l.weeks!.contains(n))
                for (final section in l.sections!)
                  (l.day - 1) * 5 + math.min(4, (section - 1) ~/ 2),
          };
          return Semantics(
            selected: selected,
            button: true,
            onTap: () => widget.select(n),
            label: '第 $n 周${current ? '，本周' : ''}',
            child: ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(1.5, 2, 1.5, 7),
                child: Material(
                  color: WikiStyle.classic(context)
                      ? (selected ? c.primaryContainer : c.surface)
                      : (selected ? c.primary : c.surfaceContainer),
                  borderRadius: BorderRadius.circular(
                    selected && !WikiStyle.classic(context) ? 20 : 10,
                  ),
                  animationDuration: WikiMotion.reduced(context)
                      ? Duration.zero
                      : WikiMotion.contact,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => widget.select(n),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (current)
                              Container(
                                width: 5,
                                height: 5,
                                margin: const EdgeInsets.only(right: 2),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: selected && !WikiStyle.classic(context)
                                      ? c.onPrimary
                                      : c.primary,
                                ),
                              ),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: ArchiveText(
                                  '第 $n 周',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color:
                                        selected && !WikiStyle.classic(context)
                                        ? c.onPrimary
                                        : c.onSurface,
                                    fontWeight: selected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: SizedBox(
                            width: double.infinity,
                            height: 23,
                            child: CustomPaint(
                              painter: _WeekPreview(
                                occupied,
                                selected && !WikiStyle.classic(context)
                                    ? c.onPrimary
                                    : c.primary,
                                selected && !WikiStyle.classic(context)
                                    ? c.onPrimary.withValues(alpha: .25)
                                    : c.outlineVariant,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _WeekPreview extends CustomPainter {
  final Set<int> cells;
  final Color fill, empty;
  _WeekPreview(this.cells, this.fill, this.empty);
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (int day = 0; day < 7; day++)
      for (int block = 0; block < 5; block++) {
        paint.color = cells.contains(day * 5 + block) ? fill : empty;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              day * size.width / 7,
              block * size.height / 5,
              size.width / 7 - 1,
              size.height / 5 - 1,
            ),
            const Radius.circular(1),
          ),
          paint,
        );
      }
  }

  @override
  bool shouldRepaint(_WeekPreview old) =>
      fill != old.fill || empty != old.empty || !setEquals(cells, old.cells);
}

class _DayColumn extends StatelessWidget {
  final int day, week, sections;
  final double unit;
  final List times;
  final List<Lesson> lessons;
  final String campus;
  final Map<String, int> colors;
  final _CourseTouch touch;
  final void Function(Lesson, bool)? onManage;
  final ValueChanged<CourseSlot>? onAdd;
  final ValueChanged<Lesson>? onLook;
  const _DayColumn({
    required this.onAdd,
    required this.onLook,
    required this.touch,
    required this.colors,
    required this.day,
    required this.week,
    required this.sections,
    required this.unit,
    required this.times,
    required this.lessons,
    required this.campus,
    required this.onManage,
  });

  @override
  Widget build(BuildContext context) {
    final slots = [
      for (int s = 1; s <= sections; s++)
        lessons.where((l) => l.sections!.contains(s)).toList(),
    ];
    final active = [
      for (final slot in slots)
        slot.where((l) => l.weeks!.contains(week)).toList(),
    ];
    Lesson? front(int i) => active[i].firstOrNull ?? slots[i].firstOrNull;
    // Course cards are painted above this target and win hit testing.
    // The local y coordinate already accounts for scroll and font scaling.
    final blocks = <Widget>[
      if (onAdd != null && times.isNotEmpty)
        Positioned.fill(
          child: GestureDetector(
            key: ValueKey('week-empty-$day'),
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onLongPressStart: (event) {
              final index = (event.localPosition.dy / unit).floor();
              if (index < 0 || index >= slots.length || slots[index].isNotEmpty)
                return;
              final first = index ~/ 2 * 2 + 1;
              if (first + 1 > times.length) return;
              onAdd!((day: day, first: first, last: first + 1));
            },
          ),
        ),
    ];
    for (int i = 0; i < sections;) {
      final from = i, course = front(i);
      i++;
      if (course == null) continue;
      // A partial overlap must not cut the same visible lesson in two.
      while (i < sections && identical(front(i), course)) {
        i++;
      }
      final members = <Lesson>{for (int s = from; s < i; s++) ...slots[s]};
      final activeMembers = members
          .where((l) => l.weeks!.contains(week))
          .toList();
      final grey = activeMembers.isEmpty;
      final alternate = members.any(
        (l) => l.name != course.name && l.weeks!.any((w) => w != week),
      );
      final end = i;
      final all = [
        ...activeMembers,
        ...members.where((l) => !activeMembers.contains(l)),
      ];
      blocks.add(
        Positioned(
          top: from * unit + 1.5,
          height: (i - from) * unit - 3,
          left: 1.5,
          right: 1.5,
          child: _CourseCard(
            touch: touch,
            slot: (course, from),
            colorIndex: colors[course.name]!,
            course: course,
            grey: grey,
            alternate: alternate,
            extra: activeMembers.length - 1,
            onLongPress: onLook == null ? null : () => onLook!(course),
            open: () => showCourseDetails(
              context,
              colors: colors,
              lessons: all,
              week: week,
              day: day,
              from: from + 1,
              to: end,
              times: times,
              campus: campus,
              onManage: onManage,
            ),
          ),
        ),
      );
    }
    return Stack(fit: StackFit.expand, children: blocks);
  }
}

// Every visible lesson shares a single Wenku8-style contact/release clock.
class _CourseTouch {
  _CourseTouch(TickerProvider vsync)
    : clock = AnimationController(vsync: vsync);
  final AnimationController clock;
  final active = ValueNotifier<(Lesson, int)?>(null);
  late final scale = clock
      .drive(CurveTween(curve: const Cubic(.2, 1.08, .34, 1)))
      .drive(Tween(begin: 1.0, end: .97));
  void highlight((Lesson, int) slot, bool pressed) {
    if (pressed) {
      if (active.value != slot) {
        clock.value = 0;
        active.value = slot;
      }
      clock.animateTo(1, duration: const Duration(milliseconds: 120));
    } else if (active.value == slot) {
      clock.animateBack(0, duration: const Duration(milliseconds: 420));
    }
  }

  void clear() {
    clock.value = 0;
    active.value = null;
  }

  void dispose() {
    active.dispose();
    clock.dispose();
  }
}

class _CourseCard extends StatelessWidget {
  final _CourseTouch touch;
  final (Lesson, int) slot;

  final int colorIndex;
  const _CourseCard({
    required this.touch,
    required this.slot,
    required this.colorIndex,
    required this.course,
    required this.grey,
    required this.alternate,
    required this.extra,
    required this.open,
    required this.onLongPress,
  });
  final Lesson course;
  final bool grey, alternate;
  final int extra;
  final VoidCallback open;
  final VoidCallback? onLongPress;
  @override
  Widget build(BuildContext context) {
    final liquid = WikiStyle.glass(context, GlassArea.press);
    final content = CourseTile(
      course: course,
      colorIndex: colorIndex,
      grey: grey,
      alternate: alternate,
      extra: extra,
      open: open,
      onLongPress: onLongPress,
      onHighlightChanged: (down) {
        if (!liquid && !MediaQuery.disableAnimationsOf(context)) {
          touch.highlight(slot, down);
        }
      },
      onTapCancel: () {
        if (touch.active.value == slot) touch.clear();
      },
    );
    if (liquid) return WikiElastic(growth: 4, pull: 4, child: content);
    return ValueListenableBuilder<(Lesson, int)?>(
      valueListenable: touch.active,
      builder: (_, active, child) => ScaleTransition(
        scale: active == slot ? touch.scale : const AlwaysStoppedAnimation(1.0),
        child: child,
      ),
      child: content,
    );
  }
}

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
                        ? '${_days[day - 1]} · 第 $week 周'
                        : '${_days[day - 1]} · 第 ${from == to ? from : "$from–$to"} 节',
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
                                '${_days[l.day - 1]} · 第 ${formatNumberRanges(l.sections!)} 节',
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
