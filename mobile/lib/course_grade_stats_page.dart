import 'responsive_layout.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import 'archive_motion.dart';
import 'academic.dart';
import 'blog_surface.dart' show WikiPageMark, WikiPageTitle;
import 'course_grade_stats_service.dart';
import 'course_grade_timeline.dart';
import 'geetest_verification.dart';

class CourseGradeStatsPage extends StatefulWidget {
  const CourseGradeStatsPage({
    required this.store,
    this.mark,
    this.service,
    this.verify = showGeeTestVerification,
    super.key,
  });

  final AcademicStore store;
  final WikiPageMark? mark;
  final CourseGradeStatsService? service;
  final Future<GeeTestProof?> Function(BuildContext, GeeTestChallenge) verify;

  @override
  State<CourseGradeStatsPage> createState() => _CourseGradeStatsPageState();
}

class _CourseGradeStatsPageState extends State<CourseGradeStatsPage>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 2, vsync: this)
    ..addListener(_syncTab);
  void _syncTab() => _selectTab(_tabs.index);
  List<Json>? _observedGrades;
  late int _observedRevision;
  final _keyword = TextEditingController();
  late final _service = widget.service ?? CourseGradeStatsService();
  late String _session;
  String get _activeSession =>
      widget.store.needsLogin ? '' : widget.store.token;
  bool _mine = false, _searching = false, _mineOpened = false;
  String _searchTerm = '', _personalStatsTerm = '', _scheduleTerm = '';
  String _searchError = '', _gradeError = '', _scheduleError = '';
  String _loadingMine = '';
  List<CourseGradeTarget>? _results;
  List<Json> _grades = const [];
  Json? _observedSchedule;
  final _schedules = <String, List<Json>>{};
  Object? _mineRequest;
  final _stats = <CourseGradeLookup, CourseGradeStats>{};
  CourseGradeLookup? _activeLookup;
  int _lookupVersion = 0;
  ({CourseGradeLookup lookup, String text})? _lookupError;

  @override
  void initState() {
    super.initState();
    _session = _activeSession;
    _observedGrades = widget.store.gradeCourses;
    _observedRevision = widget.store.scheduleRevision;
    _observedSchedule = widget.store.schedule;
    widget.store.addListener(_sessionChanged);
  }

  @override
  void dispose() {
    widget.store.removeListener(_sessionChanged);
    _tabs.dispose();
    _keyword.dispose();
    if (widget.service == null) _service.close();
    super.dispose();
  }

  void _sessionChanged() {
    final token = _activeSession;
    if (_session == token) {
      final store = widget.store;
      final schedule = store.schedule;
      final grades = store.gradeCourses;
      final changed = !identical(schedule, _observedSchedule);
      final cleared =
          store.scheduleRevision != _observedRevision ||
          (changed && schedule == null);
      if (!changed && !cleared && identical(grades, _observedGrades)) return;
      _observedSchedule = schedule;
      _observedGrades = grades;
      _observedRevision = store.scheduleRevision;
      if (!_mineOpened) return;
      setState(() {
        _grades = grades ?? const [];
        if (cleared) {
          // A clear also invalidates earlier term reads and their teacher links.
          _mineRequest = null;
          _schedules.clear();
          _scheduleTerm = _scheduleError = _loadingMine = '';
          _cancelLookup();
        } else if (changed && schedule != null) {
          final term = courseGradeScheduleTerm(schedule);
          if (schedule['lessons'] case final List lessons) {
            _schedules[term] = lessons.whereType<Json>().toList();
          }
        }
      });
      if (_mine && changed && !cleared && _mineRequest == null)
        unawaited(_readMine());
      return;
    }
    setState(() {
      _session = token;
      _observedGrades = widget.store.gradeCourses;
      _observedRevision = widget.store.scheduleRevision;
      _observedSchedule = widget.store.schedule;
      _mineRequest = null;
      _mineOpened = false;
      _grades = const [];
      _schedules.clear();
      _scheduleTerm = '';
      _personalStatsTerm = '';
      _gradeError = _scheduleError = _loadingMine = '';
      if (_mine) _cancelLookup();
    });
    if (_mine && !widget.store.needsLogin) unawaited(_readMine());
  }

  void _selectTab(int index) {
    final mine = index == 1;
    if (_mine == mine) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _mine = mine;
      _cancelLookup();
    });
    if (_mine) {
      if (widget.store.needsLogin && widget.store.localAvailable) {
        unawaited(requestAcademicLogin(context, widget.store));
      } else {
        unawaited(_readMine());
      }
    }
  }

  String _message(Object error, String fallback) =>
      error is FormatException && error.message.isNotEmpty
      ? error.message
      : fallback;

  Future<void> _search() async {
    final keyword = _keyword.text.trim();
    if (keyword.isEmpty || _searching) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _cancelLookup();
      _searching = true;
      _searchError = '';
      _results = null;
    });
    try {
      final matches = await _service.directory(keyword);
      if (mounted) setState(() => _results = matches);
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _searchError = _message(error, '暂时无法查询课程，请稍后重试。'));
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _readMine() async {
    final store = widget.store;
    if (store.needsLogin || _mineRequest != null) return;
    final request = Object();
    bool current() => mounted && identical(_mineRequest, request);
    setState(() {
      _mineOpened = true;
      _mineRequest = request;
      _loadingMine = '正在读取教务成绩…';
      _gradeError = _scheduleError = '';
    });

    try {
      try {
        final grades =
            store.gradeCourses ??
            ((await store.academicResult('grades'))['courses'] as List)
                .whereType<Json>()
                .toList();
        if (!current()) return;
        setState(() => _grades = grades);
      } on Exception catch (error) {
        if (!current()) return;
        setState(() => _gradeError = _message(error, '暂时无法读取教务成绩。'));
        if (error is AcademicApiException && error.status == 401) return;
      }

      setState(() => _loadingMine = '正在读取本学期课表…');
      final cached = store.schedule;
      final schedule =
          cached != null &&
              (_grades.isEmpty || courseGradeScheduleTerms(cached).isNotEmpty)
          ? cached
          : await store.academicResult('schedule');
      if (!current()) return;
      final term = courseGradeScheduleTerm(schedule);
      final schoolTerms = courseGradeScheduleTerms(schedule);
      setState(() {
        _schedules[term] = (schedule['lessons'] as List)
            .whereType<Json>()
            .toList();
      });
      final transcriptTerms =
          _grades
              .map((grade) => courseGradeTerm(grade['term']))
              .where((value) => value.isNotEmpty)
              .toList()
            ..sort();
      if (transcriptTerms.isEmpty || term.isEmpty) return;
      final history =
          schoolTerms
              .where(
                (value) =>
                    value.compareTo(term) < 0 &&
                    value.compareTo(transcriptTerms.first) >= 0,
              )
              .toList()
            ..sort((a, b) => b.compareTo(a));

      final failedTerms = <String>[];
      for (final past in history) {
        if (_schedules.containsKey(past)) continue;
        setState(() => _loadingMine = '正在读取往年课表…');
        try {
          final lessonData = await store.academicResult(
            'schedule',
            scheduleTerm: past,
          );
          if (!current()) return;
          setState(() {
            _schedules[past] = (lessonData['lessons'] as List)
                .whereType<Json>()
                .toList();
          });
        } on Exception catch (error) {
          if (!current()) return;
          if (error is AcademicApiException &&
              ({401, 429}.contains(error.status) ||
                  {
                    'network_timeout',
                    'cancelled',
                    'interactive_login_required',
                    'identity_expired',
                  }.contains(error.code))) {
            rethrow;
          }
          failedTerms.add(past);
        }
      }
      if (failedTerms.isNotEmpty) {
        setState(() => _scheduleError = '${failedTerms.join('、')} 课表暂未读到。');
      }
    } on Exception catch (error) {
      if (current())
        setState(() => _scheduleError = _message(error, '暂时无法读取教务课表。'));
    } finally {
      if (current()) {
        setState(() {
          _mineRequest = null;
          _loadingMine = '';
        });
      }
    }
  }

  void _cancelLookup() {
    _lookupVersion++;
    _activeLookup = null;
    _lookupError = null;
  }

  void _selectStatsTerm(String term) => setState(() {
    if (_mine) {
      _personalStatsTerm = term;
    } else {
      _searchTerm = term;
    }
    _cancelLookup();
  });

  Future<void> _lookup(CourseGradeLookup lookup) async {
    if (_activeLookup != null) return;
    final version = ++_lookupVersion;
    bool current() => mounted && version == _lookupVersion;
    setState(() {
      _activeLookup = lookup;
      _lookupError = null;
    });
    try {
      final challenge = await _service.challenge(lookup);
      if (!current()) return;
      final proof = await widget.verify(context, challenge.verification);
      if (proof == null || !current()) return;
      final stats = await _service.query(challenge.id, proof);
      if (current()) setState(() => _stats[lookup] = stats);
    } on Exception catch (error) {
      if (current()) {
        setState(
          () => _lookupError = (
            lookup: lookup,
            text: _message(error, '暂时无法查询成绩统计，请稍后重试。'),
          ),
        );
      }
    } finally {
      if (current()) setState(() => _activeLookup = null);
    }
  }

  List<String> _statsTerms(Iterable<String> personalTerms) {
    final today = chinaDay();
    final start = today.year - (today.month < 9 ? 1 : 0);
    final terms = {
      for (var year = start; year > start - 12; year--)
        for (final semester in [1, 2]) '$year-${year + 1}-$semester',
      ...personalTerms.where((term) => term.isNotEmpty),
    }.toList()..sort((a, b) => b.compareTo(a));
    return terms;
  }

  Widget _searchForm(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final input = TextField(
      controller: _keyword,
      maxLength: 511,
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => _search(),
      decoration: InputDecoration(
        hintText: '输入教师姓名或课程名',
        prefixIcon: const Icon(Icons.search, size: 18),
        prefixIconConstraints: const BoxConstraints(minWidth: 36),
        counterText: '',
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
      ),
    );
    final button = ValueListenableBuilder(
      valueListenable: _keyword,
      builder: (context, value, _) => FilledButton(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
        onPressed: !_searching && value.text.trim().isNotEmpty ? _search : null,
        child: _searching
            ? const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  semanticsLabel: '正在查找课程',
                ),
              )
            : const ArchiveText('查找课程'),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, bounds) {
            if (bounds.maxWidth < 270 ||
                MediaQuery.textScalerOf(context).scale(14) > 21) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  input,
                  Align(alignment: Alignment.centerRight, child: button),
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: input),
                const SizedBox(width: 10),
                button,
              ],
            );
          },
        ),
        const SizedBox(height: 6),
        ArchiveText(
          '用空格分隔教师姓名和课程名，顺序不限。',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: colors.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _termFilter({
    required String label,
    required String value,
    required String defaultLabel,
    required Iterable<String> terms,
    required ValueChanged<String> onChanged,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        ArchiveText(label),
        const SizedBox(width: 8),
        Flexible(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              border: Border.all(color: colors.outlineVariant),
              borderRadius: BorderRadius.circular(6),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                key: ValueKey(label),
                value: value,
                isExpanded: true,
                style: Theme.of(context).textTheme.bodyMedium,
                items: [
                  DropdownMenuItem(value: '', child: ArchiveText(defaultLabel)),
                  for (final term in terms)
                    DropdownMenuItem(
                      value: term,
                      child: ArchiveText(
                        term.isEmpty ? '学期未标注' : courseGradeTermLabel(term),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (term) {
                  if (term != null && term != value) onChanged(term);
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _notice(String text, {bool error = false}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Semantics(
        liveRegion: true,
        child: ArchiveText(
          text,
          style: theme.textTheme.bodySmall?.copyWith(
            color: error
                ? theme.colorScheme.error
                : theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _filters(
    bool personal,
    Map<String, List<CourseGradeRow>> timeline,
  ) => WikiSections(
    compactGap: 10,
    first: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!personal) ...[
          _searchForm(context),
          if (_searchError.isNotEmpty) _notice(_searchError, error: true),
          if (_results?.isEmpty == true) _notice('没有查到匹配的课程。'),
        ] else if (widget.store.needsLogin) ...[
          _notice('登录后可按我的课表和成绩查统计。'),
          FilledButton(
            onPressed: () => requestAcademicLogin(context, widget.store),
            child: const ArchiveText('学校统一认证'),
          ),
        ] else ...[
          if (timeline.isNotEmpty)
            _termFilter(
              label: '课表学期',
              value: timeline.containsKey(_scheduleTerm) ? _scheduleTerm : '',
              defaultLabel: '全部学期',
              terms: timeline.keys.where((term) => term.isNotEmpty),
              onChanged: (term) => setState(() {
                _scheduleTerm = term;
                _cancelLookup();
              }),
            ),
          if (_loadingMine.isNotEmpty) _notice(_loadingMine),
          if (_gradeError.isNotEmpty) _notice(_gradeError, error: true),
          if (_scheduleError.isNotEmpty) _notice(_scheduleError, error: true),
          if (_mineOpened &&
              _mineRequest == null &&
              timeline.isEmpty &&
              _gradeError.isEmpty &&
              _scheduleError.isEmpty)
            _notice('没有查到课程或成绩记录。'),
        ],
      ],
    ),
    second: (personal ? timeline.isNotEmpty : _results?.isNotEmpty == true)
        ? _termFilter(
            label: '统计学期',
            value: personal ? _personalStatsTerm : _searchTerm,
            defaultLabel: '历年汇总',
            terms: _statsTerms({
              ...timeline.keys,
              personal ? _personalStatsTerm : _searchTerm,
            }),
            onChanged: _selectStatsTerm,
          )
        : null,
  );

  Widget _row(CourseGradeRow row, String term, {bool personal = false}) {
    final course = row.target;
    final lookup = course == null ? null : (course: course, term: term);
    final stats = _stats[lookup];
    return _CourseGradeCard(
      row: row,
      stats: stats,
      personal: personal,
      loading: lookup != null && _activeLookup == lookup,
      error: _lookupError?.lookup == lookup ? _lookupError?.text : null,
      onLookup: lookup != null && _activeLookup == null && stats == null
          ? () => _lookup(lookup)
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: WikiPageTitle('课程成绩统计', mark: widget.mark)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: WikiPageWidth.results(context, compact: 680),
            ),
            child: Column(
              children: [
                TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  dividerColor: colors.outlineVariant,
                  indicatorSize: TabBarIndicatorSize.tab,
                  controller: _tabs,
                  tabs: const [
                    Tab(text: '搜索课程'),
                    Tab(text: '我的课程'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabs,
                    children: [_page(false), _page(true)],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _page(bool personal) {
    final colors = Theme.of(context).colorScheme;
    final results = _results;
    final timeline = personal
        ? courseGradeTimeline(_grades, _schedules)
        : const <String, List<CourseGradeRow>>{};
    return ArchiveBatch(
      active: _mine == personal,
      revision: personal
          ? (_grades, _scheduleTerm, _personalStatsTerm, _schedules.length)
          : (results, _searchTerm),
      child: CustomScrollView(
        key: PageStorageKey(personal ? 'personalCourses' : 'courseSearch'),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            sliver: SliverToBoxAdapter(child: _filters(personal, timeline)),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            sliver: SliverMainAxisGroup(
              slivers: [
                if (!personal && results != null)
                  WikiResultRows(context, results.length).sliver(
                    (context, index) => _row(
                      CourseGradeRow(
                        results[index].courseName,
                        results[index].teacherName,
                      ),
                      _searchTerm,
                    ),
                  ),
                if (personal)
                  for (final MapEntry(:key, :value) in timeline.entries)
                    if (_scheduleTerm.isEmpty ||
                        !timeline.containsKey(_scheduleTerm) ||
                        _scheduleTerm == key) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 8, bottom: 6),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              child: Semantics(
                                header: true,
                                child: ArchiveText(
                                  key.isEmpty
                                      ? '学期未标注'
                                      : courseGradeTermLabel(key),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      WikiResultRows(context, value.length).sliver(
                        (context, index) => _row(
                          value[index],
                          _personalStatsTerm,
                          personal: true,
                        ),
                      ),
                    ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CourseGradeCard extends StatelessWidget {
  const _CourseGradeCard({
    required this.row,
    required this.stats,
    required this.personal,
    required this.loading,
    required this.error,
    required this.onLookup,
  });

  final CourseGradeRow row;
  final CourseGradeStats? stats;
  final bool personal, loading;
  final String? error;
  final VoidCallback? onLookup;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final scoreStyle = theme.textTheme.bodyMedium?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    Widget metric(String label, Widget value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ArchiveText(label, style: muted),
        const SizedBox(height: 2),
        value,
      ],
    );

    Widget number(String label, double? value, {bool rate = false}) {
      final text = value == null
          ? '--'
          : rate
          ? '${(value * 100).toStringAsFixed(1)}%'
          : value.toStringAsFixed(2);
      return metric(
        label,
        ArchiveText(text, style: value == null ? muted : scoreStyle),
      );
    }

    Widget scores() => metric(
      '我的成绩',
      row.scores.isEmpty
          ? ArchiveText('--', style: muted)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final grade in row.scores)
                  Wrap(
                    spacing: 4,
                    children: [
                      ArchiveText(
                        grade.score,
                        style: grade.score == '--'
                            ? muted
                            : scoreStyle?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      if (grade.attempt.isNotEmpty)
                        ArchiveText(grade.attempt, style: muted),
                    ],
                  ),
              ],
            ),
    );

    Widget columns(List<Widget> children) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [for (final child in children) Expanded(child: child)],
    );

    final mean = number('平均分', stats?.mean);
    final median = number('中位数', stats?.median);
    final pass = number('及格率', stats?.passRate, rate: true);
    final full = number('满绩率', stats?.fullGpaRate, rate: true);
    final status = switch (stats?.status) {
      CourseGradeStatus.insufficient => '样本不足',
      CourseGradeStatus.missing => '暂无数据',
      _ => '',
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      decoration: BoxDecoration(
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ArchiveText(
                        row.courseName,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (row.teacherName.isNotEmpty)
                        ArchiveText(row.teacherName, style: muted),
                      if (row.group.isNotEmpty)
                        ArchiveText('分组 ${row.group}', style: muted),
                    ],
                  ),
                ),
              ),
              if (status.isNotEmpty) ArchiveText(status, style: muted),
              if (row.teacherName.isNotEmpty && stats == null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: OutlinedButton(
                    onPressed: onLookup,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(52, 34),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    child: loading
                        ? const SizedBox.square(
                            dimension: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              semanticsLabel: '正在查询',
                            ),
                          )
                        : const ArchiveText('查询'),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          if (personal) ...[
            columns([scores(), mean, median]),
            const SizedBox(height: 6),
            columns([pass, full, const SizedBox.shrink()]),
          ] else
            columns([mean, median, pass, full]),
          if (error case final text?)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Semantics(
                liveRegion: true,
                child: ArchiveText(
                  text,
                  style: muted?.copyWith(color: colors.error),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
