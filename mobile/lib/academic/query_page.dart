import 'package:flutter/material.dart';

import '../blog_surface.dart';
import '../foundation/api.dart';
import '../foundation/progress.dart';
import '../grade_results.dart';
import '../grade_selection.dart';
import '../grade_statistics_page.dart';
import '../responsive_layout.dart';
import '../school_operation_status.dart';
import '../wiki_page.dart';
import 'lesson_source.dart';
import 'login.dart';
import 'models.dart';
import 'query_status.dart';

class AcademicQuery extends StatelessWidget {
  final GradesSource store;
  final String resource;
  final VoidCallback? onClose;
  final WidgetBuilder? manualGpa;
  final WikiPageMark? mark;
  const AcademicQuery(
    this.store,
    this.resource, {
    this.onClose,
    this.manualGpa,
    this.mark,
    super.key,
  });
  @override
  Widget build(BuildContext context) => resource == 'login'
      ? AcademicLoginPage(store, mark: mark, onClose: onClose)
      : _AcademicResultsPage(
          store,
          resource,
          mark: mark,
          onClose: onClose,
          manualGpa: manualGpa,
        );
}

class _AcademicResultsPage extends StatefulWidget {
  final GradesSource store;
  final String resource;
  final VoidCallback? onClose;
  final WidgetBuilder? manualGpa;
  final WikiPageMark? mark;
  const _AcademicResultsPage(
    this.store,
    this.resource, {
    this.onClose,
    this.manualGpa,
    this.mark,
  });
  @override
  State<_AcademicResultsPage> createState() => _QueryState();
}

class _QueryState extends State<_AcademicResultsPage> {
  int run = 0;
  String message = '';
  bool failed = false;
  bool loginRequired = false, promptedForLogin = false;
  FoundationProgress? waiting;
  List<Json>? grades;
  int? _gradeAccount;

  void _onAccountChanged() {
    if (_gradeAccount == null || _gradeAccount == store.accountRevision) return;
    ++run;
    setState(() {
      _gradeAccount = null;
      grades = null;
      waiting = null;
      loginRequired = store.needsLogin;
      failed = !loginRequired;
      message = loginRequired ? '登录学校账号后查看课程成绩。' : '学校账号已切换，请重新查询。';
    });
  }

  GradesSource get store => widget.store;

  void openManualGpa() => Navigator.of(context).push(
    WikiRoute(
      widget.manualGpa!(context),
      MediaQuery.disableAnimationsOf(context),
    ),
  );

  @override
  void initState() {
    super.initState();
    store.addListener(_onAccountChanged);
    begin();
  }

  Future<void> begin() async {
    final n = ++run;
    setState(() {
      message = '正在连接学校教务服务…';
      failed = false;
      loginRequired = false;
      waiting = null;
      waiting = academicPhase(waiting, '正在恢复会话');
    });
    try {
      await store.init();
      if (!mounted || run != n) return;
      if (store.canRecoverLocal) {
        await store.recoverSavedLogin();
        if (!mounted || run != n) return;
      }
      if (!store.needsLogin) {
        await query(n);
        return;
      }
      setState(() {
        waiting = null;
        loginRequired = true;
        message = widget.resource == 'gpa' ? '登录后可使用已有成绩' : '登录学校账号后查看课程成绩。';
      });
    } catch (e) {
      error(n, e);
      if (!mounted ||
          n != run ||
          promptedForLogin ||
          !loginRequired ||
          !store.localAvailable ||
          widget.resource == 'gpa' ||
          !store.needsLogin)
        return;
      promptedForLogin = true;
      if (await requestAcademicLogin(context, store) && mounted && n == run) {
        await begin();
      }
    }
  }

  void error(int n, Object e) {
    if (!mounted || n != run) return;
    setState(() {
      failed = true;
      waiting = null;
      final code = e is AcademicApiException ? e.code : null;
      loginRequired =
          SchoolResources.loginIssues.contains(code) ||
          e is AcademicApiException && e.status == 401 ||
          store.loginIssue != null;
      message = academicFailureMessage(e);
    });
  }

  Future<void> query(int n, {bool refresh = false}) async {
    final resource = widget.resource == 'gpa' ? 'grades' : widget.resource;
    final cached = store.gradeCourses;
    if (resource == 'grades' && cached != null && !refresh) {
      setState(() {
        _gradeAccount = store.accountRevision;
        grades = cached;
        message = '';
        waiting = null;
      });
      return;
    }
    setState(
      () => waiting = academicPhase(
        waiting,
        '正在查询${schoolResourceLabel(resource)}',
        resource: resource,
      ),
    );
    final data = await store.academicResult(resource);
    if (!mounted || n != run) return;
    if (widget.resource == 'schedule') {
      Navigator.pop(context);
    } else {
      setState(() {
        _gradeAccount = store.accountRevision;
        grades = (data['courses'] as List).cast<Json>();
        message = '';
        waiting = null;
      });
    }
  }

  @override
  void dispose() {
    run++;
    store.removeListener(_onAccountChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entries = grades;
    if (entries != null && widget.resource == 'gpa') {
      return GradeSelection(
        entries,
        mark: widget.mark,
        onManual: widget.manualGpa == null ? null : openManualGpa,
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: WikiPageTitle(
          widget.resource == 'schedule'
              ? '同步课表'
              : widget.resource == 'gpa'
              ? '绩点计算'
              : '成绩查询',
          mark: widget.mark,
        ),
        leading: widget.onClose != null
            ? BackButton(onPressed: widget.onClose)
            : null,
        actions: [
          if (entries != null && widget.resource == 'grades') ...[
            IconButton(
              tooltip: '图表统计',
              icon: const Icon(Icons.bar_chart_rounded),
              onPressed: () {
                FocusScope.of(context).unfocus();
                final revision = _gradeAccount;
                final source = store;
                Navigator.of(context).push(
                  WikiRoute(
                    ListenableBuilder(
                      listenable: source,
                      child: GradeStatisticsPage(entries),
                      builder: (context, chart) =>
                          source.accountRevision == revision
                          ? chart!
                          : Scaffold(
                              appBar: AppBar(title: const Text('图表统计')),
                              body: const Center(
                                child: Text('学校账号已切换，请返回重新查询。'),
                              ),
                            ),
                    ),
                    MediaQuery.disableAnimationsOf(context),
                  ),
                );
              },
            ),
            IconButton(
              tooltip: '刷新成绩',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: waiting == null
                  ? () async {
                      final n = run;
                      try {
                        await query(n, refresh: true);
                      } on Exception {
                        if (!mounted || n != run) return;
                        setState(() => waiting = null);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('成绩刷新失败，请重试')),
                        );
                      }
                    }
                  : null,
            ),
          ],
        ],
      ),
      bottomNavigationBar: widget.manualGpa == null
          ? null
          : ManualGpaFooter(onPressed: openManualGpa),
      body: SafeArea(
        child: WikiPageWidth(
          maxWidth: entries == null
              ? WikiPageWidth.form
              : WikiPageWidth.results(context),
          child: entries == null
              ? ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    SchoolOperationStatus(
                      store.foundation,
                      fallback: waiting,
                      resources: waiting == null ? const {} : null,
                      reserveSpace:
                          widget.resource == 'grades' ||
                          widget.resource == 'gpa',
                    ),
                    if (waiting == null && message.isNotEmpty)
                      academicMessage(message, Icons.school_outlined),
                    if (loginRequired)
                      FilledButton(
                        onPressed: () async {
                          if (await requestAcademicLogin(context, store) &&
                              mounted) {
                            await begin();
                          }
                        },
                        child: Text(failed ? '更新学校账号' : '学校统一认证'),
                      )
                    else if (failed)
                      TextButton(onPressed: begin, child: const Text('重新查询')),
                  ],
                )
              : Column(
                  children: [
                    if (waiting != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: SchoolOperationStatus(
                          store.foundation,
                          fallback: waiting,
                          resources: waiting == null ? const {} : null,
                        ),
                      ),
                    Expanded(
                      child: GradeResults(
                        entries,
                        currentTerm: store.courseTerm,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
