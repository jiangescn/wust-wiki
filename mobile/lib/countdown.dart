import 'responsive_layout.dart';
import 'balanced_text.dart';
import 'wiki_style.dart';
import 'wiki_motion.dart';

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'academic.dart' show AcademicStore, platform, requestAcademicLogin;
import 'school_operation_status.dart';
import 'archive_motion.dart';
import 'blog_surface.dart';
import 'expressive.dart';
import 'delayed_loading.dart';
import 'exam_schedule.dart';

class _Exam {
  const _Exam(this.name, this.startsAt, this.note);

  factory _Exam.fromJson(Map<String, dynamic> json) => _Exam(
    json['name'] as String,
    DateTime.fromMillisecondsSinceEpoch(json['startsAt'] as int),
    json['note'] as String,
  );

  final String name, note;
  final DateTime startsAt;

  Map<String, dynamic> toJson() => {
    'name': name,
    'startsAt': startsAt.millisecondsSinceEpoch,
    'note': note,
  };
}

Future<List<_Exam>> _readCountdowns() async {
  final raw = await platform.invokeMethod<String>('loadCountdowns');
  final records = jsonDecode(raw ?? '[]') as List<dynamic>;
  return records
      .map((item) => _Exam.fromJson(item as Map<String, dynamic>))
      .toList();
}

Future<List<ScheduledExam>> readHomeCountdowns() async => [
  for (final exam in await _readCountdowns())
    ScheduledExam.personal(exam.name, exam.startsAt, exam.note),
];

class CountdownPage extends StatefulWidget {
  const CountdownPage({this.mark, this.store, super.key});

  final WikiPageMark? mark;
  final AcademicStore? store;

  @override
  State<CountdownPage> createState() => _CountdownPageState();
}

class _CountdownPageState extends State<CountdownPage> {
  List<_Exam>? _exams;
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

  Future<void> _signIn(AcademicStore store) async {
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
          _OneLine(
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
                  child: _OneLine(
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
      final exams = await _readCountdowns();
      if (!mounted) return;
      setState(() => _exams = exams);
    } on Object {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _save(List<_Exam> exams) async {
    setState(() => _saving = true);
    try {
      await platform.invokeMethod<void>('saveCountdowns', jsonEncode(exams));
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

  Future<void> _edit({_Exam? original}) async {
    final changed = await showDialog<_Exam>(
      context: context,
      builder: (_) => _ExamEditor(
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

  Future<void> _remove(_Exam exam) async {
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
    final exams = (_exams ?? const <_Exam>[])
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
                          _PastSchoolExams(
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
                                  child: _CountdownCard(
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

// Let whole labels move to the next row before shrinking a single label.
class _OneLine extends StatelessWidget {
  const _OneLine(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: child,
  );
}

class _PastSchoolExams extends StatefulWidget {
  const _PastSchoolExams({super.key, required this.exams, required this.now});
  final List<ScheduledExam> exams;
  final DateTime now;
  @override
  State<_PastSchoolExams> createState() => _PastSchoolExamsState();
}

class _PastSchoolExamsState extends State<_PastSchoolExams> {
  final _expanded = ValueNotifier<bool?>(null);

  @override
  void dispose() {
    _expanded.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(context.design.corner(18));
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: ValueListenableBuilder(
        valueListenable: _expanded,
        child: Column(
          children: WikiResultRows.group(context, [
            for (final exam in widget.exams)
              SchoolExamRow(exam, now: widget.now),
          ]),
        ),
        builder: (context, expanded, rows) {
          final open = expanded == true;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                expanded: open,
                button: true,
                child: Material(
                  type: MaterialType.transparency,
                  borderRadius: radius,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    borderRadius: radius,
                    onTap: () => _expanded.value = !open,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _OneLine(
                                ArchiveText(
                                  '已开考 ${widget.exams.length} 门',
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            AnimatedRotation(
                              turns: open ? 0.5 : 0,
                              duration: WikiMotion.reduced(context)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 200),
                              curve: Curves.easeOutCubic,
                              child: const Icon(Icons.expand_more_rounded),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              WikiSwap(
                showSecond: open,
                keepSecond: expanded != null,
                first: const SizedBox.shrink(),
                second: rows!,
              ),
            ],
          );
        },
      ),
    );
  }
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
                        _OneLine(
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
                _OneLine(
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
      _ when exam.isPersonal => _clockTime(context, date),
      _ => _clock.firstMatch(exam.time)?.group(1) ?? exam.time,
    };
    final schedule = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (date != null)
          _OneLine(
            ArchiveText(
              '${date.year}年${date.month}月${date.day}日',
              textAlign: TextAlign.end,
              style: type.bodySmall?.copyWith(color: tones.muted),
            ),
          ),
        _OneLine(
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
        if (badge != null) ...[_OneLine(badge), const SizedBox(height: 5)],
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

String _clockTime(BuildContext context, DateTime value) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(value),
      alwaysUse24HourFormat: true,
    );

String _formatTime(BuildContext context, DateTime value) =>
    '${MaterialLocalizations.of(context).formatCompactDate(value)}  ${_clockTime(context, value)}';

class _CountdownCard extends StatelessWidget {
  const _CountdownCard(
    this.exam, {
    required this.now,
    this.onEdit,
    this.onRemove,
  });

  final _Exam exam;
  final DateTime now;
  final VoidCallback? onEdit, onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tones = context.design.resolve(
      ColorZone.countdown,
      colors,
      fill: WikiStyle.classic(context) ? colors.surface : colors.panel,
    );
    return BlogPanel(
      InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: ExamDetails(
            exam: ScheduledExam.personal(exam.name, exam.startsAt, exam.note),
            now: now,
            tones: tones,
            menu: PopupMenuButton<String>(
              popUpAnimationStyle: WikiMotion.menuStyle(context),
              tooltip: '倒计时选项',
              iconColor: tones.muted,
              enabled: onEdit != null,
              onSelected: (choice) =>
                  choice == 'edit' ? onEdit?.call() : onRemove?.call(),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: ArchiveText('编辑')),
                PopupMenuItem(value: 'remove', child: ArchiveText('删除')),
              ],
            ),
          ),
        ),
      ),
      zone: ColorZone.countdown,
      quiet: true,
      padding: EdgeInsets.zero,
    );
  }
}

class _ExamEditor extends StatefulWidget {
  const _ExamEditor({
    required this.editing,
    required this.name,
    required this.note,
    this.startsAt,
  });

  final bool editing;
  final String name, note;
  final DateTime? startsAt;

  @override
  State<_ExamEditor> createState() => _ExamEditorState();
}

class _ExamEditorState extends State<_ExamEditor> {
  final _form = GlobalKey<FormState>();
  late String _name = widget.name, _note = widget.note;
  late DateTime? _startsAt = widget.startsAt;
  bool _missingTime = false;

  Future<void> _pickTime() async {
    FocusScope.of(context).unfocus();
    final value = _startsAt ?? DateTime.now().add(const Duration(days: 1));
    final day = await showDatePicker(
      context: context,
      initialDate: value,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(value),
    );
    if (time == null || !mounted) return;
    setState(() {
      _startsAt = DateTime(
        day.year,
        day.month,
        day.day,
        time.hour,
        time.minute,
      );
      _missingTime = false;
    });
  }

  void _submit() {
    final valid = _form.currentState!.validate();
    final time = _startsAt;
    if (time == null) setState(() => _missingTime = true);
    if (valid && time != null)
      Navigator.pop(context, _Exam(_name.trim(), time, _note.trim()));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: ArchiveText(widget.editing ? '编辑倒计时' : '添加倒计时'),
    content: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            initialValue: _name,
            decoration: const InputDecoration(labelText: '考试科目'),
            textInputAction: TextInputAction.next,
            maxLength: 60,
            onChanged: (value) => _name = value,
            validator: (value) =>
                value == null || value.trim().isEmpty ? '输入考试科目' : null,
          ),
          OutlinedButton.icon(
            onPressed: _pickTime,
            icon: const Icon(Icons.event_outlined),
            label: ArchiveText(
              _startsAt == null ? '选择考试时间' : _formatTime(context, _startsAt!),
            ),
          ),
          if (_missingTime)
            ArchiveText(
              '选择考试时间后再保存',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 12),
          TextFormField(
            initialValue: _note,
            decoration: const InputDecoration(labelText: '地点或备注'),
            maxLength: 160,
            maxLines: 2,
            onChanged: (value) => _note = value,
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const ArchiveText('取消'),
      ),
      FilledButton(onPressed: _submit, child: const ArchiveText('保存')),
    ],
  );
}
