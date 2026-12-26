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
class WeekMenuHost extends StatefulWidget {
  const WeekMenuHost({super.key, required this.child});
  final Widget child;

  @override
  State<WeekMenuHost> createState() => _WeekMenuHostState();
}

class _WeekMenuHostState extends State<WeekMenuHost> {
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

/// One list of actions for both renderers. The caller still owns dialogs,
/// navigation and any changes to the timetable.
class WeekMenu extends StatelessWidget {
  const WeekMenu({
    super.key,
    required this.campus,
    required this.canClear,
    required this.canExport,
    this.canCustomize = true,
    required this.onSelected,
  });
  final String campus;
  final bool canClear, canExport, canCustomize;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final choices = <String, String>{
      'huangjiahu': '黄家湖校区作息',
      'qingshan': '青山校区作息',
      if (canCustomize) 'style': '课表样式',
      if (canExport) 'export': '导出原始课表',
      if (canClear) 'clear': '清除教务缓存',
    };
    bool isCampus(String id) => id == 'huangjiahu' || id == 'qingshan';
    if (!WikiStyle.glass(context) ||
        context.design.transitions.menuEffect != MenuEffect.merge) {
      return PopupMenuButton<String>(
        popUpAnimationStyle: WikiMotion.menuStyle(context),
        tooltip: '课表设置',
        onSelected: onSelected,
        itemBuilder: (_) => [
          for (final e in choices.entries)
            if (isCampus(e.key))
              CheckedPopupMenuItem(
                value: e.key,
                checked: campus == e.key,
                child: Text(e.value),
              )
            else
              PopupMenuItem(value: e.key, child: Text(e.value)),
        ],
      );
    }

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final font = theme.textTheme.bodyMedium;
    final items = [
      for (final e in choices.entries)
        popup.PopupMenuItem(
          label: e.value,
          glyph: switch (e.key) {
            'clear' => prism.Glyphs.close,
            'export' => prism.Glyphs.copy,
            _ => campus == e.key ? prism.Glyphs.check : prism.Glyphs.picker,
          },
          danger: e.key == 'clear',
          checked: isCampus(e.key) ? campus == e.key : null,
          onPressed: () {
            if (context.mounted && ModalRoute.isCurrentOf(context) == true) {
              onSelected(e.key);
            }
          },
        ),
    ];

    // FlClash's overflow control uses a Prism IconButton inside PopupAnchor.
    // The Material palette is scoped to this control and its own popup route.
    return prism.Theme(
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
          onRoute: context
              .findAncestorStateOfType<_WeekMenuHostState>()
              ?.follow,
          targetBuilder: (open) => Tooltip(
            message: '课表设置',
            triggerMode: TooltipTriggerMode.manual,
            excludeFromSemantics: true,
            child: Semantics(
              container: true,
              button: true,
              identifier: 'week-menu-trigger',
              label: '课表设置',
              onTap: open,
              excludeSemantics: true,
              child: prism.IconButton(
                onPressed: open,
                icon: const prism.BarItemGlyph(
                  child: prism.GlyphIcon(prism.Glyphs.more),
                ),
              ),
            ),
          ),
          popupBuilder: (_) => popup.PopupMenu(items: items),
        ),
      ),
    );
  }
}
