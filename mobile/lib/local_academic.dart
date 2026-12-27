import 'responsive_layout.dart';
import 'wiki_style.dart';

import 'dart:async';

import 'school_operation_status.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'academic.dart';
import 'foundation_service_page.dart';
import 'countdown.dart';
import 'laundry_page.dart';
import 'foundation/progress.dart';
import 'blog_surface.dart';
import 'expressive.dart';

enum _OtpEntry { sms, code, import }

class LocalAcademicLogin extends StatefulWidget {
  const LocalAcademicLogin(
    this.store, {
    required this.onLegacy,
    this.onClose,
    this.mark,
    super.key,
  });
  final AcademicStore store;
  final VoidCallback onLegacy;
  final VoidCallback? onClose;
  final WikiPageMark? mark;
  @override
  State<LocalAcademicLogin> createState() => _LocalLoginState();
}

class _LocalLoginState extends State<LocalAcademicLogin> {
  final account = TextEditingController(), password = TextEditingController();
  bool busy = false, obscure = true;
  bool passwordRejected = false;
  final verification = TextEditingController(),
      otpUri = TextEditingController();
  Json? mfa;
  _OtpEntry otpEntry = _OtpEntry.sms;
  int resendSeconds = 0;
  Timer? resendTimer;
  FoundationProgress? waiting;
  String message = '';
  final _passwordFocus = FocusNode();
  final _passwordAndSubmit = GlobalKey();
  double _keyboard = 0;

  void _showSubmit() {
    if (!_passwordFocus.hasFocus || _keyboard <= 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final field = _passwordAndSubmit.currentContext;
      if (!mounted || field == null || !_passwordFocus.hasFocus) return;
      Scrollable.ensureVisible(field, alignment: .5);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    if (_keyboard == keyboard) return;
    _keyboard = keyboard;
    _showSubmit();
  }

  String keyAccount = '';
  String setupMethod = 'phone';
  bool get settingUpOtp => mfa?['setup'] == true;

  @override
  void initState() {
    super.initState();
    _passwordFocus.addListener(_showSubmit);
    message = switch (widget.store.loginIssue) {
      'account_locked' => '学校账号已锁定，请先在学校页面处理。',
      'password_expired' => '统一认证密码已过期，请修改后重新登录。',
      'credentials_rejected' => '学校未接受已保存的账号或密码，请重新填写。',
      'interactive_login_required' => '学校要求本人验证，请使用下方学校网页登录。',
      'retry_stopped' => '登录连续失败，已暂停自动重试。',
      _ => '',
    };
    // A key lookup can notify progress listeners on the underlying page.
    // Wait until both routes have finished building.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.store.needsVerification && widget.store.localSaved) {
        unawaited(login(restore: true));
      } else {
        unawaited(loadKey());
      }
    });
  }

  Future<void> loadKey() async {
    try {
      final saved = await widget.store.sendLocal({
        'action': 'passkey',
        'command': 'status',
      });
      if (mounted && saved['registered'] == true)
        setState(() => keyAccount = saved['account'] as String);
    } catch (_) {}
  }

  Future<void> keyLogin() async {
    if (busy || keyAccount.isEmpty) return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      await widget.store.loginWithKey(keyAccount);
      await finishLogin();
    } catch (error) {
      failed(error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> login({bool restore = false}) async {
    if (busy) return;
    if (!restore && (account.text.trim().isEmpty || password.text.isEmpty)) {
      setState(() => message = '请填写学号和统一认证密码。');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      message = '';
      passwordRejected = false;
      waiting = FoundationProgress(
        message: restore ? '正在恢复会话' : '正在登录统一认证',
        startedAt: DateTime.now(),
        resource: restore ? 'inspect' : 'login',
        activeCount: 1,
      );
    });
    try {
      if (restore) {
        await widget.store.resumeLocalLogin();
      } else {
        await widget.store.loginLocal(account.text.trim(), password.text);
      }
      await finishLogin();
    } catch (error) {
      failed(error);
    } finally {
      if (mounted)
        setState(() {
          busy = false;
          waiting = null;
        });
    }
  }

  Future<void> finishLogin() async {
    password.clear();
    verification.clear();
    otpUri.clear();
    mfa = null;
    resendTimer?.cancel();
    if (!mounted) return;
    busy = false;
    final store = widget.store;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (widget.onClose != null) {
      widget.onClose!();
    } else {
      navigator.pop();
    }
    Json? saved;
    try {
      saved = await store.sendLocal({'action': 'passkey', 'command': 'status'});
    } catch (_) {}
    if (messenger.mounted &&
        store.loggedIn &&
        (saved == null ||
            saved['registered'] == true ||
            saved['pending'] == true)) {
      messenger.showSnackBar(const SnackBar(content: Text('统一认证登录成功')));
    }
  }

  void acceptPrompt(Json prompt) {
    if (prompt['setup'] == true) {
      final methods = (prompt['methods'] as List? ?? const []).cast<String>();
      if (!methods.contains(setupMethod)) {
        setupMethod = methods.contains('phone')
            ? 'phone'
            : methods.firstOrNull ?? 'phone';
      }
    }
    if (mfa == null) {
      otpEntry = prompt['enrollment'] == true || prompt['hasToken'] == false
          ? _OtpEntry.sms
          : _OtpEntry.code;
    }
    mfa = prompt;
    password.clear();
    resendTimer?.cancel();
    resendSeconds = prompt['retryAfter'] as int? ?? 0;
    if (resendSeconds > 0) {
      resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted || resendSeconds <= 1) timer.cancel();
        if (mounted)
          setState(() => resendSeconds = (resendSeconds - 1).clamp(0, 300));
      });
    }
  }

  void failed(Object error) {
    if (!mounted) return;
    final code = error is AcademicApiException ? error.code : null;
    setState(() {
      if (error is AcademicApiException &&
          error.details?['enrollment'] is bool) {
        acceptPrompt(error.details!);
      }
      if (code == 'mfa_session_expired') {
        mfa = null;
        resendTimer?.cancel();
      }
      passwordRejected =
          code == 'credentials_rejected' || code == 'password_expired';
      if (passwordRejected) password.clear();
      message = switch (code) {
        'mfa_required' || 'otp_enrollment_required' => '',
        'credentials_rejected' => '账号或密码错误，请修改后重新登录',
        'password_expired' => '统一认证密码已过期，请修改后重新登录',
        _ => error is FormatException ? error.message.toString() : '登录未完成，请重试',
      };
    });
  }

  Future<void> verify({bool sendCode = false, bool recover = false}) async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      message = '';
      waiting = FoundationProgress(
        message: sendCode
            ? '正在发送验证码'
            : settingUpOtp
            ? '正在绑定安全令牌'
            : '正在验证校外登录',
        startedAt: DateTime.now(),
        resource: sendCode ? 'mfa-send-code' : 'mfa-complete',
        activeCount: 1,
      );
      if (recover) {
        otpEntry = _OtpEntry.sms;
        otpUri.clear();
        verification.clear();
      }
    });
    try {
      if (settingUpOtp) {
        if (sendCode) {
          final result = await widget.store.sendLocal({
            'action': 'otp',
            'command': 'send',
            'method': setupMethod,
          });
          if (mounted) setState(() => acceptPrompt(result));
        } else {
          await widget.store.completeLocalOtpSetup(
            setupMethod,
            verification.text.trim(),
          );
          await finishLogin();
        }
      } else if (sendCode) {
        final result = await widget.store.sendLocal({
          'action': 'mfa-send-code',
          if (recover) 'recover': true,
        });
        if (mounted)
          setState(() {
            acceptPrompt(result['prompt'] as Json);
          });
      } else {
        final automatic = mfa?['automatic'] == true || mfa?['verified'] == true;
        await widget.store.completeLocalOtp(
          smsCode: !automatic && otpEntry == _OtpEntry.sms
              ? verification.text.trim()
              : null,
          code: !automatic && otpEntry == _OtpEntry.code
              ? verification.text.trim()
              : null,
          enrollmentUri: otpEntry == _OtpEntry.import
              ? otpUri.text.trim()
              : null,
        );
        await finishLogin();
      }
    } catch (error) {
      failed(error);
    } finally {
      if (mounted)
        setState(() {
          busy = false;
          waiting = null;
        });
    }
  }

  void restartLogin() {
    widget.store.cancelLocal();
    resendTimer?.cancel();
    verification.clear();
    otpUri.clear();
    setState(() {
      mfa = null;
      otpEntry = _OtpEntry.sms;
      message = '';
    });
  }

  Widget otpPanel(BuildContext context) {
    if (settingUpOtp) return otpSetupPanel(context);
    final enrollment = mfa!['enrollment'] == true;
    final automatic = mfa!['automatic'] == true || mfa!['verified'] == true;
    final sms = otpEntry == _OtpEntry.sms;
    final importing = otpEntry == _OtpEntry.import;
    final needsSms = !automatic && sms && mfa!['smsSent'] != true;
    final phone = mfa!['phone'] as String? ?? '';
    void sendCode() => verify(sendCode: true, recover: !enrollment);
    void choose(_OtpEntry entry) => setState(() {
      otpEntry = entry;
      verification.clear();
      otpUri.clear();
      message = '';
    });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          !automatic && sms ? '绑定安全令牌' : '校外验证',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 16),
        if (!automatic && sms) ...[
          const Text('首次校外登录需短信验证并绑定令牌，之后可自动验证。'),
          if (phone.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(mfa!['smsSent'] == true ? '验证码已发送至 $phone' : '验证手机号 $phone'),
          ],
          const SizedBox(height: 16),
        ],
        if (!automatic && !importing && !needsSms) ...[
          TextField(
            controller: verification,
            enabled: !busy,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(sms ? 8 : 6),
            ],
            autofillHints: sms ? const [AutofillHints.oneTimeCode] : null,
            onSubmitted: (_) => verify(),
            decoration: InputDecoration(
              labelText: sms ? '短信验证码' : '6 位动态码',
              suffixIcon: sms
                  ? TextButton(
                      onPressed: busy || resendSeconds > 0 ? null : sendCode,
                      child: Text(
                        resendSeconds > 0 ? '${resendSeconds}s 后重发' : '重新发送',
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (!automatic && importing) ...[
          TextField(
            controller: otpUri,
            enabled: !busy,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(labelText: '令牌链接'),
            onSubmitted: (_) => verify(),
          ),
          const SizedBox(height: 16),
        ],
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: busy
                ? null
                : needsSms
                ? sendCode
                : () => verify(),
            icon: Icon(
              needsSms ? Icons.sms_outlined : Icons.verified_user_outlined,
            ),
            label: Text(
              needsSms
                  ? '发送验证码'
                  : !automatic && sms
                  ? '绑定并登录'
                  : '继续登录',
            ),
          ),
        ),
        if (!enrollment && !automatic)
          Wrap(
            spacing: 8,
            children: [
              if (!sms)
                TextButton(
                  onPressed: busy ? null : () => choose(_OtpEntry.sms),
                  child: const Text('使用短信验证'),
                ),
              if (otpEntry != _OtpEntry.code)
                TextButton(
                  onPressed: busy ? null : () => choose(_OtpEntry.code),
                  child: const Text('输入已有动态码'),
                ),
              if (!importing)
                TextButton(
                  onPressed: busy ? null : () => choose(_OtpEntry.import),
                  child: const Text('导入已有令牌'),
                ),
            ],
          ),
        if (message.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(message),
          ),
        TextButton(
          onPressed: busy ? null : restartLogin,
          child: const Text('重新登录'),
        ),
      ],
    );
  }

  Widget otpSetupPanel(BuildContext context) {
    final methods = (mfa!['methods'] as List? ?? const []).cast<String>();
    final sent = mfa!['retryAfter'] != null;
    final label = setupMethod == 'email'
        ? '邮箱验证码'
        : setupMethod == 'otp'
        ? '已有令牌动态码'
        : '短信验证码';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('绑定安全令牌', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        const Text('首次登录需绑定令牌，之后可自动完成校外验证。'),
        const SizedBox(height: 16),
        if (methods.length > 1) ...[
          Wrap(
            spacing: 8,
            children: [
              for (final method in methods)
                ChoiceChip(
                  label: Text(
                    method == 'phone'
                        ? '短信验证'
                        : method == 'email'
                        ? '邮箱验证'
                        : '已有令牌',
                  ),
                  selected: setupMethod == method,
                  onSelected: busy
                      ? null
                      : (_) => setState(() {
                          setupMethod = method;
                          verification.clear();
                        }),
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        if (sent || setupMethod == 'otp') ...[
          TextField(
            controller: verification,
            enabled: !busy,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(8),
            ],
            autofillHints: const [AutofillHints.oneTimeCode],
            decoration: InputDecoration(labelText: label),
            onSubmitted: (_) => verify(),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: busy ? null : () => verify(),
            child: const Text('绑定并登录'),
          ),
          if (setupMethod != 'otp')
            TextButton(
              onPressed: busy || resendSeconds > 0
                  ? null
                  : () => verify(sendCode: true),
              child: Text(
                resendSeconds > 0 ? '$resendSeconds 秒后重发' : '重新发送验证码',
              ),
            ),
        ] else if (methods.isNotEmpty)
          FilledButton.icon(
            onPressed: busy ? null : () => verify(sendCode: true),
            icon: const Icon(Icons.sms_outlined),
            label: const Text('发送验证码'),
          )
        else
          const Text('请到学校个人中心完成安全令牌绑定'),
        if (message.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(message),
          ),
        TextButton(
          onPressed: busy ? null : restartLogin,
          child: const Text('重新登录'),
        ),
      ],
    );
  }

  @override
  void dispose() {
    if (busy || mfa != null) widget.store.cancelLocal();
    resendTimer?.cancel();
    verification.clear();
    verification.dispose();
    otpUri.clear();
    otpUri.dispose();
    _passwordFocus.dispose();
    account.dispose();
    password.clear();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      toolbarHeight:
          MediaQuery.orientationOf(context) == Orientation.landscape &&
              _keyboard > 0
          ? 44
          : null,
      title: WikiPageTitle('学校统一认证', mark: widget.mark),
      leading: widget.onClose == null
          ? null
          : BackButton(onPressed: widget.onClose),
    ),
    body: SafeArea(
      top: false,
      child: WikiPageWidth(
        maxWidth: WikiPageWidth.tablet(context) ? 1080 : WikiPageWidth.form,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: SchoolOperationStatus(
                widget.store.foundation,
                fallback: waiting,
                resources: busy
                    ? const {
                        'login',
                        'passkey-login',
                        'inspect',
                        'otp',
                        'mfa-send-code',
                        'mfa-complete',
                      }
                    : const {},
                cancelLabel: '取消登录',
                onCancel: busy ? widget.store.cancelLocal : null,
              ),
            ),
            Expanded(
              child: WikiFormList(
                padding: WikiStyle.classic(context)
                    ? const EdgeInsets.all(24)
                    : const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  if (mfa == null &&
                      !WikiStyle.classic(context) &&
                      !WikiPageWidth.tablet(context)) ...[
                    const Center(
                      child: ExpressiveBadge(
                        Icons.lock_rounded,
                        size: 72,
                        lobes: 10,
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],
                  WikiSections(
                    key: const ValueKey('school-access'),
                    firstFlex: 3,
                    secondFlex: 2,
                    compactGap: 16,
                    first: BlogPanel(
                      AnimatedSize(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: mfa != null
                            ? otpPanel(context)
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.store.token == 'local'
                                        ? '密码在本机加密保存，用于自动重登。'
                                        : '首次登录可能较慢。密码在本机加密保存，用于自动重登。',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                  const SizedBox(height: 16),
                                  TextField(
                                    controller: account,
                                    textInputAction: TextInputAction.next,
                                    onSubmitted: (_) =>
                                        _passwordFocus.requestFocus(),
                                    enabled: !busy,
                                    keyboardType: TextInputType.number,
                                    autofillHints: const [
                                      AutofillHints.username,
                                    ],
                                    decoration: InputDecoration(
                                      labelText: '学号',
                                      prefixIcon: WikiStyle.classic(context)
                                          ? null
                                          : const Icon(Icons.badge_outlined),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Column(
                                    key: _passwordAndSubmit,
                                    children: [
                                      TextField(
                                        controller: password,
                                        focusNode: _passwordFocus,
                                        textInputAction: TextInputAction.done,
                                        scrollPadding:
                                            const EdgeInsets.fromLTRB(
                                              16,
                                              12,
                                              16,
                                              92,
                                            ),
                                        enabled: !busy,
                                        obscureText: obscure,
                                        autocorrect: false,
                                        enableSuggestions: false,
                                        autofillHints: const [
                                          AutofillHints.password,
                                        ],
                                        onChanged: (_) {
                                          if (passwordRejected)
                                            setState(() => message = '');
                                        },
                                        onSubmitted: (_) => login(),
                                        decoration: InputDecoration(
                                          labelText: '统一认证密码',
                                          labelStyle:
                                              MediaQuery.sizeOf(context).width -
                                                      142 <
                                                  MediaQuery.textScalerOf(
                                                        context,
                                                      ).scale(16) *
                                                      6.2
                                              ? const TextStyle(fontSize: 14)
                                              : null,
                                          prefixIcon:
                                              WikiStyle.classic(context) ||
                                                  MediaQuery.sizeOf(context)
                                                              .width -
                                                          176 <
                                                      MediaQuery.textScalerOf(
                                                            context,
                                                          ).scale(16) *
                                                          6.2
                                              ? null
                                              : const Icon(
                                                  Icons.lock_outline_rounded,
                                                ),

                                          floatingLabelBehavior:
                                              MediaQuery.textScalerOf(context)
                                                      .scale(16) >
                                                  26
                                              ? FloatingLabelBehavior.always
                                              : FloatingLabelBehavior.auto,
                                          errorText:
                                              passwordRejected &&
                                                  message.isNotEmpty
                                              ? message
                                              : null,
                                          errorMaxLines: 2,
                                          suffixIcon: IconButton(
                                            tooltip: obscure ? '显示密码' : '隐藏密码',
                                            onPressed: () => setState(
                                              () => obscure = !obscure,
                                            ),
                                            icon: Icon(
                                              obscure
                                                  ? Icons.visibility_outlined
                                                  : Icons
                                                        .visibility_off_outlined,
                                            ),
                                          ),
                                        ),
                                      ),
                                      SizedBox(
                                        height:
                                            MediaQuery.orientationOf(context) ==
                                                Orientation.landscape
                                            ? 4
                                            : 16,
                                      ),
                                      SizedBox(
                                        width: double.infinity,
                                        child: FilledButton.icon(
                                          onPressed: busy
                                              ? null
                                              : () => login(),
                                          icon: const Icon(Icons.login),
                                          label: const Text('登录并保存'),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (widget.store.localSaved &&
                                      !passwordRejected &&
                                      !const {
                                        'account_locked',
                                        'password_expired',
                                        'credentials_rejected',
                                        'interactive_login_required',
                                      }.contains(widget.store.loginIssue))
                                    TextButton(
                                      onPressed: busy
                                          ? null
                                          : () => login(restore: true),
                                      child: const Text('恢复已保存的登录'),
                                    ),
                                  if (message.isNotEmpty && !passwordRejected)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 12),
                                      child: Text(message),
                                    ),
                                ],
                              ),
                      ),
                      quiet: !WikiStyle.classic(context),
                      padding: EdgeInsets.all(
                        WikiStyle.classic(context) ? 16 : 20,
                      ),
                    ),
                    second: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (WikiPageWidth.tablet(context))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16, top: 12),
                            child: Text(
                              '其他登录方式',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        OutlinedButton.icon(
                          onPressed: busy
                              ? null
                              : () {
                                  if (mfa != null) restartLogin();
                                  widget.onLegacy();
                                },
                          icon: const Icon(Icons.public),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('学校网页 / 微信登录'),
                          ),
                        ),
                        if (keyAccount.isNotEmpty && mfa == null) ...[
                          const SizedBox(height: 12),
                          FilledButton.tonalIcon(
                            onPressed: busy ? null : keyLogin,
                            icon: const Icon(Icons.key_outlined),
                            label: const Text('使用本机密钥登录'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class FoundationResourcePage extends StatelessWidget {
  const FoundationResourcePage(
    this.store,
    this.resource,
    this.title, {
    this.mark,
    super.key,
  });
  final AcademicStore store;
  final String resource, title;
  final WikiPageMark? mark;
  @override
  Widget build(BuildContext context) => resource == 'exams'
      ? CountdownPage(store: store, mark: mark)
      : resource == 'laundry-shops'
      ? LaundryPage(store: store, mark: mark)
      : FoundationServicePage(
          store: store,
          resource: resource,
          title: title,
          mark: mark,
        );
}
