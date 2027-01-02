import 'package:flutter/material.dart';

import 'archive_motion.dart';
import 'blog_surface.dart';
import 'expressive.dart';
import 'dashboard_edit.dart';
import 'home_layout.dart';
import 'responsive_layout.dart';
import 'tool_grid.dart';
import 'wiki_page.dart';
import 'wiki_style.dart';

export 'tool_grid.dart';

typedef _OpenTool = void Function(Entry entry, WikiPageMark source);

/// Both modes render the same tool list. A tool has one canonical route,
/// one group and a stable path used for visibility, ordering and colors.
class HomeToolGroup extends StatelessWidget {
  static List<Entry> entries(HomePanel group) => homeTools[group] ?? const [];
  static bool visible(HomePanel group, HomeLayout layout) =>
      !homeTools.containsKey(group) ||
      entries(group).any((tool) => !layout.hiddenTools.contains(tool.path));

  const HomeToolGroup({
    required this.group,
    required this.layout,
    required this.open,
    this.showHeading = true,
    required this.mark,
    super.key,
  }) : onEdit = null,
       onColor = null;

  const HomeToolGroup.edit({
    required this.group,
    required this.layout,
    required this.onEdit,
    required this.onColor,
    required this.mark,
    super.key,
  }) : open = null,
       showHeading = false;

  final HomePanel group;
  final bool showHeading;
  final HomeLayout layout;
  final _OpenTool? open;
  final WikiPageMark Function(Entry) mark;
  final ValueChanged<HomeLayout>? onEdit;
  final void Function(BuildContext, Entry)? onColor;

  @override
  Widget build(BuildContext context) {
    final classic = WikiStyle.classic(context);
    final tools = {
      for (final entry in entries(group))
        if (onEdit != null || !layout.hiddenTools.contains(entry.path))
          entry.path: entry,
    };
    final ordered = layout.ordered(tools.keys);
    final editing = onEdit != null;

    final tiles = WikiToolGrid<String>(
      items: ordered,
      requested: layout.columns[group],
      balance: WikiPageWidth.tablet(context),
      builder: (index, path, corners, width, font) => editing
          ? _ToolEditTile(
              entry: tools[path]!,
              width: width,
              hidden: layout.hiddenTools.contains(path),
              child: _tile(
                context,
                tools[path]!,
                corners,
                classic,
                width,
                font,
              ),
              onColor: (anchor) => onColor!(anchor, tools[path]!),
              onToggle: () => onEdit!(layout.toggleTool(path)),
              accepts: (from) => from != path && tools.containsKey(from),
              onDrop: (from) =>
                  onEdit!(layout.moveTool(from, path, tools.keys)),
            )
          : ArchivePart.staggered(
              index,
              child: _tile(
                context,
                tools[path]!,
                corners,
                classic,
                width,
                font,
              ),
            ),
    );
    if (editing) return tiles;
    if (!showHeading) return ContentReveal.sequence(tiles);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(classic ? 0 : 4, 16, 0, 8),
          child: ArchivePart(child: _heading(context, group.title)),
        ),
        ContentReveal.sequence(tiles),
      ],
    );
  }

  Widget _tile(
    BuildContext context,
    Entry entry,
    BorderRadius corners,
    bool classic,
    double width,
    double font,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final design = context.design;
    final original = mark(entry);
    final tone = design.resolve(
      WikiDesign.tool(entry.path),
      colors,
      parent: group == HomePanel.study ? ColorZone.study : ColorZone.life,
      fill: classic
          ? Color.alphaBlend(
              blogTint(context, original.hue).withValues(alpha: .07),
              colors.surface,
            )
          : colors.panel,
      ink: colors.onSurface,
    );
    final source = tone.accentChanged
        ? WikiPageMark(
            entry.path,
            entry.icon,
            hue: original.hue,
            face: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: tone.tint,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(entry.icon, color: tone.onTint, size: 22),
            ),
          )
        : original;
    return WikiToolTile(
      source: source,
      caption: entry.label,
      stacked:
          WikiPageWidth.tablet(context) &&
          MediaQuery.sizeOf(context).height >= 700 &&
          layout.columns[group] != 1 &&
          font <= 18,
      tone: tone,
      corners: corners,
      width: width,
      font: font,
      onTap: () => open?.call(entry, source),
    );
  }
}

class _ToolEditTile extends StatelessWidget {
  const _ToolEditTile({
    required this.entry,
    required this.width,
    required this.hidden,
    required this.onToggle,
    required this.onColor,
    required this.accepts,
    required this.onDrop,
    required this.child,
  });
  final Entry entry;
  final double width;
  final bool hidden;
  final VoidCallback onToggle;
  final ValueChanged<BuildContext> onColor;
  final bool Function(String) accepts;
  final ValueChanged<String> onDrop;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final progress = DashboardMorph.progressOf(context);
    final face = HeroMode(
      enabled: false,
      child: IgnorePointer(child: ExcludeFocus(child: child)),
    );
    return DragTarget<String>(
      onWillAcceptWithDetails: (d) => accepts(d.data),
      onAcceptWithDetails: (d) => onDrop(d.data),
      builder: (context, accepted, rejected) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: accepted.isEmpty
              ? null
              : Border.all(color: colors.primary, width: 2),
        ),
        child: Stack(
          children: [
            AnimatedBuilder(
              animation: progress,
              builder: (context, child) => Padding(
                padding: EdgeInsets.only(top: 14 * progress.value),
                child: child,
              ),
              child: LongPressDraggable<String>(
                key: ValueKey('drag-${entry.path}'),
                data: entry.path,
                maxSimultaneousDrags: 1,
                feedback: Material(
                  color: Colors.transparent,
                  child: SizedBox(width: width, child: face),
                ),
                childWhenDragging: Opacity(opacity: .26, child: face),
                child: Semantics(
                  button: true,
                  label: '${hidden ? '显示' : '编辑'}${entry.label}',
                  hint: '长按拖动排序',
                  child: GestureDetector(
                    key: ValueKey('edit-${entry.path}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: hidden ? onToggle : () => onColor(context),
                    child: Opacity(opacity: hidden ? .42 : 1, child: face),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 0,
              top: 0,
              child: FadeTransition(
                opacity: progress,
                child: DashboardAction(
                  key: ValueKey('toggle-${entry.path}'),
                  small: true,
                  label: '${hidden ? '显示' : '隐藏'}${entry.label}',
                  icon: hidden ? Icons.add_rounded : Icons.remove_rounded,
                  onTap: onToggle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _heading(BuildContext context, String title) => Semantics(
  header: true,
  child: ArchiveText(
    title,
    style:
        (WikiStyle.classic(context)
                ? Theme.of(context).textTheme.titleMedium
                : Theme.of(context).textTheme.titleLarge)
            ?.copyWith(fontWeight: FontWeight.w800),
  ),
);
