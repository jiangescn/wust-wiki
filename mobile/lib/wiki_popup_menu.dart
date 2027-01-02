import 'package:flutter/material.dart';
import 'package:prism_ui/bar_item_presence.dart' as prism;
import 'package:prism_ui/common_button.dart' as prism;
import 'package:prism_ui/icons/icons.dart' as prism;
import 'package:prism_ui/liquid_glass.dart' as prism;
import 'package:prism_ui/navigation_dock.dart' as prism;
import 'package:prism_ui/theme_data.dart' as prism;

import 'third_party/prism_popup.dart' as popup;
import 'wiki_style.dart';
import 'wiki_motion.dart';

/// The backdrop and the popup route are siblings in the same Navigator.
/// Keep this host out of the compositing path on other pages. The menu's
/// flat resting card has no pane, so the host takes no idle snapshots.
class WikiPopupHost extends StatefulWidget {
  const WikiPopupHost({super.key, required this.child});
  final Widget child;

  @override
  State<WikiPopupHost> createState() => _WikiPopupHostState();
}

class _WikiPopupHostState extends State<WikiPopupHost> {
  popup.AnchoredPopupRoute<void>? active;
  void follow(popup.AnchoredPopupRoute<void> route) {
    setState(() => active = route);
    route.completed.whenComplete(() {
      if (mounted && active == route) setState(() => active = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final enabled = WikiStyle.glass(context);
    return prism.LiquidGlassScope(
      enabled: enabled,
      child: prism.LiquidGlassHost(
        enabled: enabled && active != null,
        child: widget.child,
      ),
    );
  }
}

class WikiMenuAction<T extends Object> {
  const WikiMenuAction(
    this.label,
    T this.value, {
    this.checked,
    this.icon,
    this.danger = false,
    this.subtitle,
  }) : children = const [];
  const WikiMenuAction.submenu(
    this.label,
    this.children, {
    this.subtitle,
    this.icon,
  }) : value = null,
       danger = false,
       checked = null;
  final String label;
  final T? value;
  final String? subtitle;
  final IconData? icon;
  final bool? checked;
  final bool danger;
  final List<WikiMenuAction<T>> children;
}

/// A single action tree drives both the Prism and accessible Material renderers.
class WikiPopupMenu<T extends Object> extends StatelessWidget {
  const WikiPopupMenu({
    required this.actions,
    required this.onSelected,
    required this.tooltip,
    this.identifier = '',
    this.trigger,
    this.glass = true,
    super.key,
  });
  final List<WikiMenuAction<T>> actions;
  final ValueChanged<T> onSelected;
  final String tooltip, identifier;
  final Widget? trigger;
  final bool glass;

  @override
  Widget build(BuildContext context) {
    if (!WikiStyle.glass(context) ||
        context.design.transitions.menuEffect != MenuEffect.merge) {
      return PopupMenuButton<T>(
        tooltip: tooltip,
        popUpAnimationStyle: WikiMotion.menuStyle(context),
        borderRadius: BorderRadius.circular(context.design.corner(12)),
        clipBehavior: Clip.antiAlias,
        onSelected: onSelected,
        itemBuilder: (_) => [
          _MenuTree<T>(actions, WikiMotion.menusOff(context)),
        ],
        child: trigger,
      );
    }
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final font = theme.textTheme.bodyMedium;
    popup.PopupMenuItem render(WikiMenuAction<T> item) => popup.PopupMenuItem(
      label: item.label,
      subtitle: item.subtitle,
      icon: item.icon,
      glyph: item.icon != null
          ? null
          : item.danger
          ? prism.Glyphs.close
          : item.checked == true
          ? prism.Glyphs.check
          : prism.Glyphs.picker,
      checked: item.checked,
      danger: item.danger,
      subItems: item.children.map(render).toList(),
      onPressed: item.value == null
          ? null
          : () {
              if (context.mounted && ModalRoute.isCurrentOf(context) == true)
                onSelected(item.value as T);
            },
    );
    final items = actions.map(render).toList();
    // FlClash's overflow control uses a Prism IconButton inside PopupAnchor.
    // The Material palette is scoped to this control and its own popup route.
    return prism.LiquidGlassScope(
      enabled: glass,
      child: prism.Theme(
        data: prism.ThemeData(
          colorScheme: prism.Theme.of(context).colorScheme.copyWith(
            brightness: colors.brightness,
            primary: colors.primary,
            error: colors.error,
            surface: colors.surface,
            surfaceBright: colors.surfaceContainerHigh,
            surfaceContainer: colors.surfaceContainer,
            surfaceContainerHigh: colors.surfaceContainerHigh,
            onSurface: colors.onSurface,
            onSurfaceVariant: colors.onSurfaceVariant,
            shadow: colors.shadow,
          ),
          fontFamily: font?.fontFamily,
          fontFamilyFallback: font?.fontFamilyFallback,
        ),
        child: prism.ElasticPress(
          child: popup.PopupAnchor(
            speed: context.design.transitions.speed,
            onRoute: !glass
                ? null
                : context
                      .findAncestorStateOfType<_WikiPopupHostState>()
                      ?.follow,
            targetBuilder: (open) => Tooltip(
              message: tooltip,
              triggerMode: TooltipTriggerMode.manual,
              excludeFromSemantics: true,
              child: Semantics(
                container: true,
                button: true,
                identifier: identifier,
                label: tooltip,
                onTap: open,
                excludeSemantics: true,
                child: trigger == null
                    ? prism.IconButton(
                        onPressed: open,
                        icon: const prism.BarItemGlyph(
                          child: prism.GlyphIcon(prism.Glyphs.more),
                        ),
                      )
                    : InkWell(
                        onTap: open,
                        borderRadius: BorderRadius.circular(10),
                        child: trigger,
                      ),
              ),
            ),
            popupBuilder: (_) => prism.LiquidGlassScope(
              enabled: glass,
              child: popup.PopupMenu(items: items),
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuTree<T extends Object> extends PopupMenuEntry<T> {
  const _MenuTree(this.actions, this.instant);
  final List<WikiMenuAction<T>> actions;
  final bool instant;
  @override
  double get height => kMinInteractiveDimension * actions.length;
  @override
  bool represents(T? value) => false;
  @override
  State<_MenuTree<T>> createState() => _MenuTreeState<T>();
}

class _MenuTreeState<T extends Object> extends State<_MenuTree<T>> {
  final path = <WikiMenuAction<T>>[];
  void back() => setState(() => path.removeLast());
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final level = path.lastOrNull;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(context.design.corner(12)),
    );
    Widget row(WikiMenuAction<T> item, {bool header = false}) {
      final checked = item.checked == true && !header;
      final color = item.danger
          ? c.error
          : checked
          ? c.onPrimaryContainer
          : c.onSurface;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        child: Material(
          shape: shape,
          clipBehavior: Clip.antiAlias,
          color: checked ? c.primaryContainer : Colors.transparent,
          child: InkWell(
            customBorder: shape,
            highlightColor: c.primary.withValues(alpha: .12),
            onTap: header
                ? back
                : item.children.isNotEmpty
                ? () => setState(() => path.add(item))
                : item.value == null
                ? null
                : () => Navigator.of(context).pop(item.value),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    if (header)
                      const Icon(Icons.chevron_left_rounded)
                    else if (item.icon != null) ...[
                      Icon(item.icon, color: color, size: 21),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.label,
                            style: TextStyle(
                              color: color,
                              fontWeight: header
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                          if (item.subtitle case final subtitle?)
                            Text(
                              subtitle,
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                        ],
                      ),
                    ),
                    if (checked)
                      Icon(Icons.check_rounded, color: color, size: 18),
                    if (!header && item.children.isNotEmpty)
                      const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final rows = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (level != null) row(level, header: true),
        for (final item in level?.children ?? widget.actions) row(item),
      ],
    );
    return PopScope<T>(
      canPop: level == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && path.isNotEmpty) back();
      },
      child: widget.instant
          ? rows
          : AnimatedSize(
              duration: WikiMotion.enter,
              alignment: Alignment.topRight,
              child: rows,
            ),
    );
  }
}
