import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;

import 'wiki_glass.dart';
import 'wiki_motion.dart';
import 'wiki_style.dart';

/// An editor can veto leaving its route. A local menu still gets first refusal
/// on Back, even when the route already had a back button before opening it.
class WikiPopScope extends StatelessWidget {
  const WikiPopScope({
    super.key,
    required this.canPop,
    required this.onPopInvokedWithResult,
    required this.child,
  });
  final bool canPop;
  final PopInvokedWithResultCallback<Object?> onPopInvokedWithResult;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: canPop,
    onPopInvokedWithResult: (didPop, result) {
      final route = ModalRoute.of(context);
      if (!didPop && route != null && route.willHandlePopInternally) {
        route.navigator?.pop();
        return;
      }
      onPopInvokedWithResult(didPop, result);
    },
    child: child,
  );
}

/// A null value can represent an explicit "all" entry, independently of dismissal.
class WikiSelect<T> extends StatefulWidget {
  const WikiSelect({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.label,
    this.caption,
    this.tooltip,
    this.compact = false,
    this.icon,
  });
  final T? value;
  final Map<T?, String> options;
  final ValueChanged<T?>? onChanged;
  final String? label, caption, tooltip;
  final bool compact;
  final IconData? icon;

  @override
  State<WikiSelect<T>> createState() => _WikiSelectState<T>();
}

class _WikiSelectState<T> extends State<WikiSelect<T>> {
  final _controller = MenuController();
  LocalHistoryEntry? _history;
  bool get _open => _history != null;

  // MenuAnchor uses an overlay. Bind it to the current route so Back dismisses
  // the list before it can leave an editor, detail view or dashboard tab.
  void _opened() {
    final entry = LocalHistoryEntry(
      impliesAppBarDismissal: false,
      onRemove: () {
        if (!_open || !mounted) return;
        setState(() => _history = null);
        _controller.close();
      },
    );
    setState(() => _history = entry);
    ModalRoute.of(context)?.addLocalHistoryEntry(entry);
  }

  void _closed() {
    if (!_open || !mounted) return;
    final entry = _history;
    setState(() => _history = null);
    entry?.remove();
  }

  @override
  void dispose() {
    final entry = _history;
    _history = null;
    entry?.remove();
    super.dispose();
  }

  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final enabled = widget.onChanged != null && widget.options.isNotEmpty;
    final radius = context.design.corner(16);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
    );
    final tint = c.primary.withValues(alpha: .12);
    final motion = !WikiMotion.menusOff(context);
    final title = widget.caption ?? widget.options[widget.value] ?? '请选择';
    final screen = MediaQuery.sizeOf(context).isEmpty
        ? MediaQueryData.fromView(View.of(context)).size
        : MediaQuery.sizeOf(context);
    final width = (screen.width - 32).clamp(120.0, 384.0);
    final useGlass = WikiStyle.glass(context, GlassArea.press);
    final arrow = AnimatedRotation(
      duration: motion
          ? context.design.transitions.duration(
              const Duration(milliseconds: 180),
            )
          : Duration.zero,
      curve: Curves.easeOutCubic,
      turns: _open ? .5 : 0,
      child: Icon(
        Icons.expand_more_rounded,
        size: 20,
        color: enabled ? c.primary : c.outline,
      ),
    );
    final content = widget.icon != null
        ? Icon(widget.icon, size: 22)
        : Row(
            mainAxisSize: widget.compact ? MainAxisSize.min : MainAxisSize.max,
            children: [
              Flexible(
                fit: widget.compact ? FlexFit.loose : FlexFit.tight,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.label case final label?)
                      Text(
                        label,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: c.onSurfaceVariant,
                        ),
                      ),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: !enabled
                            ? c.outline
                            : _open
                            ? c.onPrimaryContainer
                            : c.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              arrow,
            ],
          );
    return MenuAnchor(
      controller: _controller,
      crossAxisUnconstrained: false,
      clipBehavior: Clip.antiAlias,
      animated: motion,
      consumeOutsideTap: true,
      alignmentOffset: const Offset(0, 4),
      onOpen: _opened,
      onClose: _closed,
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(c.surfaceContainerHigh),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: WidgetStatePropertyAll(shape),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(5)),
        minimumSize: WidgetStatePropertyAll(Size(math.min(168, width), 0)),
        maximumSize: WidgetStatePropertyAll(
          Size(width, math.max(120, screen.height * .56)),
        ),
      ),
      menuChildren: [
        for (final entry in widget.options.entries)
          MenuItemButton(
            style: ButtonStyle(
              textStyle: WidgetStatePropertyAll(theme.textTheme.bodyMedium),
              minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              ),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    context.design.corner(12),
                  ),
                ),
              ),
              overlayColor: WidgetStateProperty.resolveWith(
                (states) => states.isEmpty ? null : tint,
              ),
              backgroundColor: WidgetStatePropertyAll(
                entry.key == widget.value
                    ? c.primaryContainer
                    : Colors.transparent,
              ),
              foregroundColor: WidgetStatePropertyAll(
                entry.key == widget.value ? c.onPrimaryContainer : c.onSurface,
              ),
            ),
            trailingIcon: entry.key == widget.value
                ? const Icon(Icons.check_rounded, size: 18)
                : null,
            onPressed: !enabled
                ? null
                : () => widget.onChanged?.call(entry.key),
            child: Semantics(
              selected: entry.key == widget.value,
              child: Text(
                entry.value,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
      ],
      builder: (context, controller, child) {
        final trigger = Semantics(
          button: true,
          expanded: _open,
          enabled: enabled,
          value: widget.icon == null ? null : title,
          child: Material(
            color: _open ? c.primaryContainer : c.surfaceContainerHighest,
            shape: shape,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              customBorder: shape,
              highlightColor: tint,
              splashFactory: NoSplash.splashFactory,
              onHighlightChanged: useGlass
                  ? (v) => setState(() => _pressed = v)
                  : null,
              onTap: !enabled
                  ? null
                  : controller.isOpen
                  ? controller.close
                  : () => controller.open(),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (useGlass && _pressed)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: glass.GlassContainer(
                          shape: glass.LiquidRoundedSuperellipse(
                            borderRadius: radius,
                          ),
                          quality: WikiGlass.lensQuality,
                          useOwnLayer: true,
                          settings: glass.LiquidGlassSettings(
                            blur: 0,
                            thickness: 16,
                            lightIntensity: .3,
                            glassColor: tint,
                            shadowElevation: 0,
                          ),
                        ),
                      ),
                    ),
                  Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: EdgeInsets.symmetric(
                      horizontal: widget.compact ? 8 : 12,
                      vertical: widget.compact
                          ? 0
                          : widget.label == null
                          ? 6
                          : 9,
                    ),
                    child: Center(
                      widthFactor: 1,
                      heightFactor: 1,
                      child: content,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        return widget.tooltip == null
            ? trigger
            : Tooltip(message: widget.tooltip!, child: trigger);
      },
    );
  }
}
