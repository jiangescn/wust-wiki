import 'balanced_text.dart';

import 'package:flutter/material.dart';

import 'home_layout.dart';
import 'responsive_layout.dart';
import 'archive_motion.dart';
import 'blog_surface.dart';
import 'expressive.dart';
import 'wiki_style.dart';
import 'wiki_page.dart';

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

/// The same connected tiles are used for home tools and in-page actions.
class WikiToolGrid<T> extends StatelessWidget {
  const WikiToolGrid({
    required this.items,
    required this.builder,
    this.editing = false,
    this.balance = false,
    this.requested,
    super.key,
  });
  final List<T> items;
  final bool editing, balance;
  final int? requested;
  final Widget Function(
    int index,
    T item,
    BorderRadius corners,
    double width,
    double font,
  )
  builder;

  @override
  Widget build(BuildContext context) {
    final classic = WikiStyle.classic(context);
    return LayoutBuilder(
      builder: (context, bounds) {
        final font = MediaQuery.textScalerOf(context).scale(15);
        final gap = editing ? 8.0 : context.design.spacing(classic ? 8 : 4);
        final minWidth = editing ? 6 * font + 48 : 4 * font + 78;
        final autoColumns =
            bounds.maxWidth >= 680 && bounds.maxWidth >= 4 * minWidth + 3 * gap
            ? 4
            : !editing && bounds.maxWidth >= 3 * minWidth + 2 * gap
            ? 3
            : bounds.maxWidth >= 2 * minWidth + gap
            ? 2
            : 1;
        // Use a stacked icon and label for dense grids. At large text sizes
        // reduce the column count before the last character can wrap.
        final maxColumns = ((bounds.maxWidth + gap) / (4 * font + 12 + gap))
            .floor()
            .clamp(1, 4);
        final columns =
            requested?.clamp(1, maxColumns) ??
            (balance && autoColumns == 3 && items.length == 4
                ? 2
                : autoColumns);
        final lastCount = items.length % columns;
        // Custom column counts keep their exact grid. In the automatic
        // tablet grid share the remaining width between the final tools.
        double widthFor(int index) {
          final partial =
              balance && requested == null && index >= items.length - lastCount;
          final count = partial ? lastCount : columns;
          return (bounds.maxWidth - (count - 1) * gap) / count - .01;
        }

        BorderRadius corners(int i) {
          if (classic || editing)
            return BorderRadius.circular(context.design.corner(14));
          final outer = Radius.circular(context.design.corner(26)),
              inner = Radius.circular(context.design.corner(7, max: 7));
          final first = i < columns,
              last = i ~/ columns == (items.length - 1) ~/ columns;
          final left = i % columns == 0,
              right = i % columns == columns - 1 || i == items.length - 1;
          return BorderRadius.only(
            topLeft: first && left ? outer : inner,
            topRight: first && right ? outer : inner,
            bottomLeft: last && left ? outer : inner,
            bottomRight: last && right ? outer : inner,
          );
        }

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (index, item) in items.indexed)
              SizedBox(
                key: ValueKey('tool-$item'),
                width: widthFor(index),
                child: builder(
                  index,
                  item,
                  corners(index),
                  widthFor(index),
                  font,
                ),
              ),
          ],
        );
      },
    );
  }
}

class WikiToolTile extends StatelessWidget {
  const WikiToolTile({
    required this.source,
    required this.caption,
    this.stacked = false,
    required this.tone,
    required this.corners,
    required this.width,
    required this.font,
    required this.onTap,
    super.key,
  });
  final Widget source;
  final String caption;
  final bool stacked;
  final AreaColors tone;
  final BorderRadius corners;
  final double width, font;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final classic = WikiStyle.classic(context);
    final design = context.design;
    // Pick one layout for the whole group, including the shorter labels.
    final inline = !stacked && width >= 4 * font + 78;
    final trailing = width >= caption.length * font + 94;
    return Material(
      color: tone.fill,
      shape: RoundedRectangleBorder(
        borderRadius: corners,
        side: classic
            ? BorderSide(color: colors.outlineVariant)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: WikiPress(
        onTap: onTap,
        child: !inline
            ? Padding(
                padding: EdgeInsets.symmetric(
                  vertical: stacked ? design.spacing(16) : 12,
                  horizontal: 4,
                ),
                child: Column(
                  children: [
                    source,
                    const SizedBox(height: 6),
                    ArchiveText(
                      caption,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style:
                          (stacked
                                  ? theme.textTheme.titleSmall
                                  : theme.textTheme.labelLarge)
                              ?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: tone.ink,
                              ),
                    ),
                  ],
                ),
              )
            : ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: design.spacing(classic ? 62 : 68),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: classic ? 10 : 12,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      source,
                      SizedBox(width: classic ? 8 : 10),
                      Expanded(
                        child: ArchiveText(
                          caption,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: classic ? null : 15,
                            color: tone.ink,
                          ),
                        ),
                      ),
                      if (classic && trailing)
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: tone.muted,
                        ),
                    ],
                  ),
                ),
              ),
      ),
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
