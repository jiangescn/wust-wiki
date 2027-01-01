import 'dart:async';

import 'package:flutter/material.dart';

import 'academic/models.dart';
import 'academic/session.dart';
import 'blog_surface.dart';
import 'responsive_layout.dart';
import 'school_operation_status.dart';
import 'wiki_glass.dart';

class SchoolKeyPage extends StatefulWidget {
  const SchoolKeyPage(this.store, {this.registerOnOpen = false, super.key});
  final SchoolSession store;
  final bool registerOnOpen;
  @override
  State<SchoolKeyPage> createState() => _SchoolKeyPageState();
}

class _SchoolKeyPageState extends State<SchoolKeyPage> {
  final code = TextEditingController();
  Json data = {};
  bool busy = false;
  String error = '', method = '';
  int retryAfter = 0;
  Timer? ticker;

  @override
  void initState() {
    super.initState();
    unawaited(load());
  }

  Future<void> load() async {
    await command('status');
    if (mounted &&
        error.isEmpty &&
        widget.registerOnOpen &&
        data['registered'] != true &&
        data['pending'] != true)
      await command('register');
  }

  Future<void> command(String action) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final result = await widget.store.sendLocal({
        'action': 'passkey',
        'command': action,
        if (action == 'send' || action == 'verify') 'method': method,
        if (action == 'verify') 'code': code.text,
      });
      if (!mounted) return;
      if (result['state'] == 'verification') {
        final methods = (result['methods'] as List).cast<String>();
        setState(() {
          data = {...data, ...result};
          if (!methods.contains(method))
            method = methods.contains('phone')
                ? 'phone'
                : methods.firstOrNull ?? '';
          retryAfter = result['retryAfter'] as int? ?? 0;
        });
        ticker?.cancel();
        if (retryAfter > 0)
          ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
            if (!mounted || retryAfter <= 1) timer.cancel();
            if (mounted)
              setState(() => retryAfter = (retryAfter - 1).clamp(0, 300));
          });
      } else {
        code.clear();
        if (result['state'] == 'registered' && widget.registerOnOpen) {
          Navigator.of(context).pop();
          return;
        }
        final status = action == 'status'
            ? result
            : await widget.store.sendLocal({
                'action': 'passkey',
                'command': 'status',
              });
        if (mounted) setState(() => data = status);
      }
    } catch (cause) {
      if (cause is AcademicApiException && cause.code == 'passkey_uncertain') {
        final status = await widget.store
            .sendLocal({'action': 'passkey', 'command': 'status'})
            .catchError((Object _) => <String, dynamic>{});
        if (mounted) setState(() => data = {...data, ...status});
      }
      if (mounted)
        setState(
          () => error = cause is FormatException
              ? cause.message.toString()
              : '操作未完成，请重试',
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String methodLabel(String value) => switch (value) {
    'phone' => '短信验证码',
    'email' => '邮箱验证码',
    'otp' => '动态令牌',
    _ => value,
  };

  @override
  void dispose() {
    ticker?.cancel();
    code.dispose();
    unawaited(
      widget.store
          .sendLocal({'action': 'passkey', 'command': 'cancel'})
          .catchError((Object _) => <String, dynamic>{}),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const WikiPageTitle('本机免密登录')),
    body: SafeArea(
      child: WikiPageWidth(
        maxWidth: WikiPageWidth.form,
        child: WikiFormList(
          padding: const EdgeInsets.all(20),
          children: [
            SchoolOperationStatus(
              widget.store.foundation,
              resources: const {'passkey'},
            ),
            BlogPanel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.key_outlined),
                    title: Text(
                      data['registered'] == true
                          ? data['enabled'] == true
                                ? '已启用本机免密登录'
                                : '本机密钥已登记'
                          : data['pending'] == true
                          ? '登记结果待确认'
                          : '登记本机密钥',
                    ),
                    subtitle: data['label'] is String
                        ? Text(data['label'])
                        : null,
                  ),
                  if (data['state'] != 'verification' &&
                      data['registered'] != true &&
                      data['pending'] != true) ...[
                    const Text('加快后续登录，登记可能需要再输入一次验证码。'),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: busy ? null : () => command('register'),
                      child: const Text('启用本机免密登录'),
                    ),
                  ],
                  if (data['registered'] == true &&
                      data['state'] != 'verification') ...[
                    wikiSwitchTile(
                      context,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('自动登录'),
                      value: data['enabled'] == true,
                      onChanged: busy
                          ? null
                          : (enabled) =>
                                command(enabled ? 'enable' : 'disable'),
                    ),
                    TextButton(
                      onPressed: busy ? null : () => command('remove'),
                      child: const Text('移除学校登录密钥'),
                    ),
                  ],
                  if (data['pending'] == true &&
                      data['state'] != 'verification')
                    OutlinedButton(
                      onPressed: busy ? null : () => command('recover'),
                      child: const Text('核对登记结果'),
                    ),
                  if (data['state'] == 'verification') ...[
                    if ((data['methods'] as List).isEmpty)
                      const Text('请到学校个人中心完成身份复核')
                    else ...[
                      const Text('学校需要验证身份，完成后自动继续'),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final value
                              in (data['methods'] as List).cast<String>())
                            ChoiceChip(
                              label: Text(methodLabel(value)),
                              selected: method == value,
                              onSelected: busy
                                  ? null
                                  : (_) => setState(() {
                                      method = value;
                                      code.clear();
                                    }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: code,
                        keyboardType: TextInputType.number,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        decoration: InputDecoration(
                          labelText: methodLabel(method),
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (method == 'phone' || method == 'email')
                        OutlinedButton(
                          onPressed: busy || retryAfter > 0
                              ? null
                              : () => command('send'),
                          child: Text(
                            retryAfter > 0 ? '$retryAfter 秒后重发' : '获取验证码',
                          ),
                        ),
                      FilledButton(
                        onPressed: busy ? null : () => command('verify'),
                        child: const Text('验证并继续'),
                      ),
                    ],
                  ],
                ],
              ),
            ),
            if (error.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
