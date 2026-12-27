import 'package:flutter/material.dart';

import 'balanced_text.dart';
import 'third_party/flclash_dashboard_edit.dart';
import 'wiki_motion.dart';
import 'wiki_style.dart';

AppBar dashboardEditBar({
  required String title,
  required bool saving,
  required VoidCallback onCancel,
  required VoidCallback onReset,
  required VoidCallback onDone,
}) => AppBar(
  leading: IconButton(
    tooltip: '取消',
    onPressed: onCancel,
    icon: const Icon(Icons.close_rounded),
  ),
  titleSpacing: 0,
  title: FittedBox(fit: BoxFit.scaleDown, child: Text(title)),
  actions: [
    IconButton(
      tooltip: '恢复默认',
      onPressed: onReset,
      icon: const Icon(Icons.restart_alt_rounded),
    ),
    Padding(
      padding: const EdgeInsets.only(right: 12),
      child: FilledButton(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
        onPressed: onDone,
        child: saving
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('完成'),
      ),
    ),
  ],
);

ReorderItemProxyDecorator dashboardEditProxy(bool reduced) => reduced
    ? (child, index, animation) => child
    : (child, index, animation) => AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (context, child) => DashboardEditLift(
          lift: Curves.easeOut.transform(animation.value) * .46,
          child: child!,
        ),
      );

Widget dashboardEditSection(
  BuildContext context, {
  required String name,
  required String title,
  required int index,
  required int seed,
  required bool hidden,
  required bool reduced,
  required AreaColors tones,
  required Animation<double> sway,
  required Animation<double> phase,
  required VoidCallback onPaint,
  required VoidCallback onToggle,
  required Widget child,
  Widget? extra,
}) {
  final theme = Theme.of(context);
  final card = Material(
    color: tones.fill,
    borderRadius: BorderRadius.circular(WikiStyle.classic(context) ? 14 : 24),
    clipBehavior: Clip.antiAlias,
    child: AreaContent(
      tones,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                ReorderableDragStartListener(
                  index: index,
                  key: ValueKey('drag-${name}'),
                  child: Semantics(
                    label: '拖动${title}',
                    child: SizedBox.square(
                      dimension: 40,
                      child: Icon(
                        Icons.drag_handle_rounded,
                        color: tones.muted,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: BalancedText(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      decoration: hidden ? TextDecoration.lineThrough : null,
                      color: hidden ? tones.muted : tones.ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (!hidden && extra != null) extra,
                if (!hidden)
                  IconButton(
                    key: ValueKey('paint-${name}'),
                    tooltip: '${title}配色',
                    icon: const Icon(Icons.palette_outlined, size: 20),
                    onPressed: onPaint,
                  ),
                IconButton(
                  key: ValueKey('toggle-${name}'),
                  tooltip: '${hidden ? '显示' : '隐藏'}${title}',
                  onPressed: onToggle,
                  icon: Icon(
                    hidden
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
          WikiSwap(
            editor: true,
            showSecond: !hidden,
            first: const SizedBox.shrink(),
            second: child,
          ),
        ],
      ),
    ),
  );
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: reduced
        ? card
        : AnimatedBuilder(
            animation: sway,
            child: RepaintBoundary(child: card),
            builder: (context, child) => DashboardEditSway(
              sway: phase,
              seed: seed,
              strength: 1 - sway.value,
              child: child!,
            ),
          ),
  );
}
