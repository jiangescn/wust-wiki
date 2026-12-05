import 'dart:async';
import 'package:flutter/material.dart';
import 'academic.dart';
import 'school_key_page.dart';
import 'wiki_motion.dart';
import 'wiki_page.dart';

class SchoolKeyReminder extends StatefulWidget {
  const SchoolKeyReminder(
    this.store, {
    required this.child,
    this.enabled = true,
    this.now = DateTime.now,
    super.key,
  });
  final AcademicStore store;
  final Widget child;
  final bool enabled;
  final DateTime Function() now;
  @override
  State<SchoolKeyReminder> createState() => _SchoolKeyReminderState();
}

class _SchoolKeyReminderState extends State<SchoolKeyReminder>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool _checking = false, _foreground = true;
  int _generation = 0;
  final _shown = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.store.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) => _changed());
  }

  @override
  void didUpdateWidget(SchoolKeyReminder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store != widget.store) {
      oldWidget.store.removeListener(_changed);
      widget.store.addListener(_changed);
      _generation++;
      _timer?.cancel();
    }
    _changed();
  }

  void _changed() {
    if (!mounted) return;
    if (widget.store.token != 'local') {
      _generation++;
      _timer?.cancel();
      return;
    }
    if (_timer?.isActive != true) unawaited(_check());
  }

  void _later(Duration delay) {
    _timer?.cancel();
    _timer = Timer(delay, _changed);
  }

  Future<void> _check() async {
    if (_checking || !_foreground) return;
    if (!widget.enabled ||
        ModalRoute.of(context)?.isCurrent != true ||
        MediaQuery.viewInsetsOf(context).bottom > 0) {
      _later(const Duration(seconds: 1));
      return;
    }
    _checking = true;
    final generation = _generation;
    try {
      final saved = await widget.store.sendLocal({
        'action': 'passkey',
        'command': 'reminder',
      });
      if (!mounted ||
          generation != _generation ||
          widget.store.token != 'local')
        return;
      final account = saved['account'];
      if (account is! String ||
          _shown.contains(account) ||
          saved['registered'] == true ||
          saved['pending'] == true)
        return;
      final remindAt = saved['remindAt'];
      if (remindAt is! int) return;
      final remaining = DateTime.fromMillisecondsSinceEpoch(
        remindAt,
      ).difference(widget.now());
      if (remaining > Duration.zero) {
        _later(remaining);
      } else if (!_foreground ||
          !widget.enabled ||
          ModalRoute.of(context)?.isCurrent != true ||
          MediaQuery.viewInsetsOf(context).bottom > 0) {
        _later(const Duration(seconds: 1));
      } else {
        _shown.add(account);
        _show();
      }
    } catch (_) {
      if (mounted && generation == _generation)
        _later(const Duration(seconds: 15));
    } finally {
      _checking = false;
    }
  }

  void _show() {
    final store = widget.store;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final colors = Theme.of(context).colorScheme;
    final reduced = WikiMotion.reduced(context);
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 12),
        backgroundColor: colors.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: DefaultTextStyle.merge(
          style: TextStyle(color: colors.onSurface),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '本机免密登录',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              const Text('加快后续登录，登记可能需要再输入一次验证码。'),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: messenger.hideCurrentSnackBar,
                    child: const Text('稍后'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      messenger.hideCurrentSnackBar();
                      navigator.push(
                        WikiRoute(
                          SchoolKeyPage(store, registerOnOpen: true),
                          reduced,
                        ),
                      );
                    },
                    child: const Text('启用'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      _changed();
    } else {
      _timer?.cancel();
    }
  }

  @override
  void dispose() {
    _generation++;
    _timer?.cancel();
    widget.store.removeListener(_changed);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
