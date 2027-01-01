import 'dart:async';

import 'package:flutter/material.dart';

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

/// Reserve the label's natural size even during a slow request.
class BusyLabel extends StatelessWidget {
  const BusyLabel({
    required this.busy,
    required this.message,
    required this.child,
    super.key,
  });
  final bool busy;
  final String message;
  final Widget child;

  @override
  Widget build(BuildContext context) => !busy
      ? child
      : DelayedLoading(
          placeholder: child,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Opacity(opacity: 0, child: child),
              Positioned.fill(
                child: Center(
                  child: SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      semanticsLabel: message,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
}
