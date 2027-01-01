import 'dart:async';
import 'dart:convert' show base64Decode;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../archive_motion.dart';
import '../blog_surface.dart';
import '../foundation/progress.dart';
import '../native_channel.dart';
import '../responsive_layout.dart';
import '../school_operation_status.dart';
import '../wiki_page.dart';
import 'local_login.dart';
import 'query_status.dart';
import 'session.dart';

// Navigation state lives with the UI. All entry points for one store share
// the same login route and re-evaluate their own access level on return.
final _loginRoutes = Expando<Future<bool>>();

/// Opens login above the caller so back and successful sign-in resume the task.
Future<bool> requestAcademicLogin(
  BuildContext context,
  SchoolSession store, {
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
            AcademicLoginPage(store),
            MediaQuery.disableAnimationsOf(context),
          ),
        );
        return ready();
      })().whenComplete(() {
        if (identical(_loginRoutes[store], task)) _loginRoutes[store] = null;
      });
  return _loginRoutes[store] = task;
}

class AcademicLoginPage extends StatefulWidget {
  const AcademicLoginPage(this.store, {this.mark, this.onClose, super.key});

  final SchoolSession store;
  final WikiPageMark? mark;
  final VoidCallback? onClose;

  @override
  State<AcademicLoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<AcademicLoginPage>
    with WidgetsBindingObserver {
  bool localForm = false, remoteMode = false;
  String pending = '', qr = '', message = '正在连接学校教务服务…';
  Uri? schoolLogin;
  bool schoolPortalOpen = false;
  DateTime? lastPoll;
  int until = 0, run = 0;
  bool busy = false, foreground = true, failed = false;
  FoundationProgress? waiting;
  Timer? timer;
  SchoolSession get store => widget.store;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
      waiting = null;
      waiting = academicPhase(waiting, '正在恢复会话');
    });
    try {
      await store.init();
      if (!mounted || run != n) return;
      if (store.localAvailable && !remoteMode) {
        setState(() => localForm = true);
        return;
      }
      if (!store.needsLogin && !remoteMode) {
        finish(n);
        return;
      }
      setState(
        () => waiting = academicPhase(waiting, '正在登录统一认证', resource: 'login'),
      );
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
      qr = '';
      schoolLogin = null;
      schoolPortalOpen = false;
      message = academicFailureMessage(e);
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
        if (mounted && run == n) finish(n);
      } else if (d['state'] == 'waiting' || d['state'] == 'scanned') {
        final status = d['message'];
        if (d['state'] == 'scanned') {
          setState(() {
            if (status is String && status.isNotEmpty) message = status;
            waiting = academicPhase(waiting, '正在验证登录', resource: 'login');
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

  void finish(int n) {
    if (mounted && run == n) {
      if (widget.onClose != null) {
        widget.onClose!();
      } else {
        Navigator.pop(context);
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('教务登录成功')));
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
    return Scaffold(
      appBar: AppBar(
        title: WikiPageTitle(
          portal != null ? '学校统一认证' : '教务登录',
          mark: widget.mark,
        ),
        leading: widget.onClose != null
            ? BackButton(onPressed: widget.onClose)
            : null,
        actions: [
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
      body: SafeArea(
        child: WikiPageWidth(
          maxWidth: portal != null ? double.infinity : WikiPageWidth.form,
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
              : ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    SchoolOperationStatus(
                      store.foundation,
                      fallback: waiting,
                      resources: waiting == null ? const {} : null,
                    ),
                    if (store.localAvailable && remoteMode)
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
                      academicMessage(message, Icons.lock_outline),
                    if (failed)
                      TextButton(onPressed: begin, child: const Text('重新开始登录')),
                  ],
                ),
        ),
      ),
    );
  }
}
