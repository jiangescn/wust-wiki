import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../academic/lesson_source.dart' show WeekSource;
import '../academic/models.dart';
import '../academic/schedule_sync.dart';
import '../academic/schedule_terms.dart';
import '../archive_motion.dart';
import '../balanced_text.dart';
import '../blog_surface.dart';
import '../course_editor.dart';
import '../course_style_editor.dart';
import '../delayed_loading.dart';
import '../foundation/progress.dart';
import '../native_data.dart';
import '../personal_schedule.dart';
import '../responsive_layout.dart';
import '../school_operation_status.dart';
import '../week_menu.dart';
import '../wiki_motion.dart';
import '../wiki_page.dart';
import '../wiki_popup_menu.dart';
import '../wiki_style.dart';
import 'course_details.dart';
import 'day_column.dart';
import 'term_browser.dart';
import 'week_axis.dart';
import 'week_picker.dart';

class TimetableView extends StatefulWidget {
  final WeekSource store;
  final int todayRequest;
  final Future<void> Function(WikiDesign)? onDesign;
  final WidgetBuilder? exportPage;
  const TimetableView(
    this.store, {
    this.todayRequest = 0,
    this.onDesign,
    this.exportPage,
    super.key,
  });
  @override
  State<TimetableView> createState() => _TimetableViewState();
}

class _TimetableViewState extends State<TimetableView>
    with TickerProviderStateMixin {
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
  late final touch = CourseTouch(this);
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
  void didUpdateWidget(covariant TimetableView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The home agenda explicitly points at today. Dock switches preserve browsing.
    if (widget.todayRequest == oldWidget.todayRequest) return;
    browser.reset();
    resetWeek();
  }

  void resetWeek() {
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
    browser.reset();
    weekMotion.dispose();
    dragOffset.dispose();
    strip.dispose();
    touch.dispose();
    super.dispose();
  }

  void moveStrip(bool open) {
    if (WikiMotion.reduced(context)) {
      strip.value = open ? 1 : 0;
    } else if (open) {
      strip.forward();
    } else {
      strip.reverse().then((_) {
        if (mounted && strip.isDismissed) setState(() {});
      });
    }
  }

  void toggleStrip() {
    setState(() => picking = !picking);
    moveStrip(picking);
  }

  final browser = TermBrowser();
  bool get editable => widget.store.initialized && !browser.browsing;
  List<Lesson> get displayed {
    final data = browser.snapshot;
    if (data == null) return widget.store.displayedLessons;
    return [
      ...(data['lessons'] as List).whereType<Json>().map(Lesson.new),
      ...widget.store.personalLessonsForTerm(browser.selected!),
    ];
  }

  int? get currentWeek =>
      browser.browsing ? null : widget.store.courseWeekOn(chinaDay());
  List<WikiMenuAction<String>> get termChoices {
    final terms = availableScheduleTerms(widget.store.schedule).toList()
      ..sort((a, b) => b.compareTo(a));
    final selected = browser.selected ?? browser.current;
    return [
      if ((browser.browsing || browser.pending != null) &&
          !terms.contains(browser.current))
        const WikiMenuAction('返回当前学期', 'current', icon: Icons.today_rounded),
      for (final id in terms)
        WikiMenuAction(
          '${id.substring(0, 9)} · 第${id.substring(10)}学期',
          'term:$id',
          icon: Icons.event_outlined,
          checked: selected == id,
          subtitle: id == browser.current ? '当前学期' : null,
        ),
      if (terms.isEmpty)
        const WikiMenuAction('同步课表以获取学期', 'sync', icon: Icons.sync_rounded),
    ];
  }

  void revealTerm() {
    resetWeek();
    weekVisit++;
    if (!MediaQuery.disableAnimationsOf(context) &&
        context.design.motion != MotionChoice.off) {
      slideFrom = .06;
      fadeWeek = true;
      weekMotion.forward(from: 0);
    }
  }

  Future<void> switchTerm(String id, {bool force = false}) async {
    final store = widget.store;
    if (browser.bind(store)) {
      setState(resetWeek);
      return;
    }
    if (id == browser.current) {
      setState(() {
        final changed = browser.browsing;
        browser.reset();
        if (changed) revealTerm();
      });
      return;
    }
    if (!force &&
        (id == browser.pending ||
            id == browser.selected && browser.pending == null))
      return;
    final old = browser.selected;
    final request = browser.load(store, id);
    final immediate = browser.selected;
    setState(() {
      if (immediate != old) revealTerm();
    });
    try {
      await request;
    } on Exception catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e is FormatException ? e.message : '课表加载失败，请稍后重试'),
          ),
        );
      }
    } finally {
      if (mounted)
        setState(() {
          if (browser.selected == id && immediate != id) revealTerm();
        });
    }
  }

  int? chosen;
  int weekVisit = 0;
  double drag = 0;
  bool picking = false;
  FoundationProgress? syncProgress;
  bool get syncing => syncProgress != null;

  Future<void> sync() async {
    final store = widget.store;
    if (syncing || browser.pending != null) return;
    if (browser.selected case final id?) {
      await switchTerm(id, force: true);
      return;
    }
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
            lessons: displayed.where((l) => l.placed).toList(),
          ),
        ),
      );
    } else {
      final result = await editCourseLook(
        context,
        design: current,
        course: lesson,
        index: index!,
        canManage: editable,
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
    if (value == 'current') {
      await switchTerm(browser.current);
    } else if (value.startsWith('term:')) {
      await switchTerm(value.substring(5));
    } else if (value == 'sync') {
      await sync();
    } else if (value == 'style') {
      await customize();
    } else if (value == 'export') {
      final build = widget.exportPage;
      if (build == null) return;
      await Navigator.of(context).push(
        WikiRoute(build(context), MediaQuery.disableAnimationsOf(context)),
      );
    } else if (value == 'clear') {
      final account = store.accountRevision;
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
      if (clear == true &&
          mounted &&
          identical(store, widget.store) &&
          store.accountRevision == account)
        await store.clearSchedule();
    } else if (value == 'huangjiahu' || value == 'qingshan') {
      await store.saveCampus(value);
    }
  }

  void select(int? selection, {double? swipe}) {
    final current = currentWeek ?? 1;
    final previous = chosen ?? current, next = selection ?? current;
    setState(() {
      chosen = selection;
      if (swipe == null && previous != next) weekVisit++;
    });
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
    if (!mounted || !editable) return;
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
    final store = widget.store;
    if (browser.bind(store)) resetWeek();
    final account = store.accountRevision;
    void selectOption(String value) {
      if (mounted &&
          identical(store, widget.store) &&
          account == store.accountRevision)
        option(value);
    }

    final term = browser.snapshot ?? store.schedule ?? {};
    final choices = termChoices;
    final today = chinaDay();
    final current = currentWeek;
    final week = chosen ?? current ?? 1;
    final allLessons = displayed;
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
    final start = browser.browsing
        ? store
              .mondayForTerm(browser.selected!)
              ?.add(Duration(days: 7 * (week - 1)))
        : store.courseWeekStart(week);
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
            (browser.browsing || current != null && current != week
                ? 214
                : 166) <
        MediaQuery.textScalerOf(context).scale(12) * 17;
    final subtitle = ArchivePart(
      start: .24,
      end: .94,
      travel: const Offset(-5, 0),
      child: WikiPopupMenu<String>(
        identifier: 'week-term-trigger',
        glass: false,
        tooltip: '选择学期',
        actions: choices,
        onSelected: selectOption,
        trigger: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: BalancedText(headerSubtitle, style: headerStyle),
        ),
      ),
    );
    // Keep some of the grid visible below the overview on short screens.
    final short = WeekPicker.compactFor(MediaQuery.sizeOf(context));
    final empty = lessons.isEmpty
        ? Padding(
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
          )
        : null;
    final timetable = Column(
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
                      if (browser.browsing)
                        IconButton(
                          tooltip: '返回当前学期',
                          onPressed: () => switchTerm(browser.current),
                          icon: const Icon(Icons.today_outlined),
                        )
                      else if (current != null && current != week)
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
                        onPressed: editable ? () => editCourse(week) : null,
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
                        onPressed: syncing || browser.pending != null
                            ? null
                            : sync,
                        icon: browser.pending == null
                            ? const Icon(Icons.sync_rounded)
                            : const DelayedLoading(
                                placeholder: Icon(Icons.sync_rounded),
                                child: SizedBox.square(
                                  dimension: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    semanticsLabel: '正在查询学期课表',
                                  ),
                                ),
                              ),
                      ),
                      WeekMenu(
                        terms: choices,
                        campus: store.campus,
                        canClear: store.schedule != null,
                        canExport:
                            !browser.browsing &&
                            store.loggedIn &&
                            widget.exportPage != null,
                        canCustomize: widget.onDesign != null,
                        onSelected: selectOption,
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
          child: WeekPicker(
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
        if (empty != null && !short) empty,
        ArchivePart.staggered(
          1,
          child: WeekDateHeader(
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
                onManage: editable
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
                  // Scaffold.extendBody includes the floating dock in the bottom
                  // inset. Let rows pass behind it and reserve space only at the end.
                  final inset = MediaQuery.paddingOf(context).bottom;
                  final unit = math.max(
                    ((bounds.maxHeight - inset) / 10).clamp(
                      wide ? 42.0 : 54.0,
                      83.0,
                    ),
                    (wide ? 42.0 : 55.0) * scale.clamp(1.0, 1.65),
                  );
                  Widget columns(int page) => Row(
                    children: [
                      for (int day = 1; day <= 7; day++)
                        Expanded(
                          child: ArchivePart.staggered(
                            day - 1,
                            child: WeekDayColumn(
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
                              onAdd: editable
                                  ? (slot) => editCourse(page, slot: slot)
                                  : null,
                              onManage: editable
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
                      key: const ValueKey('week-grid'),
                      padding: EdgeInsets.only(bottom: inset),
                      // The overview owns the entire closing drag, including
                      // its fling. Unlock the next scroll after reverse finishes.
                      physics: picking || !strip.isDismissed
                          ? const NeverScrollableScrollPhysics()
                          : const AlwaysScrollableScrollPhysics(),
                      children: [
                        if (empty != null && short) empty,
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
                                              child: WeekTimeRange(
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
    return WeekOverviewGesture(
      open: picking,
      onToggle: toggleStrip,
      child: timetable,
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
          onPressed: editable ? () => editCourse(week, source: l) : null,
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
