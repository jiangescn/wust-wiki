import 'package:flutter/material.dart';

/// Bound reading measures without adding a scrollable or changing the
/// identity of its child when the window is resized.
class WikiPageWidth extends StatelessWidget {
  const WikiPageWidth({
    required this.child,
    this.maxWidth = reading,
    super.key,
  });

  static const reading = 864.0;
  static const dashboard = 1360.0;
  static const form = 680.0;

  final double maxWidth;
  final Widget child;

  static bool wide(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.width >= 840 &&
        (size.width > size.height || size.width >= 1000);
  }

  /// Leave short phone landscapes, multi-window and large text on the
  /// compact paths. Budget enough room for both useful panes, including
  /// their type and touch targets, rather than using device orientation alone.
  static bool tablet(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.width > size.height &&
        size.width >= 900 &&
        size.height >= 560 &&
        MediaQuery.textScalerOf(context).scale(16) * 54 <=
            size.width.clamp(0, dashboard);
  }

  /// Room for result cards and controls. Articles and single-purpose forms
  /// keep their own reading measure.
  static double results(BuildContext context, {double compact = reading}) =>
      tablet(context) ? dashboard : compact;

  static bool split(BuildContext context) =>
      wide(context) &&
      MediaQuery.textScalerOf(context).scale(16) * 44 <=
          MediaQuery.sizeOf(context).width.clamp(0, dashboard);

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}

/// Read down the first column, then the second. The parent owns scrolling,
/// so a long timetable never leaves a gap above the adjacent tool groups.
class WikiColumns extends StatelessWidget {
  const WikiColumns({
    required this.children,
    this.leadingFlex = 1,
    this.trailingFlex = 1,
    super.key,
  }) : assert(children.length >= 2);

  final List<Widget> children;
  final int leadingFlex, trailingFlex;

  @override
  Widget build(BuildContext context) {
    final split = (children.length + 1) ~/ 2;
    Widget column(int flex, List<Widget> panels) => Expanded(
      flex: flex,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: panels,
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        column(leadingFlex, children.sublist(0, split)),
        const SizedBox(width: 20),
        column(trailingFlex, children.sublist(split)),
      ],
    );
  }
}

/// Two cards share the height of the taller card. Table measures with the
/// actual column widths, so wrapping, dynamic type and meter lists can grow.
class WikiPanelPair extends StatelessWidget {
  const WikiPanelPair({
    required this.first,
    required this.second,
    this.gap = 12,
    this.leadingFlex = 1,
    this.trailingFlex = 1,
    super.key,
  });
  final Widget first, second;
  final double gap, leadingFlex, trailingFlex;

  @override
  Widget build(BuildContext context) => Table(
    defaultVerticalAlignment: TableCellVerticalAlignment.intrinsicHeight,
    columnWidths: {
      0: FlexColumnWidth(leadingFlex),
      1: FixedColumnWidth(gap),
      2: FlexColumnWidth(trailingFlex),
    },
    children: [
      TableRow(children: [first, const SizedBox.shrink(), second]),
    ],
  );
}

/// The filters and results share one scroll position. A reverse drag brings
/// search back into reach even when the IME leaves room for only a single row.
class WikiSearchView extends StatefulWidget {
  const WikiSearchView({
    required this.header,
    required this.slivers,
    required this.filter,
    super.key,
  });
  final Widget header;
  final List<Widget> slivers;
  final Object filter;
  @override
  State<WikiSearchView> createState() => _WikiSearchViewState();
}

class _WikiSearchViewState extends State<WikiSearchView> {
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(WikiSearchView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filter != widget.filter &&
        _scroll.hasClients &&
        _scroll.offset > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients && _scroll.offset > 0)
          _scroll.jumpTo(0);
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomScrollView(
    controller: _scroll,
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    slivers: [
      SliverFloatingHeader(
        child: Material(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: widget.header,
        ),
      ),
      ...widget.slivers,
    ],
  );
}

/// Summary and details share the outer scroll view. A stable Flex keeps form
/// fields, focus and draft state mounted across resize and rotation.
class WikiSections extends StatelessWidget {
  const WikiSections({
    required this.first,
    required this.second,
    this.firstFlex = 1,
    this.secondFlex = 1,
    this.searchFilters = false,
    this.compactGap = 12,
    this.gap = 20,
    super.key,
  });

  final Widget first;
  final Widget? second;
  final int firstFlex, secondFlex;
  final bool searchFilters;
  final double compactGap, gap;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final split =
        second != null &&
        (WikiPageWidth.tablet(context) ||
            (searchFilters &&
                size.width > size.height &&
                size.width.clamp(0, WikiPageWidth.reading) >=
                    MediaQuery.textScalerOf(context).scale(16) * 38));
    return Flex(
      direction: split ? Axis.horizontal : Axis.vertical,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: split
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: split ? firstFlex : 0, child: first),
        if (second case final content?) ...[
          SizedBox(
            width: split ? gap : null,
            height: split ? null : compactGap,
          ),
          Expanded(flex: split ? secondFlex : 0, child: content),
        ],
      ],
    );
  }
}

/// Index in reading order, building only the requested row of a long list.
/// Each row takes the natural height of its tallest child, including at
/// larger font sizes. No fixed grid aspect ratio or nested scroll view.
class WikiResultRows {
  WikiResultRows(BuildContext context, this.count, {int maxColumns = 2})
    : columns = count < 2 || !WikiPageWidth.tablet(context)
          ? 1
          : maxColumns >= 3 &&
                count >= 3 &&
                MediaQuery.textScalerOf(context).scale(16) * 66 <=
                    MediaQuery.sizeOf(context).width
                        .clamp(0, WikiPageWidth.dashboard)
          ? 3
          : 2;

  final int count, columns;
  int get length => (count + columns - 1) ~/ columns;

  Widget row(int index, Widget Function(int) item) {
    if (columns == 1) return item(index);
    final start = index * columns;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = start; i < start + columns; i++) ...[
          if (i > start) const SizedBox(width: 14),
          Expanded(child: i < count ? item(i) : const SizedBox.shrink()),
        ],
      ],
    );
  }

  Widget sliver(IndexedWidgetBuilder itemBuilder) => SliverList.builder(
    itemCount: length,
    itemBuilder: (context, i) => row(i, (index) => itemBuilder(context, index)),
  );

  static List<Widget> group(
    BuildContext context,
    List<Widget> items, {
    int maxColumns = 2,
  }) {
    final rows = WikiResultRows(context, items.length, maxColumns: maxColumns);
    if (rows.columns == 1) return items;
    return [for (int i = 0; i < rows.length; i++) rows.row(i, (j) => items[j])];
  }
}

/// A short form sits slightly above centre on tablets. A tall form scrolls
/// from the top when the keyboard opens, without replacing its focus tree.
class WikiFormList extends StatelessWidget {
  const WikiFormList({
    required this.children,
    required this.padding,
    this.keyboardDismissBehavior,
    super.key,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior;

  @override
  Widget build(BuildContext context) {
    final tablet = WikiPageWidth.tablet(context);
    return LayoutBuilder(
      builder: (_, bounds) => SingleChildScrollView(
        keyboardDismissBehavior: keyboardDismissBehavior,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: tablet ? bounds.maxHeight : 0),
          child: Align(
            alignment: const Alignment(0, -.3),
            child: Padding(
              padding: padding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: children,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
