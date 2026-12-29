import 'responsive_layout.dart';
import 'delayed_loading.dart';
import 'course_editor.dart';
import 'design_editor.dart';
import 'campus_card/page.dart';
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
import 'tab_deck.dart';
import 'wiki_motion.dart';
import 'page_effect.dart';
import 'wiki_settings.dart';
import 'wiki_background.dart';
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
  const WikiApp({this.now = DateTime.now, super.key});
  final DateTime Function() now;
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
    final design = appearance.design;
    final theme = appearance.classicStyle
        ? classicTheme(brightness, customSeed: appearance.personalSeed)
        : widget.theme(brightness, systemSeed: appearance.seed);
    final base =
        appearance.classicStyle &&
            design.transitions.forScene(MotionScene.pages) ==
                PageEffect.automatic &&
            !appearance.motionOff &&
            design.transitions.speed == 1
        ? theme
        : theme.copyWith(
            pageTransitionsTheme: wikiTransitionsFor(
              design,
              disabled: appearance.motionOff,
            ),
          );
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
          now: widget.now,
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
  const Dashboard({
    this.appearance,
    this.initialTab = WikiTab.home,
    this.now = DateTime.now,
    super.key,
  });
  // Keep minute scheduling and the agenda on the same time source.
  final DateTime Function() now;
  final WikiAppearance? appearance;
  final WikiTab initialTab;
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> with WidgetsBindingObserver {
  final deck = GlobalKey<WikiTabDeckState>();
  static const tabs = WikiTab.values;
  late WikiTab tab = widget.initialTab;
  final editingDashboard = ValueNotifier(false);
  WikiTab? returnTab;
  int todayRequest = 0;
  bool refreshingToday = false;
  ({DateTime anchor, DateTime date})? _agendaSelection;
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

  WikiPageMark get _examMark => WikiPageMark(
    countdownEntry.path,
    Icons.assignment_outlined,
    hue: colors.brightness == Brightness.dark ? 220 : 32,
  );

  Future<void> _openReminders({
    bool fromHome = false,
    bool signIn = false,
  }) async {
    if (signIn &&
        (!await requestAcademicLogin(context, store, localOnly: true) ||
            !mounted))
      return;
    await openNative(
      context,
      store,
      countdownEntry.path,
      countdownEntry.label,
      mark: fromHome ? _examMark : null,
      selectTab: followLink,
    );
    if (mounted) await _loadReminders();
  }

  bool _liquid = false;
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

  double get _bottomSpace => WikiGlassDock.insetOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _dirtyTabs.addAll(tabs);
    _liquid = WikiStyle.glass(context, GlassArea.dock);
  }

  final store = AcademicStore();
  final _cardMemory = CardViewMemory();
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
    _cardMemory.bind(store);
    if (_foreground) unawaited(store.ensureExamSchedule());
    setState(() => _dirtyTabs.addAll(tabs));
  }

  void _scheduleMinute() {
    timer?.cancel();
    if (!_foreground) return;
    final now = widget.now();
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
    editingDashboard.dispose();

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
      '/services/campus-card' ||
      '/life/nearby' ||
      '/services/library' ||
      '/study/credits' => 177,
      '/tools/countdown' => colors.brightness == Brightness.dark ? 220 : 32,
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
    cardMemory: _cardMemory,
  );
  void login() => changePage(WikiTab.profile, () => loggingIn = true);
  String? _openingSlot;

  Future<void> _editDesign(WikiAppearance appearance) async {
    final original = appearance.design;
    final courses =
        store.displayedLessons
            .map((l) => l.name)
            .where((n) => n.trim().isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => DesignEditor(
          initial: original,
          onApply: appearance.saveDesign,
          lowPerformance: appearance.lowPerformance,
          layout: store.homeLayout,
          systemSeed: appearance.seed,
          systemColor:
              !appearance.classicStyle &&
              appearance.systemColor &&
              appearance.hasSystemColor,
          courses: courses,
        ),
      ),
    );
  }

  Future<void> _settings(
    WikiAppearance appearance, {
    bool fromProfile = false,
  }) async {
    await Navigator.of(context).push(
      WikiRoute(
        WikiSettingsPage(
          appearance,
          mark: fromProfile ? mark(settingsEntry) : null,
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
            cardMemory: _cardMemory,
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
    if (next == tab) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      returnTab = fromLink && next != WikiTab.home ? tab : null;
      tab = next;
    });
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
      widget.now().toUtc().add(const Duration(hours: 8));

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
    final selection = _agendaSelection;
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
                          changePage(
                            WikiTab.home,
                            () =>
                                _agendaSelection = (anchor: anchor, date: date),
                          );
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

        Map<HomePanel, Widget> buildPanels(
          HomeLayout layout,
          WikiDesign style,
        ) {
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
              child: homePanel(
                panel,
                layout,
                style,
                () => timetable(layout, style),
              ),
            );
          }
          return panels;
        }

        final layout = store.homeLayout;
        final panels = buildPanels(layout, design);
        final inset = _bottomSpace;
        return ValueListenableBuilder<bool>(
          valueListenable: editingDashboard,
          child: SchoolOperationStatus(store.foundation),
          builder: (context, editing, status) => HomeEditor(
            editing: editing && tab == WikiTab.home,
            controller: scroll[WikiTab.home.index],
            appBar: appBar,
            status: status!,
            panels: panels,
            buildPreview: buildPanels,
            bottomSpace: inset,
            layout: layout,
            now: now,
            week: days.first.week,
            exams: editing ? homeExams : const [],
            design: design,
            segments: todaySegments,
            onSave: (layout, style) async {
              await store.saveHomeLayout(
                layout,
                design: identical(design, style) ? null : style.encode(),
              );
              if (mounted) widget.appearance?.appliedHomeDesign(style);
            },
            onClose: () => editingDashboard.value = false,
          ),
        );
      },
    );
  }

  Widget examsCard(HomeLayout layout, WikiDesign style) {
    final now = widget.now();
    final filter = layout.exams;
    final examColors = style.resolve(
      ColorZone.exams,
      colors,
      fill: classic ? colors.surface : colors.panel,
    );
    final records = store.canSyncExams ? store.examSchedule : null;
    final retry = store.canSyncExams && store.examFailed && !store.syncingExams;
    final needsLogin = !store.canSyncExams;
    final compactHeader =
        MediaQuery.sizeOf(context).width <
        MediaQuery.textScalerOf(context).scale(255);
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
                    hint: countdownEntry.label,
                    child: WikiPress(
                      key: const ValueKey('exams-link'),
                      onTap: () => _openReminders(fromHome: true),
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
                                  _examMark,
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
                        : () => _openReminders(fromHome: true, signIn: true),
                    child: ArchiveText(
                      retry
                          ? '重试同步'
                          : store.needsVerification
                          ? '继续验证'
                          : '登录查看',
                    ),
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
      child: ArchiveText(label, maxLines: 1, style: style),
    );
    final actions = <Widget>[
      if (store.localAvailable && store.loggedIn)
        TextButton.icon(
          onPressed: login,
          icon: const Icon(Icons.manage_accounts_outlined),
          label: ArchiveText(store.needsLogin ? '学校统一认证' : '登录设置'),
        ),
      const SizedBox(height: 16),
      ArchivePart.staggered(
        3,
        child: !store.loggedIn
            ? FilledButton.icon(
                onPressed: login,
                icon: const Icon(Icons.login),
                label: const ArchiveText('学校统一认证'),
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
                child: const ArchiveText('退出学校账号'),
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

  Widget homePanel(
    HomePanel panel,
    HomeLayout layout,
    WikiDesign style,
    Widget Function() timetable,
  ) => switch (panel) {
    HomePanel.schedule => ContentReveal.grouped(
      timetable(),
      revision: (store.initialized, store.schedule),
    ),
    HomePanel.exams => ContentReveal.sequence(
      examsCard(layout, style),
      revision: store.examSchedule,
    ),
    HomePanel.study || HomePanel.life => HomeToolGroup(
      group: panel,
      layout: layout,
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
            onDesign: widget.appearance?.saveDesign,
          ),
        ),
      );
    final profileSettings =
        page == WikiTab.profile && WikiPageWidth.tablet(context)
        ? widget.appearance
        : null;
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
                  title: ArchiveText('Wiki 体验版'),
                  subtitle: ArchiveText('独立安装，不接收正式版更新'),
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
                if (profileSettings == null) ...[
                  WikiMenuTile(
                    key: const ValueKey('open-design'),
                    leading: const BlogIcon(Icons.palette_outlined, hue: 266),
                    label: '配色与样式',
                    onTap: () => _editDesign(appearance),
                  ),
                  WikiMenuTile(
                    leading: mark(settingsEntry),
                    label: '设置',
                    onTap: () => _settings(appearance, fromProfile: true),
                  ),
                ] else
                  ListTile(
                    key: const ValueKey('open-design'),
                    leading: const BlogIcon(Icons.palette_outlined, hue: 266),
                    title: const ArchiveText('配色与样式'),
                    subtitle: WikiDesignSummary(appearance),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _editDesign(appearance),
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
        WikiTab.wallet => ColorZone.life,
      },
      colors,
      parent: ColorZone.appBar,
      fill: Theme.of(context).scaffoldBackgroundColor,
    );
    final side =
        (MediaQuery.sizeOf(context).width - WikiPageWidth.dashboard) / 2;
    final campusPanes = page == WikiTab.campus && WikiPageWidth.tablet(context);
    Widget pageHeading(String label) => Text(
      label,
      style: classic
          ? TextStyle(color: bar.ink)
          : Theme.of(context).textTheme.headlineLarge?.copyWith(color: bar.ink),
    );
    final appBar = AppBar(
      titleSpacing: campusPanes
          ? 0
          : side > 0
          ? side + 16
          : null,
      actionsPadding: !campusPanes && side > 0
          ? EdgeInsetsDirectional.only(end: side)
          : null,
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
        child: campusPanes
            ? WikiPageWidth(
                maxWidth: WikiPageWidth.dashboard,
                child: CampusDirectory.panes(
                  Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: pageHeading(page.title),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: pageHeading('武科大导航'),
                  ),
                ),
              )
            : !classic && page == WikiTab.home
            ? homeTitle(bar)
            : pageHeading(page.title),
      ),
      actions: [
        if (page == WikiTab.home)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              tooltip: '编辑首页',
              onPressed: store.initialized
                  ? () => editingDashboard.value = true
                  : null,
              icon: const Icon(Icons.edit_outlined),
            ),
          ),
        if (page == WikiTab.campus && !campusPanes)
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
          child: SafeArea(
            top: false,
            bottom: false,
            child: WikiPageWidth(
              maxWidth: page == WikiTab.profile && !WikiPageWidth.split(context)
                  ? WikiPageWidth.reading
                  : WikiPageWidth.dashboard,
              child: page == WikiTab.campus
                  ? CampusDirectory(
                      controller: scroll[page.index],
                      onOpen: open,
                      onNavigate: (path, title) => openNative(
                        context,
                        store,
                        path,
                        title,
                        selectTab: followLink,
                        cardMemory: _cardMemory,
                      ),
                      bottomSpace: _bottomSpace,
                    )
                  : ListView(
                      controller: scroll[page.index],
                      padding: classic
                          ? const EdgeInsets.fromLTRB(16, 12, 16, 22)
                          : EdgeInsets.fromLTRB(16, 4, 16, 24 + _bottomSpace),
                      children:
                          page == WikiTab.profile &&
                              WikiPageWidth.split(context)
                          ? [
                              WikiColumns(
                                key: const ValueKey('profile-columns'),
                                leadingFlex: 2,
                                trailingFlex: 3,
                                children: profileSettings == null
                                    ? [children.first, children.last]
                                    : [
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: children,
                                        ),
                                        ContentReveal.grouped(
                                          WikiSettingsPanel(
                                            profileSettings,
                                            embedded: true,
                                            key: const ValueKey(
                                              'profile-settings',
                                            ),
                                          ),
                                        ),
                                      ],
                              ),
                            ]
                          : children,
                    ),
            ),
          ),
        ),
      ],
    );
    if (page != WikiTab.profile) return content;
    return WikiSlidingPanes(
      showSecond: loggingIn,
      keepSecond: false,
      first: WikiBackgroundSurface(child: content),
      second: AcademicQuery(
        store,
        'login',
        onClose: () => changePage(WikiTab.profile, () => loggingIn = false),
      ),
    );
  }

  Widget tabBody(WikiTab page) {
    // Drag previews can expose an unselected tab. Only an actual selection
    // should start the wallet's identity check and read-only card queries.
    if (page == WikiTab.wallet) {
      if (!context.design.dock.ids.contains(page.name))
        return const SizedBox.shrink();
      return CampusCardQueryPage(
        key: ValueKey(_cardMemory.revision),
        store: store,
        wallet: true,
        onDesign: widget.appearance?.saveDesign,
        onEditing: (value) => editingDashboard.value = value,
        memory: _cardMemory,
        active: tab == page && _openingSlot != '/services/campus-card',
      );
    }
    if (!_tabBodies.containsKey(page) ||
        (page == tab && _dirtyTabs.contains(page))) {
      _dirtyTabs.remove(page);
      final child = body(page);
      // Profile has a second, opaque login pane. The wallet owns its scaffold.
      _tabBodies[page] = page == WikiTab.profile
          ? child
          : WikiBackgroundSurface(child: child);
    }
    return _tabBodies[page]!;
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
        if (didPop || editingDashboard.value) return;
        if (tab == WikiTab.profile && loggingIn) {
          changePage(WikiTab.profile, () => loggingIn = false);
        } else {
          choose(returnTab ?? WikiTab.home);
        }
      },
      child: Scaffold(
        extendBody: _liquid,
        body: ValueListenableBuilder<bool>(
          valueListenable: editingDashboard,
          child: WikiTabDeck(key: deck, selected: tab, page: tabBody),
          builder: (_, editing, child) => SchoolKeyReminder(
            store,
            enabled: !loggingIn && !editing,
            child: child!,
          ),
        ),
        bottomNavigationBar: ValueListenableBuilder<bool>(
          valueListenable: editingDashboard,
          child: WikiDock(
            index: activeSlot < 0 ? order.indexOf(tab) : activeSlot,
            onSelected: _selectSlot,
            onScrub: (slot) => deck.currentState?.scrub(slot),
            onScrubEnd: (slot, velocity) =>
                deck.currentState?.finish(slot, velocity),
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
