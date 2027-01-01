import 'package:flutter/material.dart';

import 'archive_motion.dart';
import 'blog_surface.dart';
import 'wiki_style.dart';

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
