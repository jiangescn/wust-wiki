import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'academic/exam_query_source.dart';
import 'academic/login.dart' show requestAcademicLogin;
import 'archive_motion.dart';
import 'balanced_text.dart';
import 'blog_surface.dart';
import 'delayed_loading.dart';
import 'exam_schedule.dart';
import 'exams/past_exams.dart';
import 'exams/presentation.dart';
import 'exams/reminder_editor.dart';
import 'exams/reminders.dart';
import 'expressive.dart';
import 'responsive_layout.dart';
import 'school_operation_status.dart';
import 'wiki_style.dart';

export 'exams/presentation.dart' show SchoolExamRow, ExamDetails, ExamTimeBadge;
export 'exams/reminders.dart' show readHomeCountdowns;

class CountdownPage extends StatefulWidget {
  const CountdownPage({this.mark, this.store, super.key});

  final WikiPageMark? mark;
  final ExamQuerySource? store;

  @override
  State<CountdownPage> createState() => _CountdownPageState();
}

class _CountdownPageState extends State<CountdownPage> {
  List<PersonalExam>? _exams;
  bool _loadFailed = false, _saving = false;
  bool _querying = false;
  // Other terms are local to this screen. The home agenda always follows
  // the school's default selection, including after leaving this screen.
  ({Map<String, String> options, List<ScheduledExam> rows})? _filtered;
  late int? _account = widget.store?.examAccountRevision;
  DateTime _now = DateTime.now();
  late final Timer _clock;

  @override
  void initState() {
    super.initState();
    _load();
    widget.store?.addListener(_examScheduleChanged);
    unawaited(_syncSchoolExams());
    _clock = Timer.periodic(const Duration(seconds: 15), (_) {
      setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    widget.store?.removeListener(_examScheduleChanged);
    _clock.cancel();
    super.dispose();
  }

  void _examScheduleChanged() {
    final store = widget.store;
    if (store == null || !mounted) return;
    if (!store.hasLocalAccess || _account != store.examAccountRevision) {
      _filtered = null;
      _account = store.examAccountRevision;
    }
    setState(() {});
  }

  Future<void> _syncSchoolExams({bool force = false}) async {
    final store = widget.store;
    if (store == null) return;
    if (!store.initialized) await store.init();
    if (!mounted || !store.canSyncExams) return;
    final hadSession = store.hasLocalAccess;
    await store.ensureExamSchedule(force: force);
    // Resume a query interrupted by an expired session once. A guest can
    // always open their own reminders without being sent to sign-in.
    if (mounted && hadSession && !store.canSyncExams && store.loggedIn) {
      await _signIn(store);
    }
  }

  Future<void> _query({Map<String, String>? selection}) async {
    final store = widget.store;
    if (_querying || store?.syncingExams == true || _saving) return;
    setState(() {
      _querying = true;
      _now = DateTime.now();
    });
    try {
      if (store == null || _loadFailed) await _load();
      if (!mounted || store == null) return;
      if (!store.initialized) await store.init();
      if (!mounted) return;
      if (!store.canSyncExams) {
        await _signIn(store);
        return;
      }
      final options =
          selection ?? _filtered?.options ?? const <String, String>{};
      if (store.isDefaultExamQuery(options)) {
        if (_filtered != null) setState(() => _filtered = null);
        await _syncSchoolExams(force: selection == null);
        return;
      }
      final account = store.examAccountRevision;
      final result = await store.queryService('exams', options: options);
      if (!mounted ||
          store.examAccountRevision != account ||
          !store.hasLocalAccess)
        return;
      final rows = result['rows'];
      final parsed = readScheduledExams(rows);
      if (rows is! List || rows.isNotEmpty && parsed.isEmpty) {
        throw const FormatException();
      }
      setState(() => _filtered = (options: options, rows: parsed));
    } on Exception {
      if (!mounted) return;
      if (store != null && !store.canSyncExams) {
        if (store.loggedIn) await _signIn(store);
      } else {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('考试查询失败，请重试')));
      }
    } finally {
      if (mounted) setState(() => _querying = false);
    }
  }

  Widget _filters(List<ExamFilter> filters, bool busy) {
    final current =
        _filtered?.options ??
        {for (final filter in filters) filter.key: filter.value};
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final filter in filters)
          PopupMenuButton<String>(
            key: ValueKey('exam-filter-${filter.key}'),
            tooltip: filter.label,
            initialValue: current[filter.key],
            enabled: !busy,
            position: PopupMenuPosition.under,
            onSelected: (value) {
              if (value != current[filter.key]) {
                _query(selection: {...current, filter.key: value});
              }
            },
            itemBuilder: (_) => [
              for (final item in filter.options.entries)
                PopupMenuItem(value: item.key, child: Text(item.value)),
            ],
            child: Chip(
              label: Text(
                filter.options[current[filter.key]] ?? filter.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              avatar: const Icon(Icons.expand_more_rounded, size: 18),
              side: BorderSide.none,
              backgroundColor: Theme.of(context)
                  .colorScheme
                  .surfaceContainerHigh,
            ),
          ),
      ],
    );
  }

  Future<void> _signIn(ExamQuerySource store) async {
    if (await requestAcademicLogin(context, store, localOnly: true) &&
        mounted) {
      await store.ensureExamSchedule();
    }
  }

  Widget _summary(int manual, int scheduled, int pending, AreaColors tones) {
    final store = widget.store;
    final complete =
        store == null || store.hasLocalAccess && store.examSchedule != null;
    final total = scheduled + manual;
    final waiting =
        store?.syncingExams == true &&
        (!complete || total == 0 && pending == 0);
    final confirmedEmpty =
        complete &&
        total == 0 &&
        pending == 0 &&
        !waiting &&
        store?.examFailed != true;
    final label = [
      if (complete && total > 0 || confirmedEmpty) '$total 门待考',
      if (pending > 0) '$pending 门时间待确认',
      if (!complete && manual > 0) '手动添加 $manual 门待考',
    ];
    final type = Theme.of(context).textTheme;
    final date = MaterialLocalizations.of(context).formatFullDate(_now);
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, part) in label.indexed)
          ExamSingleLine(
            ArchiveText(
              part,
              style: i == 0
                  ? type.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: tones.emphasis,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    )
                  : type.bodyMedium?.copyWith(color: tones.muted),
            ),
          ),
        if (store != null && store.initialized)
          if (!store.canSyncExams)
            TextButton.icon(
              onPressed: () => _signIn(store),
              icon: const Icon(Icons.login_rounded),
              label: BalancedText(
                store.needsVerification ? '继续验证并同步' : '登录同步教务考试',
              ),
            )
          else if (waiting)
            SchoolOperationStatus.examSync(
              store.foundation,
              store.examSyncStartedAt,
            )
          else if (!store.syncingExams && (store.examFailed || !complete))
            TextButton.icon(
              onPressed: _querying ? null : () => _query(),
              icon: const Icon(Icons.refresh_rounded),
              label: BalancedText(store.examFailed ? '重试同步教务考试' : '同步教务考试'),
            ),
      ],
    );
    final today = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        ArchiveText(
          '${_now.month}月${_now.day}日',
          style: type.titleMedium?.copyWith(
            color: tones.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
        ArchiveText(
          '星期${'一二三四五六日'[_now.weekday - 1]}',
          style: type.bodySmall?.copyWith(color: tones.muted),
        ),
      ],
    );
    return BlogPanel(
      LayoutBuilder(
        builder: (context, bounds) {
          final narrow =
              bounds.maxWidth < MediaQuery.textScalerOf(context).scale(215);
          if (narrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                info,
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: ExamSingleLine(
                    ArchiveText(
                      date,
                      textAlign: TextAlign.end,
                      style: type.bodySmall?.copyWith(color: tones.muted),
                    ),
                  ),
                ),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: info),
              const SizedBox(width: 12),
              Semantics(label: date, excludeSemantics: true, child: today),
            ],
          );
        },
      ),
      quiet: true,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      zone: ColorZone.countdown,
    );
  }

  Future<void> _load() async {
    setState(() => _loadFailed = false);
    try {
      final exams = await readCountdowns();
      if (!mounted) return;
      setState(() => _exams = exams);
    } on Object {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _save(List<PersonalExam> exams) async {
    setState(() => _saving = true);
    try {
      await saveCountdowns(exams);
      if (mounted) setState(() => _exams = exams);
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('保存失败，请重试')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _edit({PersonalExam? original}) async {
    final changed = await showDialog<PersonalExam>(
      context: context,
      builder: (_) => ReminderEditor(
        editing: original != null,
        name: original?.name ?? '',
        note: original?.note ?? '',
        startsAt: original?.startsAt,
      ),
    );
    if (!mounted || changed == null) return;
    await _save([
      for (final exam in _exams!) identical(exam, original) ? changed : exam,
      if (original == null) changed,
    ]);
  }

  Future<void> _remove(PersonalExam exam) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除倒计时？'),
        content: Text(exam.name),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _save(_exams!.where((item) => !identical(item, exam)).toList());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final summary = context.design.resolve(
      ColorZone.countdown,
      colors,
      fill: WikiStyle.classic(context) ? colors.surface : colors.panel,
    );
    final store = widget.store;
    final school = store != null && store.hasLocalAccess
        ? _filtered?.rows ?? store.examSchedule ?? const <ScheduledExam>[]
        : const <ScheduledExam>[];
    final filters = store?.examFilters ?? const <ExamFilter>[];
    final busy = _querying || store?.syncingExams == true || _saving;
    final schoolUpcoming = upcomingExams(school, _now);
    final schoolUnscheduled = school.where((exam) => exam.startsAt == null);
    final schoolPast =
        school.where((exam) => exam.startsAt?.isBefore(_now) ?? false).toList()
          ..sort((a, b) => b.startsAt!.compareTo(a.startsAt!));
    final exams = (_exams ?? const <PersonalExam>[])
        .where(
          (manual) => !school.any(
            (exam) =>
                exam.name == manual.name &&
                exam.startsAt?.isAtSameMomentAs(manual.startsAt) == true,
          ),
        )
        .toList();
    final upcoming = exams.where((exam) => exam.startsAt.isAfter(_now)).toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    final past = exams.where((exam) => !exam.startsAt.isAfter(_now)).toList()
      ..sort((a, b) => b.startsAt.compareTo(a.startsAt));
    return Scaffold(
      appBar: AppBar(
        title: WikiPageTitle('考试倒计时', mark: widget.mark),
        actions: [
          IconButton(
            tooltip: '刷新考试',
            onPressed: busy ? null : () => _query(),
            icon: _querying
                ? const DelayedLoading(
                    placeholder: Icon(Icons.refresh),
                    child: SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton:
          _exams != null && (exams.isNotEmpty || school.isNotEmpty)
          ? FloatingActionButton(
              tooltip: '添加倒计时',
              onPressed: _saving ? null : _edit,
              child: const Icon(Icons.add_rounded),
            )
          : null,
      body: SafeArea(
        top: false,
        child: WikiPageWidth(
          maxWidth: WikiPageWidth.results(context),
          child:
              _exams == null &&
                  !_loadFailed &&
                  school.isEmpty &&
                  filters.isEmpty
              ? const Center(child: DelayedLoading(child: ExpressiveLoader()))
              : ArchiveBatch(
                  revision: (_exams, school),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                    children: [
                      _summary(
                        upcoming.length,
                        schoolUpcoming.length,
                        schoolUnscheduled.length,
                        summary,
                      ),
                      if (school.isNotEmpty || filters.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 10,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            ArchiveText(
                              '教务考试',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (filters.isNotEmpty) _filters(filters, busy),
                          ],
                        ),
                        if (school.isEmpty && !busy)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: ArchiveText('暂无考试安排'),
                          ),
                        ...WikiResultRows.group(context, [
                          for (final exam in [
                            ...schoolUpcoming,
                            ...schoolUnscheduled,
                          ])
                            SchoolExamRow(exam, now: _now),
                        ]),
                        if (schoolPast.isNotEmpty)
                          PastSchoolExams(
                            key: const ValueKey('past-exams'),
                            exams: schoolPast,
                            now: _now,
                          ),
                      ],
                      if (_loadFailed)
                        Padding(
                          padding: const EdgeInsets.only(top: 20),
                          child: Center(
                            child: OutlinedButton(
                              onPressed: _load,
                              child: const Text('重新读取倒计时'),
                            ),
                          ),
                        )
                      else if (_exams != null &&
                          exams.isEmpty &&
                          school.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 28),
                          child: Center(
                            child: FilledButton.icon(
                              onPressed: _saving ? null : _edit,
                              icon: const Icon(Icons.add_rounded),
                              label: const ArchiveText('添加倒计时'),
                            ),
                          ),
                        )
                      else if (exams.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        if (school.isNotEmpty || filters.isNotEmpty)
                          ArchiveText(
                            '手动添加',
                            style: theme.textTheme.titleMedium,
                          ),
                        Column(
                          children: WikiResultRows.group(context, [
                            for (final (index, exam) in [
                              ...upcoming,
                              ...past,
                            ].indexed)
                              ArchivePart.staggered(
                                index,
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: ReminderCard(
                                    exam,
                                    now: _now,
                                    onEdit: _saving
                                        ? null
                                        : () => _edit(original: exam),
                                    onRemove: _saving
                                        ? null
                                        : () => _remove(exam),
                                  ),
                                ),
                              ),
                          ]),
                        ),
                      ],
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
