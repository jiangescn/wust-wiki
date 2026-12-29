import 'dart:async';
import 'dart:convert' show base64Decode;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'academic/models.dart';
import 'academic/store.dart';
import 'archive_motion.dart';
import 'blog_surface.dart';
import 'foundation/progress.dart';
import 'grade_results.dart';
import 'grade_selection.dart';
import 'grade_statistics_page.dart';
import 'local_academic.dart';
import 'responsive_layout.dart';
import 'school_operation_status.dart';
import 'wiki_page.dart';

// Preserve the public entry point for existing callers.
export 'academic/models.dart';
export 'academic/store.dart';
export 'foundation/schedule_ranges.dart' show rangeList;

/// Both timetable buttons resume a user-initiated sync once after sign-in.
/// The first query can discover an expired session even with a saved account.
Future<void> syncAcademicSchedule(
  BuildContext context,
  AcademicStore store,
) async {
  final previous = store.schedule;
  final revision = store.scheduleRevision;
  if (!store.needsLogin) {
    try {
      await store.academicResult('schedule');
      return;
    } on AcademicApiException catch (error) {
      if (error.code == 'cancelled') return;
      if (!store.needsLogin || !store.localAvailable) rethrow;
    }
  }
  if (!context.mounted ||
      !await requestAcademicLogin(context, store) ||
      !context.mounted ||
      revision != store.scheduleRevision) {
    return;
  }
  // Login may already have filled the timetable. Avoid a second fetch, and
  // allow an explicit sync following an intentional cache clear.
  if (store.schedule == null || identical(previous, store.schedule)) {
    await store.academicResult('schedule');
  }
}

// Navigation state lives with the UI. All entry points for one store share
// the same login route and re-evaluate their own access level on return.
final _loginRoutes = Expando<Future<bool>>();

/// Opens login above the caller so back and successful sign-in resume the task.
Future<bool> requestAcademicLogin(
  BuildContext context,
  AcademicStore store, {
  bool localOnly = false,
}) {
  bool ready() => localOnly ? store.hasLocalAccess : !store.needsLogin;
  final existing = _loginRoutes[store];
  if (existing != null) return existing.then((_) => ready());
  late final Future<bool> task;
  task =
      (() async {
        await store.init();
        if (store.canRecoverLocal) {
          try {
            await store.recoverSavedLogin();
          } on Exception {
            if (store.canRecoverLocal) {
              if (context.mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('暂时无法连接学校，请稍后重试')));
              }
              return false;
            }
          }
        }
        if (ready()) return true;
        if (!context.mounted || ModalRoute.of(context)?.isCurrent == false) {
          return false;
        }
        await Navigator.of(context).push(
          WikiRoute(
            AcademicQuery(store, 'login'),
            MediaQuery.disableAnimationsOf(context),
          ),
        );
        return ready();
      })().whenComplete(() {
        if (identical(_loginRoutes[store], task)) _loginRoutes[store] = null;
      });
  return _loginRoutes[store] = task;
}

class AcademicQuery extends StatefulWidget {
  final AcademicStore store;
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
  State<AcademicQuery> createState() => _QueryState();
}

class _QueryState extends State<AcademicQuery> with WidgetsBindingObserver {
  bool localForm = false, remoteMode = false;
  String pending = '', qr = '', message = '正在连接学校教务服务…';
  Uri? schoolLogin;
  bool schoolPortalOpen = false;
  DateTime? lastPoll;
  int until = 0, run = 0;
  bool busy = false, foreground = true, failed = false;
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

  Timer? timer;
  AcademicStore get store => widget.store;

  void openManualGpa() => Navigator.of(context).push(
    WikiRoute(
      widget.manualGpa!(context),
      MediaQuery.disableAnimationsOf(context),
    ),
  );

  FoundationProgress phase(String label, {String? resource}) =>
      FoundationProgress(
        message: label,
        startedAt: waiting?.startedAt ?? DateTime.now(),
        activeCount: 1,
        resource: resource,
      );
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    store.addListener(_onAccountChanged);
    begin();
  }

  void discard(String t) {
    if (t.isNotEmpty)
      unawaited(store.api('logout', t).then<void>((_) {}).catchError((_) {}));
  }

  Future<void> begin() async {
    final n = ++run;
    timer?.cancel();
    discard(pending);
    pending = '';
    lastPoll = null;
    setState(() {
      qr = '';
      schoolLogin = null;
      schoolPortalOpen = false;
      message = '正在连接学校教务服务…';
      failed = false;
      loginRequired = false;
      waiting = null;
      waiting = phase('正在恢复会话');
    });
    try {
      await store.init();
      if (!mounted || run != n) return;
      if (widget.resource == 'login' && store.localAvailable && !remoteMode) {
        setState(() => localForm = true);
        return;
      }
      if (widget.resource != 'login' && store.canRecoverLocal) {
        await store.recoverSavedLogin();
        if (!mounted || run != n) return;
      }
      if (!store.needsLogin && !(remoteMode && widget.resource == 'login')) {
        await query(n);
        return;
      }
      if (widget.resource != 'login') {
        setState(() {
          waiting = null;
          loginRequired = true;
          message = widget.resource == 'gpa' ? '登录后可使用已有成绩' : '登录学校账号后查看课程成绩。';
        });
        return;
      }
      setState(() => waiting = phase('正在登录统一认证', resource: 'login'));
      final d = await store.api('start', '');
      final t = d['sessionToken'] as String;
      if (!mounted || n != run) {
        discard(t);
        return;
      }
      pending = t;
      until = d['expiresAt'];
      if (d['state'] != 'waiting' && d['state'] != 'scanned') {
        throw FormatException(d['message'] ?? '请重新开始登录。');
      }
      final link = d['schoolLoginUrl'];
      final uri = link is String ? Uri.tryParse(link) : null;
      setState(() {
        waiting = null;
        qr = d['qr'] as String? ?? '';
        if (uri != null &&
            uri.scheme == 'https' &&
            uri.host == 'auth.wust.edu.cn' &&
            uri.path == '/authserver/qrCode/qrCodeLogin.do' &&
            uri.userInfo.isEmpty &&
            uri.port == 443) {
          schoolLogin = uri;
        }
        message = schoolLogin != null
            ? '请在学校认证页面完成登录。'
            : d['message'] ?? '使用另一台设备扫码，在学校页面确认登录。';
      });
      schedulePoll();
    } catch (e) {
      error(n, e);
      if (!mounted ||
          n != run ||
          promptedForLogin ||
          !loginRequired ||
          !store.localAvailable ||
          widget.resource == 'login' ||
          widget.resource == 'gpa' ||
          !store.needsLogin)
        return;
      promptedForLogin = true;
      if (await requestAcademicLogin(context, store) && mounted && n == run) {
        await begin();
      }
    }
  }

  bool hasCurrentLogin() {
    if (pending.isEmpty) return false;
    if (DateTime.now().millisecondsSinceEpoch >= until) {
      error(run, const FormatException('登录链接已过期，请重新生成。'));
      return false;
    }
    return true;
  }

  void openSchoolLogin() {
    if (schoolLogin == null || !hasCurrentLogin()) return;
    setState(() => schoolPortalOpen = true);
  }

  Future<void> openSchoolInBrowser() async {
    final uri = schoolLogin;
    if (uri == null || !hasCurrentLogin()) return;
    final n = run;
    var opened = false;
    try {
      opened =
          await platform.invokeMethod<bool>('external', uri.toString()) == true;
    } on PlatformException {
      opened = false;
    }
    if (!mounted || run != n || pending.isEmpty) return;
    setState(() {
      schoolPortalOpen = false;
      message = opened ? '在学校页面完成验证后切回应用。' : '无法打开浏览器，可使用二维码登录。';
    });
  }

  Future<void> openWechat() async {
    if (qr.isEmpty || !hasCurrentLogin()) return;
    await platform.invokeMethod<void>('wechat', {'qr': qr, 'mode': 'confirm'});
  }

  void error(int n, Object e) {
    if (!mounted || n != run) return;
    timer?.cancel();
    discard(pending);
    pending = '';
    setState(() {
      failed = true;
      waiting = null;
      final code = e is AcademicApiException ? e.code : null;
      loginRequired =
          AcademicStore.loginIssues.contains(code) ||
          e is AcademicApiException && e.status == 401 ||
          store.loginIssue != null;
      qr = '';
      schoolLogin = null;
      schoolPortalOpen = false;
      message = switch (code) {
        'credentials_rejected' => '账号或密码错误，请修改后重新登录',
        'password_expired' => '统一认证密码已过期，请修改后重新登录',
        _ => e is FormatException ? e.message : '无法连接教务服务，请重试。',
      };
    });
  }

  void schedulePoll([Duration delay = const Duration(milliseconds: 3100)]) {
    timer?.cancel();
    if (foreground && pending.isNotEmpty) timer = Timer(delay, poll);
  }

  Future<void> poll() async {
    if (busy || pending.isEmpty || !foreground) return;
    final now = DateTime.now();
    final previous = lastPoll;
    if (previous != null) {
      final wait =
          const Duration(milliseconds: 3100) - now.difference(previous);
      if (wait > Duration.zero) {
        schedulePoll(wait);
        return;
      }
    }
    final n = run;
    busy = true;
    try {
      if (DateTime.now().millisecondsSinceEpoch >= until)
        throw const FormatException('登录已过期，请重新生成。');
      lastPoll = now;
      final d = await store.api('poll', pending);
      if (!mounted || run != n) return;
      if (d['state'] == 'authenticated') {
        final t = pending;
        pending = '';
        setState(() {
          qr = '';
          schoolLogin = null;
          schoolPortalOpen = false;
          message = '已确认登录';
          waiting = null;
        });
        await store.remember(t, d['expiresAt']);
        unawaited(store.loadAcademicOverview());
        if (mounted && run == n) await query(n);
      } else if (d['state'] == 'waiting' || d['state'] == 'scanned') {
        final status = d['message'];
        if (d['state'] == 'scanned') {
          setState(() {
            if (status is String && status.isNotEmpty) message = status;
            waiting = phase('正在验证登录', resource: 'login');
          });
        }
        schedulePoll();
      } else {
        throw FormatException(d['message'] ?? '请重新登录。');
      }
    } catch (e) {
      error(n, e);
    } finally {
      busy = false;
    }
  }

  Future<void> query(int n, {bool refresh = false}) async {
    if (widget.resource == 'login') {
      if (mounted && run == n) {
        if (widget.onClose != null) {
          widget.onClose!();
        } else {
          Navigator.pop(context);
        }
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('教务登录成功')));
      }
      return;
    }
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
      () => waiting = phase(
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
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    if (foreground) {
      timer?.cancel();
      poll();
    } else {
      timer?.cancel();
    }
  }

  @override
  void dispose() {
    run++;
    store.removeListener(_onAccountChanged);
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    discard(pending);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (localForm)
      return LocalAcademicLogin(
        store,
        mark: widget.mark,
        onClose: widget.onClose,
        onLegacy: () {
          setState(() {
            localForm = false;
            remoteMode = true;
          });
          begin();
        },
      );
    final portal = schoolPortalOpen ? schoolLogin : null;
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
          portal != null
              ? '学校统一认证'
              : widget.resource == 'login'
              ? '教务登录'
              : widget.resource == 'schedule'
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
          if (portal != null)
            IconButton(
              tooltip: '用系统浏览器打开',
              onPressed: openSchoolInBrowser,
              icon: const Icon(Icons.open_in_browser),
            ),
          if (portal != null && qr.isNotEmpty)
            TextButton(
              onPressed: () => setState(() => schoolPortalOpen = false),
              child: const Text('使用二维码'),
            ),
        ],
      ),
      bottomNavigationBar: widget.manualGpa == null
          ? null
          : ManualGpaFooter(onPressed: openManualGpa),
      body: SafeArea(
        child: WikiPageWidth(
          maxWidth: portal != null
              ? double.infinity
              : entries == null
              ? WikiPageWidth.form
              : WikiPageWidth.results(context),
          child: portal != null
              ? Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SchoolOperationStatus(
                        store.foundation,
                        fallback: waiting,
                        resources: waiting == null ? const {} : null,
                      ),
                    ),
                    Expanded(
                      child: AndroidView(
                        viewType: 'wiki/school-portal',
                        creationParams: portal.toString(),
                        creationParamsCodec: const StandardMessageCodec(),
                      ),
                    ),
                  ],
                )
              : entries == null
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
                    if (widget.resource == 'login' &&
                        store.localAvailable &&
                        remoteMode)
                      TextButton(
                        onPressed: () {
                          remoteMode = false;
                          begin();
                        },
                        child: const Text('账号密码自动登录'),
                      ),
                    if (schoolLogin != null) ...[
                      ContentReveal.grouped(
                        FilledButton.icon(
                          onPressed: openSchoolLogin,
                          icon: const Icon(Icons.lock_outline),
                          label: const ArchiveText('打开学校认证'),
                        ),
                      ),
                      TextButton(
                        onPressed: openSchoolInBrowser,
                        child: const Text('用系统浏览器打开'),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (qr.isNotEmpty) ...[
                      ContentReveal.grouped(
                        Center(
                          child: Image.memory(
                            base64Decode(qr.split(',').last),
                            width: 235,
                            height: 235,
                            semanticLabel: '学校统一认证登录二维码',
                          ),
                        ),
                        revision: qr,
                      ),
                      const SizedBox(height: 16),
                      const Center(child: Text('也可用另一台设备扫码')),
                      Center(
                        child: TextButton(
                          onPressed: openWechat,
                          child: const Text('用微信扫码'),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (waiting == null && message.isNotEmpty)
                      ContentReveal.grouped(
                        BlogPanel(
                          Row(
                            children: [
                              BlogIcon(
                                widget.resource == 'login'
                                    ? Icons.lock_outline
                                    : Icons.school_outlined,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ArchivePart(
                                  travel: const Offset(-5, 0),
                                  child: Text(message),
                                ),
                              ),
                            ],
                          ),
                        ),
                        revision: message,
                      ),
                    if (loginRequired && widget.resource != 'login')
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
                      TextButton(
                        onPressed: begin,
                        child: Text(
                          widget.resource == 'login' ? '重新开始登录' : '重新查询',
                        ),
                      ),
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
