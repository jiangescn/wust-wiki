import 'package:flutter/material.dart';

import 'archive_motion.dart';
import 'balanced_text.dart';
import 'blog_surface.dart';
import 'expressive.dart';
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
    required this.mark,
    super.key,
  }) : onEdit = null,
       onColor = null;

  const HomeToolGroup.edit({
    required this.group,
    required this.layout,
    required this.onEdit,
    required this.onColor,
    super.key,
  }) : open = null,
       mark = null;

  final HomePanel group;
  final HomeLayout layout;
  final _OpenTool? open;
  final WikiPageMark Function(Entry)? mark;
  final ValueChanged<HomeLayout>? onEdit;
  final ValueChanged<Entry>? onColor;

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
      editing: editing,
      requested: editing ? null : layout.columns[group],
      balance: !editing && WikiPageWidth.tablet(context),
      builder: (index, path, corners, width, font) => editing
          ? _ToolEditTile(
              entry: tools[path]!,
              width: width,
              hidden: layout.hiddenTools.contains(path),
              group: group,
              onColor: () => onColor!(tools[path]!),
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
    final original = mark!(entry);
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
      onTap: () => open!(entry, source),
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
    required this.group,
    required this.accepts,
    required this.onDrop,
  });

  final Entry entry;
  final double width;
  final bool hidden;
  final VoidCallback onToggle, onColor;
  final HomePanel group;
  final bool Function(String) accepts;
  final ValueChanged<String> onDrop;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), c = theme.colorScheme;
    final tones = context.design.resolve(
      WikiDesign.tool(entry.path),
      c,
      parent: group == HomePanel.study ? ColorZone.study : ColorZone.life,
      fill: c.surfaceContainerLowest,
    );
    final label = BalancedText(
      entry.label,
      maxLines: 2,
      style: theme.textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w700,
        color: tones.ink,
      ),
    );
    final grip = SizedBox(
      width: 44,
      height: 52,
      child: Icon(Icons.drag_indicator, size: 21, color: tones.muted),
    );
    return DragTarget<String>(
      onWillAcceptWithDetails: (d) => accepts(d.data),
      onAcceptWithDetails: (d) => onDrop(d.data),
      builder: (context, accepted, rejected) => Material(
        color: tones.fill,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: accepted.isEmpty
              ? BorderSide.none
              : BorderSide(color: c.primary, width: 2),
        ),
        child: Row(
          children: [
            Draggable<String>(
              data: entry.path,
              maxSimultaneousDrags: 1,
              feedback: Material(
                color: tones.fill,
                elevation: 5,
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: width,
                  height: 52,
                  child: Row(
                    children: [
                      grip,
                      Expanded(child: label),
                    ],
                  ),
                ),
              ),
              childWhenDragging: const SizedBox(width: 44, height: 52),
              child: Semantics(
                label: '拖动${entry.label}',
                child: SizedBox(
                  key: ValueKey('drag-${entry.path}'),
                  child: grip,
                ),
              ),
            ),
            Expanded(
              child: Tooltip(
                message: '${hidden ? "显示" : "隐藏"}${entry.label}',
                child: InkWell(
                  key: ValueKey('toggle-${entry.path}'),
                  onTap: onToggle,
                  onLongPress: onColor,
                  child: SizedBox(
                    height: 52,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: hidden
                          ? BalancedText(
                              entry.label,
                              maxLines: 2,
                              style: theme.textTheme.titleSmall?.copyWith(
                                decoration: TextDecoration.lineThrough,
                                color: tones.muted,
                              ),
                            )
                          : label,
                    ),
                  ),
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
