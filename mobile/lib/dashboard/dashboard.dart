import 'dart:async';

import 'package:flutter/material.dart';

import '../academic/login.dart';
import '../academic/store.dart';
import '../app_update.dart';
import '../blog_surface.dart';
import '../campus_card/page.dart';
import '../exam_schedule.dart';
import '../exams/reminders.dart';
import '../home/tab.dart';
import '../native_pages.dart';
import '../profile/tab.dart';
import '../school_key_reminder.dart';
import '../school_operation_status.dart';
import '../tab_deck.dart';
import '../week.dart';
import '../wiki_dock.dart';
import '../wiki_glass.dart';
import '../wiki_motion.dart';
import '../wiki_page.dart';
import '../wiki_settings.dart';
import '../wiki_style.dart';
import 'campus_tab.dart';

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
  List<ScheduledExam> _personalExams = const [];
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
    hue: toolHue(countdownEntry.path, colors.brightness),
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
    hue: toolHue(entry.path, colors.brightness),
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

  Widget body(WikiTab page) {
    final controller = scroll[page.index];
    switch (page) {
      case WikiTab.schedule:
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

      case WikiTab.home:
        return HomeTab(
          store: store,
          controller: controller,
          now: widget.now,
          personalExams: _personalExams,
          examMark: _examMark,
          onReminders: ({required signIn}) =>
              _openReminders(fromHome: true, signIn: signIn),
          mark: mark,
          open: (entry, source) => open(entry, source: source),
          fullSchedule: fullSchedule,
          active: () => tab == WikiTab.home,
          editing: editingDashboard,
          bottomSpace: _bottomSpace,
          onDesign: widget.appearance?.appliedHomeDesign,
        );
      case WikiTab.profile:
        return ProfileTab(
          store: store,
          updater: updater,
          appearance: widget.appearance,
          loggingIn: loggingIn,
          login: login,
          closeLogin: () =>
              changePage(WikiTab.profile, () => loggingIn = false),
          open: open,
          openSettings: () {
            if (widget.appearance case final appearance?)
              _settings(appearance, fromProfile: true);
          },
          mark: mark,
          controller: controller,
          bottomSpace: _bottomSpace,
        );
      case WikiTab.campus:
        return CampusTab(
          controller: controller,
          status: SchoolOperationStatus(store.foundation),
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
        );
      case WikiTab.wallet:
        return wallet();
    }
  }

  Widget wallet() {
    if (!context.design.dock.ids.contains(WikiTab.wallet.name))
      return const SizedBox.shrink();
    return CampusCardQueryPage(
      key: ValueKey(_cardMemory.revision),
      store: store,
      wallet: true,
      onDesign: widget.appearance?.saveDesign,
      onEditing: (value) => editingDashboard.value = value,
      memory: _cardMemory,
      active: tab == WikiTab.wallet && _openingSlot != '/services/campus-card',
    );
  }

  Widget tabBody(WikiTab page) {
    // Drag previews can expose an unselected tab. Only an actual selection
    // should start the wallet's identity check and read-only card queries.

    if (page == WikiTab.wallet) return wallet();
    if (!_tabBodies.containsKey(page) ||
        (page == tab && _dirtyTabs.contains(page))) {
      _dirtyTabs.remove(page);
      _tabBodies[page] = body(page);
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
