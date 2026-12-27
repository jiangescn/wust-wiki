import 'dart:async';

import 'package:flutter/widgets.dart';

class DelayedLoading extends StatefulWidget {
  const DelayedLoading({
    required this.child,
    this.startedAt,
    this.delay = const Duration(milliseconds: 500),
    this.placeholder = const SizedBox.shrink(),
    super.key,
  });

  final DateTime? startedAt;
  final Duration delay;
  final Widget child, placeholder;

  @override
  State<DelayedLoading> createState() => _DelayedLoadingState();
}

class _DelayedLoadingState extends State<DelayedLoading> {
  Timer? _timer;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    final remaining =
        widget.delay -
        (widget.startedAt == null
            ? Duration.zero
            : DateTime.now().difference(widget.startedAt!));
    _visible = remaining <= Duration.zero;
    if (!_visible)
      _timer = Timer(remaining, () => setState(() => _visible = true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _visible ? widget.child : widget.placeholder;
}
