import 'delayed_loading.dart';
import 'course_editor.dart';
import 'countdown.dart';
import 'balanced_text.dart';
import 'home_editor.dart';
import 'home_layout.dart';
import 'wiki_glass.dart';
import 'home_tools.dart';
import 'expressive.dart';
import 'wiki_style.dart';
import 'app_update.dart';
import 'daily_timeline.dart';
import 'exam_schedule.dart';
import 'home_agenda.dart';
import 'school_operation_status.dart';
import 'wiki_dock.dart';
import 'wiki_motion.dart';
import 'wiki_settings.dart';
import 'school_key_page.dart';
import 'school_key_reminder.dart';
import 'wiki_page.dart';

import 'package:flutter_localizations/flutter_localizations.dart';

import 'blog_surface.dart';
import 'campus_directory.dart';

import 'dart:async';

import 'academic.dart';
import 'week.dart';
import 'course_tile.dart';
import 'week_menu.dart';
import 'native_pages.dart';

import 'package:flutter/material.dart';

import 'archive_motion.dart';

import 'package:flutter/foundation.dart';

import 'foundation/debug_probe.dart';
import 'foundation/system_probe.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final route = WidgetsBinding.instance.platformDispatcher.defaultRouteName;
  if (kDebugMode && route.startsWith('/foundation-auth-probe/')) {
    runApp(
      route.endsWith('/files')
          ? FoundationSystemProbe()
          : FoundationAuthProbe(route.split('/').last),
    );
  } else {
    runApp(const WikiApp());
  }
}

class WikiApp extends StatefulWidget {
  const WikiApp({super.key});
  ThemeData theme(Brightness brightness, {Color? systemSeed}) =>
      expressiveTheme(brightness, systemSeed: systemSeed);

  @override
  State<WikiApp> createState() => _WikiAppState();
}

class _WikiAppState extends State<WikiApp> {
  final appearance = WikiAppearance();
  late final Future<void> _restoredAppearance;

  @override
  void initState() {
    super.initState();
    // Retain the Android launch surface until the saved theme is known.
    final binding = WidgetsBinding.instance;
    binding.deferFirstFrame();
    _restoredAppearance = appearance.restore().whenComplete(
      binding.allowFirstFrame,
    );
  }

  @override
  void dispose() {
    appearance.dispose();
    super.dispose();
  }

  ThemeData theme(Brightness brightness) {
    final base = appearance.classicStyle
        ? classicTheme(brightness, customSeed: appearance.personalSeed)
        : widget
              .theme(brightness, systemSeed: appearance.seed)
              .copyWith(pageTransitionsTheme: wikiPageTransitions);
    final design = appearance.design;
    final bar = design.resolve(
      ColorZone.appBar,
      base.colorScheme,
      fill: base.scaffoldBackgroundColor,
    );
    if (!bar.changed) return base;
    return base.copyWith(
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: bar.fill,
        foregroundColor: bar.ink,
        iconTheme: IconThemeData(color: bar.ink),
        actionsIconTheme: IconThemeData(
          color: bar.accentChanged ? bar.emphasis : bar.ink,
        ),
        titleTextStyle: base.appBarTheme.titleTextStyle?.copyWith(
          color: bar.ink,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _restoredAppearance,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const SizedBox.shrink();
      }
      return ListenableBuilder(
        listenable: appearance,
        child: Dashboard(
          appearance: appearance,
          initialTab: appearance.openScheduleOnLaunch
              ? WikiTab.schedule
              : WikiTab.home,
        ),
        builder: (context, home) => MaterialApp(
          title: 'WUST Wiki',
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('zh', 'CN')],
          debugShowCheckedModeBanner: false,
          theme: theme(Brightness.light),
          darkTheme: theme(Brightness.dark),
          themeMode: appearance.theme,
          themeAnimationDuration:
              !appearance.animatePalette || appearance.motionOff
              ? Duration.zero
              : const Duration(milliseconds: 160),
          builder: (context, child) {
            final media = MediaQuery.of(context);
            return WikiStyle(
              look: appearance.look,
              design: appearance.design,
              child: MediaQuery(
                data: appearance.motionOff
                    ? media.copyWith(disableAnimations: true)
                    : media,
                child: WeekMenuHost(child: child!),
              ),
            );
          },
          home: home,
        ),
      );
    },
  );
}

class Dashboard extends StatefulWidget {
  const Dashboard({this.appearance, this.initialTab = WikiTab.home, super.key});
  final WikiAppearance? appearance;
  final WikiTab initialTab;
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final motion = AnimationController(
    vsync: this,
    duration: WikiMotion.enter,
    value: 1,
  );
  static const tabs = WikiTab.values;
  late final visitedTabs = {widget.initialTab};
  late WikiTab tab = widget.initialTab, previous = widget.initialTab;
  final editingHome = ValueNotifier(false);
  WikiTab? returnTab;
  int todayRequest = 0;
  bool refreshingToday = false;
  List<ScheduledExam> _personalExams = const [];
  List<ScheduledExam> get homeExams =>
      mergeHomeExams(store.examSchedule ?? const [], _personalExams);
  int _reminderRead = 0;
  Future<void> _loadReminders() async {
    final request = ++_reminderRead;
    try {
      final records = await readHomeCountdowns();
      if (mounted && request == _reminderRead)
        changePage(WikiTab.home, () => _personalExams = records);
    } on Object {
      // The countdown screen reports unreadable storage and offers retry.
    }
  }

  Future<void> _openReminders() async {
    await openNative(
      context,
      store,
      '/tools/countdown',
      '考试倒计时',
      selectTab: followLink,
    );
    if (mounted) await _loadReminders();
  }

  bool _liquid = false, _springTabs = false;
  // A hidden page keeps its exact widget subtree until selected again.
  // Store updates and the minute tick need only rebuild the visible page.
  final _tabBodies = <WikiTab, Widget>{};
  final _dirtyTabs = WikiTab.values.toSet();
  void changePage(WikiTab page, VoidCallback update) {
    setState(() {
      update();
      _dirtyTabs.add(page);
    });
  }

  late final pageSprings = WikiPageSprings(this, tabs.length, tab.index);
  double get _bottomSpace => WikiGlassDock.insetOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _dirtyTabs.addAll(tabs);
    final liquid = WikiStyle.glass(context);
    final springTabs =
        !WikiStyle.classic(context) && !WikiMotion.reduced(context);
    if (_liquid != liquid ||
        _springTabs != springTabs ||
        WikiMotion.reduced(context)) {
      _liquid = liquid;
      _springTabs = springTabs;
      pageSprings.select(tab.index, animate: false);
      motion.value = 1;
    }
  }

  final store = AcademicStore();
  final updater = WikiUpdater();
  bool _foreground = true;
  Timer? timer;
  final scroll = List.generate(tabs.length, (_) => ScrollController());
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    store.addListener(refresh);
    store.init();
    unawaited(_loadReminders());
    _scheduleMinute();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(checkAppUpdate()),
    );
  }

  Future<void> checkAppUpdate() async {
    if (const bool.fromEnvironment('WIKI_UX_PREVIEW') ||
        !mounted ||
        !await updater.checkAutomatically() ||
        !mounted ||
        !_foreground ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final release = updater.release;
    if (release == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('发现新版本 ${release.name}'),
        action: SnackBarAction(
          label: '查看',
          onPressed: () => AppUpdateTile.open(context, updater),
        ),
      ),
    );
  }

  void refresh() {
    if (!mounted) return;
    if (_foreground) unawaited(store.ensureExamSchedule());
    setState(() => _dirtyTabs.addAll(tabs));
  }

  void _scheduleMinute() {
    timer?.cancel();
    if (!_foreground) return;
    final now = DateTime.now();
    timer = Timer(
      Duration(milliseconds: 60000 - now.second * 1000 - now.millisecond),
      tick,
    );
  }

  void tick() {
    _scheduleMinute();
    store.expire();
    refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) timer?.cancel();
    if (_foreground) {
      unawaited(widget.appearance?.refreshSystemColor());
      unawaited(store.ensureExamSchedule(resume: true));
      tick();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    store.removeListener(refresh);
    timer?.cancel();
    updater.dispose();
    editingHome.dispose();
    motion.dispose();
    pageSprings.dispose();
    for (final c in scroll) {
      c.dispose();
    }
    super.dispose();
  }

  bool loggingIn = false;
  WikiPageMark mark(Entry entry) => WikiPageMark(
    entry.path,
    entry.icon,
    hue: switch (entry.path) {
      '/tools/dorm' ||
      '/life/nearby' ||
      '/services/library' ||
      '/study/credits' => 177,
      '/tools/countdown' ||
      '/study/exams' => colors.brightness == Brightness.dark ? 220 : 32,
      '/tools/contests' || '/services/notices' => 32,
      '/tools/gpa' || '/study/status' || '/services/laundry' => 266,
      _ => 220,
    },
  );
  Future<void> open(Entry entry, {WikiPageMark? source}) => openNative(
    context,
    store,
    entry.path,
    entry.label,
    selectTab: followLink,
    mark: source ?? mark(entry),
  );
  void login() => changePage(WikiTab.profile, () => loggingIn = true);
  String? _openingSlot;

  Future<void> _settings(
    WikiAppearance appearance, {
    bool fromProfile = false,
  }) async {
    await Navigator.of(context).push(
      WikiRoute(
        WikiSettingsPage(
          appearance,
          mark: fromProfile ? mark(settingsEntry) : null,
          layout: store.homeLayout,
          courses:
              store.displayedLessons
                  .map((l) => l.name)
                  .where((n) => n.trim().isNotEmpty)
                  .toSet()
                  .toList()
                ..sort(),
        ),
        WikiMotion.reduced(context),
        hasSticker: fromProfile,
      ),
    );
  }

  Future<void> _selectSlot(int index) async {
    if (_openingSlot != null) return;
    final order = context.design.dock;
    final slot = order.slots[index];
    if (slot.tab case final page?) {
      choose(page);
      return;
    }
    setState(() => _openingSlot = slot.id);
    try {
      if (slot.switcher) {
        final result = await showWikiSheet<WikiTab>(
          context,
          (c) => SafeArea(
            top: false,
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                  child: Text('切换页面', style: Theme.of(c).textTheme.titleLarge),
                ),
                for (final t in order.hidden)
                  ListTile(
                    title: Text(t.title),
                    leading: Icon(t == tab ? t.activeIcon : t.icon),
                    selected: t == tab,
                    trailing: t == tab ? const Icon(Icons.check_rounded) : null,
                    onTap: () => Navigator.pop(c, t),
                  ),
              ],
            ),
          ),
        );
        if (mounted && result != null) choose(result);
      } else if (slot.tool case final entry?) {
        if (entry.path == settingsEntry.path) {
          if (widget.appearance case final appearance?)
            await _settings(appearance);
        } else if (entry.path == '/tools/countdown') {
          await _openReminders();
        } else {
          await openNative(
            context,
            store,
            entry.path,
            entry.label,
            selectTab: followLink,
          );
        }
      }
    } finally {
      if (mounted) setState(() => _openingSlot = null);
    }
  }

  void followLink(WikiTab next) => choose(next, fromLink: true);
  void fullSchedule() {
    todayRequest++;
    _dirtyTabs.add(WikiTab.schedule);
    followLink(WikiTab.schedule);
  }

  void choose(WikiTab next, {bool fromLink = false}) {
    final reduced = WikiMotion.reduced(context);
    if (next == tab) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      returnTab = fromLink && next != WikiTab.home ? tab : null;
      previous = tab;
      tab = next;
      visitedTabs
        ..remove(next)
        ..add(next);
    });
    if (_springTabs) {
      pageSprings.select(tab.index);
    } else if (reduced) {
      motion.value = 1;
    } else {
      motion.forward(from: 0);
    }
  }

  ColorScheme get colors => Theme.of(context).colorScheme;
  bool get classic => WikiStyle.classic(context);
  Widget _classicPanel(Widget child, {Color? fill}) => Material(
    color: fill ?? colors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: colors.outlineVariant),
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );

  DateTime get beijingNow =>
      DateTime.now().toUtc().add(const Duration(hours: 8));

  Widget homeTitle(AreaColors bar) {
    final now = beijingNow;
    final type = Theme.of(context).textTheme;
    return Row(
      children: [
        const ExpressiveBadge(Icons.auto_stories_rounded, size: 40, lobes: 10),
        const SizedBox(width: 10),
        Expanded(
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '武科大 Wiki',
                  style: type.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: bar.ink,
                  ),
                ),
              ),
              if (context.design.showDate)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${now.month}月${now.day}日  星期${'一二三四五六日'[now.weekday - 1]}',
                    style: type.labelLarge?.copyWith(color: bar.muted),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> syncToday() async {
    if (refreshingToday) return;
    changePage(WikiTab.home, () => refreshingToday = true);
    try {
      await syncAcademicSchedule(context, store);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is FormatException ? error.message : '课表同步失败，请稍后重试。',
            ),
          ),
        );
      }
    } finally {
      if (mounted) changePage(WikiTab.home, () => refreshingToday = false);
    }
  }

  Widget homeContent(Widget appBar) {
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 22;
    final now = beijingNow;
    final week = store.courseWeekOn(chinaDay());
    final lessons = store.displayedLessons;
    final todaysLessons =
        lessons
            .where(
              (l) =>
                  l.placed && l.day == now.weekday && l.weeks!.contains(week),
            )
            .toList()
          ..sort((a, b) => a.sections!.first.compareTo(b.sections!.first));
    final slots = <({Lesson lesson, int start, int end})>[];
    for (final lesson in todaysLessons) {
      final periods = lesson.sections!;
      var start = periods.first, end = start;
      for (final section in periods.skip(1)) {
        if (section != end + 1) {
          slots.add((lesson: lesson, start: start, end: end));
          start = section;
        }
        end = section;
      }
      slots.add((lesson: lesson, start: start, end: end));
    }
    slots.sort((a, b) => a.start.compareTo(b.start));
    final courseNames =
        lessons
            .where((l) => classic || l.placed)
            .map((lesson) => lesson.name)
            .toSet()
            .toList()
          ..sort();
    final design = context.design;
    final agenda = design.resolve(
      ColorZone.agenda,
      colors,
      fill: classic ? colors.surface : colors.panel,
    );
    final courseAccents = {
      for (final (i, name) in courseNames.indexed)
        if (todaysLessons.any((lesson) => lesson.name == name))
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
    final today = {
      'status': !store.initialized
          ? 'loading'
          : store.schedule == null && lessons.isEmpty
          ? 'missing'
          : week == null
          ? 'unknown'
          : 'ready',
      'uncertain': lessons.any(
        (l) => !l.placed && (l.day == 0 || l.day == now.weekday),
      ),
    };
    final status = today['status'];
    final syncingToday = refreshingToday || store.syncingSchedule;
    final message = switch (status) {
      'missing' => syncingToday ? '正在同步课表…' : '课表尚未同步',
      'loading' => '正在读取课表',
      'unknown' => '当前教学周待确认',
      _ => today['uncertain'] == true ? '部分排课时间待确认' : '今日无课',
    };
    return FutureBuilder<Json>(
      future: nativeData,
      builder: (_, snapshot) {
        final times = snapshot.data?['times']?[store.campus] as List? ?? [];
        final nowMinute = now.hour * 60 + now.minute;
        final periods = [
          for (final slot in slots)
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
        ];
        final segments = <DailySegment>[];
        for (final period in periods) {
          final start = clockMinutes(period.start),
              end = clockMinutes(period.end);
          if (start != null && end != null && start < end) {
            segments.add((start: start, end: end, color: period.accent));
          }
        }
        final timing = dailyTiming(segments, nowMinute);
        Widget timetable() {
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
                        day: now.weekday,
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
                        now: nowMinute,
                        accent: agenda.accentChanged
                            ? agenda.emphasis
                            : period.accent,
                        next:
                            timing.nextStart != null &&
                            clockMinutes(period.start) == timing.nextStart,
                        inClass: timing.inClass,
                      ),
                    ),
                  ),
                ],
              ],
            );
          }

          final timeline = AreaContent(
            agenda,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (store.homeLayout.timeline)
                  DailyTimeline(segments: segments, now: nowMinute),
                if (compact.length < periods.length)
                  TodayAgenda(
                    count: periods.length,
                    compact: rowsFor(false),
                    full: rowsFor(true),
                    largeText: largeText,
                  )
                else
                  rowsFor(false),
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
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ArchivePart(
                      start: 0,
                      end: .68,
                      travel: const Offset(-9, 0),
                      child: ScheduleHeader(
                        segments: segments,
                        layout: store.homeLayout,
                        now: now,
                        week: week,
                        onOpen: fullSchedule,
                      ),
                    ),
                    if (status == 'missing') syncAction,
                    const SizedBox(height: 9),
                    if (slots.isNotEmpty)
                      ColoredBox(
                        color: agenda.fillChanged
                            ? agenda.fill
                            : Colors.transparent,
                        child: timeline,
                      ),
                    if (slots.isEmpty || today['uncertain'] == true)
                      ArchivePart(
                        start: .32,
                        end: 1,
                        axis: ArchiveRevealAxis.vertical,
                        travel: const Offset(0, 5),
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
              ArchivePart(
                start: 0,
                end: .68,
                travel: const Offset(-9, 0),
                child: ScheduleHeader(
                  segments: segments,
                  layout: store.homeLayout,
                  week: week,
                  now: now,
                  message: slots.isEmpty ? message : null,
                  onOpen: fullSchedule,
                ),
              ),
              if (status == 'missing') syncAction,
              if (slots.isNotEmpty)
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
              if (slots.isNotEmpty && today['uncertain'] == true)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Text(
                    message,
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                ),
            ],
          );
        }

        final layout = store.homeLayout;
        final order = layout.panels.where(
          (panel) =>
              !layout.hiddenPanels.contains(panel) &&
              HomeToolGroup.visible(panel, layout),
        );
        final panels = <HomePanel, Widget>{};
        for (final (index, panel) in order.indexed) {
          panels[panel] = Padding(
            padding: EdgeInsets.only(
              top: index > 0 && panel == HomePanel.schedule ? 14 : 0,
            ),
            child: homePanel(panel, timetable),
          );
        }
        final inset = _bottomSpace;
        return ValueListenableBuilder<bool>(
          valueListenable: editingHome,
          child: SchoolOperationStatus(store.foundation),
          builder: (context, editing, status) => HomeEditor(
            editing: editing,
            controller: scroll[WikiTab.home.index],
            appBar: appBar,
            status: status!,
            panels: panels,
            bottomSpace: inset,
            layout: layout,
            now: now,
            week: week,
            exams: editing ? homeExams : const [],
            design: design,
            segments: segments,
            onSave: (layout, style) async {
              await store.saveHomeLayout(
                layout,
                design: identical(design, style) ? null : style.encode(),
              );
              if (mounted) widget.appearance?.appliedHomeDesign(style);
            },
            onClose: () => editingHome.value = false,
          ),
        );
      },
    );
  }

  Widget examsCard() {
    final now = DateTime.now();
    final filter = store.homeLayout.exams;
    final examColors = context.design.resolve(
      ColorZone.exams,
      colors,
      fill: classic ? colors.surface : colors.panel,
    );
    final records = store.canSyncExams ? store.examSchedule : null;
    final retry = store.canSyncExams && store.examFailed && !store.syncingExams;
    final needsLogin = !store.canSyncExams;
    final action = needsLogin
        ? (store.needsVerification ? '继续验证' : '登录查看')
        : retry
        ? '重试同步'
        : '考试安排';
    final compactHeader =
        MediaQuery.sizeOf(context).width <
        MediaQuery.textScalerOf(context).scale(16) * 10 + 138;
    final all = mergeHomeExams(records ?? const [], _personalExams);
    final hasPersonal = filter.visible(_personalExams, now).isNotEmpty;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: BlogPanel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    hint: action,
                    child: WikiPress(
                      key: const ValueKey('exams-link'),
                      onTap: () => retry && compactHeader
                          ? unawaited(store.ensureExamSchedule(force: true))
                          : unawaited(open(agendaExamsEntry)),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final room =
                                box.maxWidth -
                                filter.label.length *
                                    MediaQuery.textScalerOf(context).scale(16);
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (room >= 82) ...[
                                  mark(agendaExamsEntry),
                                  const SizedBox(width: 10),
                                ],
                                Flexible(
                                  child: BalancedText(
                                    filter.label,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          color: examColors.ink,
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: examColors.muted,
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
                if (!compactHeader && (needsLogin || retry))
                  TextButton(
                    onPressed: retry
                        ? () => unawaited(store.ensureExamSchedule(force: true))
                        : () => open(agendaExamsEntry),
                    child: Text(action),
                  ),
                IconButton(
                  style: classic
                      ? null
                      : IconButton.styleFrom(
                          foregroundColor: examColors.accentChanged
                              ? examColors.onTint
                              : ColorZone.onExamAccent(
                                  colors,
                                  classic: classic,
                                ),
                          backgroundColor: examColors.accentChanged
                              ? examColors.tint
                              : ColorZone.defaultAccent(
                                  ColorZone.exams,
                                  colors,
                                  classic: classic,
                                ),
                        ),
                  tooltip: '考试倒计时',
                  onPressed: _openReminders,
                  icon: const Icon(Icons.timer_outlined),
                ),
              ],
            ),
            if (!needsLogin || hasPersonal || filter.manual)
              HomeExamAgenda(
                now: now,
                exams: all,
                filter: filter,
                known: records != null || filter.manual || hasPersonal,
                syncing: store.syncingExams,
                failed: store.examFailed,
                progress: SchoolOperationStatus.examSync(
                  store.foundation,
                  store.examSyncStartedAt,
                ),
                onRetry: () => unawaited(store.ensureExamSchedule(force: true)),
              ),
          ],
        ),
        padding: classic
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 6)
            : const EdgeInsets.fromLTRB(14, 8, 8, 8),
        quiet: true,
        zone: ColorZone.exams,
      ),
    );
  }

  Widget profileCard() {
    final design = context.design;
    final account = design.resolve(
      ColorZone.account,
      colors,
      fill: store.loggedIn
          ? colors.secondaryContainer
          : colors.primaryContainer,
      ink: store.loggedIn
          ? colors.onSecondaryContainer
          : colors.onPrimaryContainer,
    );
    final (title, detail) = store.token == 'local' && store.needsLogin
        ? (store.needsVerification ? '请完成学校验证' : '请重新登录学校账号', null)
        : store.token == 'local'
        ? store.unifiedVerified
              ? ('统一认证已登录', store.localVerified ? '教务已连接' : null)
              : store.localVerified
              ? ('教务已连接', '统一认证待验证')
              : ('学校账号已保存', null)
        : (store.loggedIn ? '学校网页登录已连接' : '未登录', null);
    Widget status(String label, TextStyle? style) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: classic ? Alignment.centerLeft : Alignment.center,
      child: Text(label, maxLines: 1, style: style),
    );
    final actions = <Widget>[
      if (store.localAvailable && store.loggedIn)
        TextButton.icon(
          onPressed: login,
          icon: const Icon(Icons.manage_accounts_outlined),
          label: Text(store.needsLogin ? '学校统一认证' : '登录设置'),
        ),
      const SizedBox(height: 16),
      ArchivePart.staggered(
        3,
        child: !store.loggedIn
            ? FilledButton.icon(
                onPressed: login,
                icon: const Icon(Icons.login),
                label: const Text('学校统一认证'),
              )
            : OutlinedButton(
                onPressed: () async {
                  try {
                    await store.logout();
                  } catch (_) {
                    if (mounted)
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('本机已退出，远端会话撤销未确认。')),
                      );
                  }
                },
                child: const Text('退出学校账号'),
              ),
      ),
    ];
    if (classic) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BlogPanel(
            ListTile(
              leading: BlogIcon(
                store.loggedIn
                    ? Icons.verified_user_outlined
                    : Icons.person_outline,
                hue: store.loggedIn ? 178 : 220,
              ),
              title: ArchivePart(
                travel: const Offset(-8, 0),
                child: status(title, null),
              ),
              subtitle: detail == null ? null : status(detail, null),
            ),
            hue: store.loggedIn ? 178 : 220,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            zone: ColorZone.account,
          ),
          ...actions,
        ],
      );
    }
    return Material(
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(design.corner(32)),
      color: account.fill,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          design.spacing(28),
          20,
          design.spacing(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: account.accentChanged
                  ? CircleAvatar(
                      radius: 42,
                      backgroundColor: account.accent,
                      child: Icon(
                        store.loggedIn
                            ? Icons.verified_user_rounded
                            : Icons.person_rounded,
                        size: 42,
                        color: account.onAccent,
                      ),
                    )
                  : ExpressiveBadge(
                      store.loggedIn
                          ? Icons.verified_user_rounded
                          : Icons.person_rounded,
                      hue: store.loggedIn ? 178 : 220,
                      size: 84,
                      lobes: 10,
                    ),
            ),
            const SizedBox(height: 14),
            ArchivePart(
              travel: const Offset(-8, 0),
              child: status(
                title,
                Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(color: account.ink),
              ),
            ),
            if (detail != null) ...[
              const SizedBox(height: 4),
              status(
                detail,
                Theme.of(context).textTheme.titleMedium
                    ?.copyWith(color: account.ink),
              ),
            ],
            ...actions,
          ],
        ),
      ),
    );
  }

  void openDirectory() =>
      open((label: '武科大导航', path: '/navigation', icon: Icons.explore_outlined));

  Widget homePanel(HomePanel panel, Widget Function() timetable) =>
      switch (panel) {
        HomePanel.schedule => ContentReveal.grouped(
          timetable(),
          revision: (store.initialized, store.schedule),
        ),
        HomePanel.exams => ContentReveal.sequence(
          examsCard(),
          revision: store.examSchedule,
        ),
        HomePanel.study || HomePanel.life => HomeToolGroup(
          group: panel,
          layout: store.homeLayout,
          open: (entry, source) => open(entry, source: source),
          mark: mark,
        ),
      };

  Widget body(WikiTab page) {
    if (page == WikiTab.schedule)
      return SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: _bottomSpace),
          child: WeekPage(
            store,
            todayRequest: todayRequest,
            onDesign: widget.appearance?.saveCourseDesign,
          ),
        ),
      );
    final children = <Widget>[];
    if (page == WikiTab.home && !store.initialized) {
      children.add(
        const SizedBox(
          height: 380,
          child: DelayedLoading(child: WikiSkeleton()),
        ),
      );
    }
    if (page == WikiTab.profile)
      children.addAll([
        ContentReveal.grouped(profileCard(), revision: store.loggedIn),
        const SizedBox(height: 16),
        ContentReveal.grouped(
          ExpressiveList(
            children: [
              if (store.loggedIn) ...[
                WikiMenuTile(
                  leading: mark(_studentEntry),
                  label: '学籍信息',
                  onTap: () => open(_studentEntry),
                ),
              ],
              if (const bool.fromEnvironment('WIKI_UX_PREVIEW'))
                const ListTile(
                  title: Text('Wiki 体验版'),
                  subtitle: Text('独立安装，不接收正式版更新'),
                )
              else
                AppUpdateTile(updater),
              if (store.localAvailable && store.token == 'local') ...[
                ListTile(
                  leading: const BlogIcon(Icons.key_outlined),
                  title: const BalancedText('本机免密登录'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    WikiRoute(
                      SchoolKeyPage(store),
                      WikiMotion.reduced(context),
                    ),
                  ),
                ),
              ],
              if (widget.appearance case final appearance?) ...[
                WikiMenuTile(
                  leading: mark(settingsEntry),
                  label: '设置',
                  onTap: () => _settings(appearance, fromProfile: true),
                ),
              ],
            ],
          ),
        ),
      ]);
    final bar = context.design.resolve(
      switch (page) {
        WikiTab.home => ColorZone.homeBar,
        WikiTab.campus => ColorZone.campusBar,
        WikiTab.profile => ColorZone.profileBar,
        WikiTab.schedule => ColorZone.weekBar,
      },
      colors,
      parent: ColorZone.appBar,
      fill: Theme.of(context).scaffoldBackgroundColor,
    );
    final appBar = AppBar(
      backgroundColor: bar.fillChanged
          ? bar.fill
          : _liquid
          ? Colors.transparent
          : null,
      foregroundColor: bar.ink,
      iconTheme: IconThemeData(color: bar.ink),
      actionsIconTheme: IconThemeData(
        color: bar.accentChanged ? bar.emphasis : bar.ink,
      ),
      toolbarHeight: classic
          ? kToolbarHeight
          : page == WikiTab.home &&
                (MediaQuery.textScalerOf(context).scale(16) > 21 ||
                    MediaQuery.sizeOf(context).width < 360)
          ? 92
          : 68,
      title: ArchivePart(
        start: .20,
        end: .94,
        travel: const Offset(-10, 0),
        child: classic
            ? Text(page.title, style: TextStyle(color: bar.ink))
            : page == WikiTab.home
            ? homeTitle(bar)
            : Text(
                page.title,
                style: Theme.of(context).textTheme.headlineLarge
                    ?.copyWith(color: bar.ink),
              ),
      ),
      actions: [
        if (page == WikiTab.home)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              tooltip: '编辑首页',
              onPressed: store.initialized
                  ? () => editingHome.value = true
                  : null,
              icon: const Icon(Icons.edit_outlined),
            ),
          ),
        if (page == WikiTab.campus)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: classic
                ? TextButton.icon(
                    onPressed: openDirectory,
                    icon: const Icon(Icons.explore_outlined, size: 18),
                    label: const Text('武科大导航'),
                  )
                : FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(64, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      backgroundColor: colors.primaryContainer,
                      foregroundColor: colors.onPrimaryContainer,
                    ),
                    onPressed: openDirectory,
                    icon: const Icon(Icons.explore_outlined, size: 18),
                    label: const Text('武科大导航'),
                  ),
          ),
      ],
    );
    if (page == WikiTab.home && store.initialized) return homeContent(appBar);
    final content = Column(
      children: [
        appBar,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SchoolOperationStatus(store.foundation),
        ),
        Expanded(
          child: page == WikiTab.campus
              ? CampusDirectory(
                  controller: scroll[page.index],
                  onOpen: open,
                  bottomSpace: _bottomSpace,
                )
              : ListView(
                  controller: scroll[page.index],
                  padding: classic
                      ? const EdgeInsets.fromLTRB(16, 12, 16, 22)
                      : EdgeInsets.fromLTRB(16, 4, 16, 24 + _bottomSpace),
                  children: children,
                ),
        ),
      ],
    );
    if (page != WikiTab.profile) return content;
    return WikiSlidingPanes(
      showSecond: loggingIn,
      keepSecond: false,
      first: content,
      second: AcademicQuery(
        store,
        'login',
        onClose: () => changePage(WikiTab.profile, () => loggingIn = false),
      ),
    );
  }

  Widget tabPlane(WikiTab i) {
    final order = context.design.dock;
    final active = i == tab;
    final animation = _springTabs ? pageSprings.controllers[i.index] : motion;
    if ((active && _dirtyTabs.remove(i)) || !_tabBodies.containsKey(i)) {
      _tabBodies[i] = body(i);
    }
    final soft = context.design.motion == MotionChoice.calm;
    final page = ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: ArchiveMotionScope(
        animation: animation,
        enabled:
            !_springTabs &&
            active &&
            !WikiMotion.reduced(context) &&
            context.design.motion == MotionChoice.full,
        child: _tabBodies[i]!,
      ),
    );
    final direction = order.indexOf(tab) > order.indexOf(previous) ? 1.0 : -1.0;
    // Focus, semantics, hero ownership and ticking change exactly once on
    // selection. Only move the cached layer while the spring is in flight.
    final owned = ExcludeFocus(
      excluding: !active,
      child: TickerMode(
        enabled: active,
        child: HeroMode(
          enabled: active,
          child: ExcludeSemantics(
            excluding: !active,
            child: IgnorePointer(
              ignoring: !active,
              child: RepaintBoundary(child: page),
            ),
          ),
        ),
      ),
    );
    return AnimatedBuilder(
      key: ValueKey(i),
      animation: animation,
      child: owned,
      builder: (_, child) {
        final leaving = _springTabs
            ? animation.value > .001
            : i == previous && !motion.isCompleted;
        return Offstage(
          offstage: !active && !leaving,
          child: ArchivePlaneTransition(
            animation: !_springTabs && (active || leaving)
                ? motion
                : kAlwaysCompleteAnimation,
            kind: _springTabs || active
                ? ArchivePlaneKind.incoming
                : ArchivePlaneKind.outgoing,
            direction: direction,
            child: WikiPageSprings.transform(
              _springTabs ? animation.value : 1,
              child!,
              incoming: active,
              calm: soft,
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final order = context.design.dock;
    final activeSlot = _openingSlot == null
        ? -1
        : order.slots.indexWhere((slot) => slot.id == _openingSlot);
    return PopScope(
      canPop:
          tab == WikiTab.home ||
          (ModalRoute.of(context)?.willHandlePopInternally ?? false),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || editingHome.value) return;
        if (tab == WikiTab.profile && loggingIn) {
          changePage(WikiTab.profile, () => loggingIn = false);
        } else {
          choose(returnTab ?? WikiTab.home);
        }
      },
      child: Scaffold(
        extendBody: _liquid,
        body: ValueListenableBuilder<bool>(
          valueListenable: editingHome,
          child: Stack(
            fit: StackFit.expand,
            children: [for (final i in visitedTabs) tabPlane(i)],
          ),
          builder: (_, editing, child) => SchoolKeyReminder(
            store,
            enabled: !loggingIn && !editing,
            child: child!,
          ),
        ),
        bottomNavigationBar: ValueListenableBuilder<bool>(
          valueListenable: editingHome,
          child: WikiDock(
            index: activeSlot < 0 ? order.indexOf(tab) : activeSlot,
            onSelected: _selectSlot,
          ),
          builder: (_, editing, bar) => WikiDockVisibility(
            hidden: editing,
            floating: _liquid,
            child: bar!,
          ),
        ),
      ),
    );
  }
}

const _studentEntry = (
  label: '学籍信息',
  path: '/study/student',
  icon: Icons.badge_outlined,
);
