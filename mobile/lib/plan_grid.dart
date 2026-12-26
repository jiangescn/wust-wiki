import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

import 'balanced_text.dart';
import 'training_plan.dart';
import 'wiki_motion.dart';

// Keep the first contact available for native TableView scrolling. As soon
// as the second finger lands, win any pending arenas (including cell taps).
// A parent Listener also sees contacts whose initial drag already won.
class _Pinch extends OneSequenceGestureRecognizer {
  late bool Function() hasContact;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    if (hasContact()) resolve(GestureDisposition.accepted);
  }

  @override
  void handleEvent(PointerEvent event) =>
      stopTrackingIfPointerNoLongerDown(event);

  @override
  void didStopTrackingLastPointer(int pointer) =>
      resolve(GestureDisposition.rejected);

  @override
  String get debugDescription => 'pinch table';
}

/// The scrollable grid lives in unscaled document units. Only its viewport
/// and paint transform change while zooming. Text, focus and touch bounds all
/// use the same transform, including the frozen row and column.
class PlanGrid extends StatefulWidget {
  const PlanGrid({
    super.key,
    required this.table,
    required this.rows,
    this.vertical,
    this.horizontal,
  });

  final PlanTable table;
  final List<List<String>> rows;
  final ScrollController? vertical, horizontal;

  @override
  State<PlanGrid> createState() => _PlanGridState();
}

class _PlanGridState extends State<PlanGrid> {
  static const minZoom = .1, maxZoom = 2.6;
  late final vertical = widget.vertical ?? ScrollController();
  late final horizontal = widget.horizontal ?? ScrollController();
  final zoom = ValueNotifier(1.0);
  final contacts = <int, Offset>{};
  double? pinnedWidth;
  double startZoom = 1, startDistance = 1;
  Offset anchor = Offset.zero;
  bool multiTouch = false;

  PlanTable get table => widget.table;
  List<List<String>> get rows => widget.rows;

  @override
  void dispose() {
    zoom.dispose();
    if (widget.vertical == null) vertical.dispose();
    if (widget.horizontal == null) horizontal.dispose();
    super.dispose();
  }

  void details(BuildContext context, List<String> row, int index) {
    final type = Theme.of(context).textTheme;
    final title = table.isCourses ? table.value(row, table.name) : '';
    showWikiSheet<void>(
      context,
      (context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SelectableText(
                title.isEmpty ? '第 $index 行' : title,
                style: type.titleLarge,
              ),
              const SizedBox(height: 16),
              for (final column in table.order)
                if (column != table.name && table.cell(row, column).isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 2,
                          child: BalancedText(
                            table.columns[column],
                            style: type.labelLarge,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 4,
                          child: SelectableText(
                            table.value(row, column),
                            style: type.bodyLarge,
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final order = table.order;
    if (order.isEmpty) return const SizedBox.shrink();
    final base = MediaQuery.textScalerOf(context).scale(14);
    final scale = base / 14;
    final headHeight = math.max(42.0, base * 1.65 + 12);
    final rowHeight = math.max(52.0, base * 2.86 + 12);
    const hPad = 7.0;
    final course = table.isCourses;
    final totals = [for (final row in rows) table.summary(row)];
    return LayoutBuilder(
      builder: (context, viewport) {
        final size = viewport.biggest;
        final screen = size.width;
        if (size.height < headHeight + 8 || screen < 56)
          return const SizedBox.shrink();
        final minWidth = math.min(screen * .29, math.max(54.0, base * 2 + 12));
        final maxWidth = math.max(minWidth, math.min(screen * .65, 360.0));
        final defaultWidth = math.min(
          screen * (.31 + .09 * (scale - 1).clamp(0, 1)),
          base * 9.3 + 8,
        );
        final nameWidth = (pinnedWidth ?? defaultWidth).clamp(
          minWidth,
          maxWidth,
        );
        final limit = math.min(
          maxZoom,
          math.min(screen * .78 / nameWidth, (size.height - 6) / headHeight),
        );
        double effective(double value) =>
            value.clamp(minZoom, limit).toDouble();
        double width(int col) {
          if (col == 0) return nameWidth;
          if (!course) return 148.0 * scale;
          final title = table.columns[order[col]];
          final n = switch (title) {
            '学分' => 2.6,
            '开设学期' => 4.0,
            '完成情况' => 5.5,
            '课程编号' || '课程体系' || '选课组' || '课程性质' => 8.0,
            _ => 5.0,
          };
          return math.max(n, math.min(12, title.length)) * base + hPad * 2;
        }

        final widths = List.generate(order.length, width);
        final docWidth = widths.fold<double>(0, (a, b) => a + b);
        final docHeight = headHeight + rowHeight * rows.length;
        Offset scroll() => Offset(
          horizontal.hasClients ? horizontal.offset : 0,
          vertical.hasClients ? vertical.offset : 0,
        );

        void resize(double value, Offset target, {bool reset = false}) {
          final z = effective(value);
          final w = docWidth + (reset ? defaultWidth - nameWidth : 0);
          void move(ScrollController controller, double offset, double extent) {
            if (!controller.hasClients) return;
            final position = controller.position;
            final next = offset.clamp(0.0, math.max(0.0, extent)).toDouble();
            if ((next - position.pixels).abs() > .001) controller.jumpTo(next);
          }

          // Use the next viewport bounds now, never jump in a later frame.
          move(horizontal, target.dx, w - screen / z);
          move(vertical, target.dy, docHeight - size.height / z);
          if (reset && pinnedWidth != null) setState(() => pinnedWidth = null);
          zoom.value = z;
        }

        void adjust(double delta) {
          final z = effective(zoom.value);
          resize(((z * 10).round() + delta) / 10, scroll());
        }

        void reset() => resize(1, scroll(), reset: true);

        void pin(double? next) {
          if (multiTouch) return;
          final maxVisible = math.min(
            maxWidth,
            screen * .78 / effective(zoom.value),
          );
          setState(() => pinnedWidth = next?.clamp(minWidth, maxVisible));
        }

        void begin() {
          multiTouch = true;
          for (final controller in [vertical, horizontal]) {
            if (controller.hasClients) controller.position.hold(() {});
          }
          final a = contacts.values.first, b = contacts.values.last;
          startZoom = effective(zoom.value);
          startDistance = math.max(1.0, (a - b).distance);
          anchor = scroll() + (a + b) / (2 * startZoom);
        }

        void down(PointerDownEvent event) {
          if (contacts.isEmpty) multiTouch = false;
          contacts[event.pointer] = event.localPosition;
          if (contacts.length == 2) begin();
        }

        void update(PointerMoveEvent event) {
          if (!contacts.containsKey(event.pointer)) return;
          contacts[event.pointer] = event.localPosition;
          if (contacts.length != 2) return;
          final a = contacts.values.first, b = contacts.values.last;
          final z = effective(startZoom * (a - b).distance / startDistance);
          resize(z, anchor - (a + b) / (2 * z));
        }

        void end(PointerEvent event) {
          contacts.remove(event.pointer);
          if (contacts.length == 2) begin();
          if (contacts.isEmpty && multiTouch) {
            for (final controller in [vertical, horizontal]) {
              if (controller.hasClients) controller.jumpTo(controller.offset);
            }
          }
        }

        final grid = TableView.builder(
          primary: false,
          key: const ValueKey('plan-grid'),
          rowCount: rows.length + 1,
          columnCount: order.length,
          pinnedRowCount: 1,
          pinnedColumnCount: order.length > 1 ? 1 : 0,
          verticalDetails: ScrollableDetails.vertical(controller: vertical),
          horizontalDetails: ScrollableDetails.horizontal(
            controller: horizontal,
          ),
          diagonalDragBehavior: DiagonalDragBehavior.none,
          rowBuilder: (row) => TableSpan(
            extent: FixedTableSpanExtent(row == 0 ? headHeight : rowHeight),
          ),
          columnBuilder: (column) =>
              TableSpan(extent: FixedTableSpanExtent(widths[column])),
          cellBuilder: (context, vicinity) {
            final r = vicinity.row, x = vicinity.column, col = order[x];
            final heading = r == 0, first = x == 0;
            final data = heading ? null : rows[r - 1];
            final total = !heading && totals[r - 1];
            final value = data == null
                ? table.columns[col]
                : table.cell(data, col);
            final align = first ? Alignment.centerLeft : Alignment.center;
            final fill = total
                ? c.secondaryContainer
                : heading
                ? (first ? c.primaryContainer : c.surfaceContainerHigh)
                : first
                ? (r.isOdd ? c.surfaceContainer : c.surfaceContainerLow)
                : r.isOdd
                ? c.surfaceContainerLowest
                : c.surface;
            final fg = total
                ? c.onSecondaryContainer
                : heading && first
                ? c.onPrimaryContainer
                : first || heading
                ? c.onSurface
                : c.onSurfaceVariant;
            final label = BalancedText(
              value.isEmpty && !total ? '—' : value,
              maxLines: heading ? 1 : 2,
              overflow: TextOverflow.ellipsis,
              textAlign: first ? TextAlign.left : TextAlign.center,
              style: TextStyle(
                color: fg,
                fontSize: heading ? 13 : 14,
                height: 1.32,
                fontWeight: first || heading || total
                    ? FontWeight.w600
                    : FontWeight.w400,
              ),
            );
            return TableViewCell(
              child: ColoredBox(
                color: fill,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  key: ValueKey('plan-cell-$r-$x'),
                  onTap: data == null
                      ? null
                      : () {
                          if (!multiTouch) details(context, data, r);
                        },
                  child: Container(
                    alignment: align,
                    padding: EdgeInsets.only(
                      left: hPad,
                      right: first && heading ? 14 : hPad,
                    ),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: c.outlineVariant.withValues(alpha: .45),
                          width: .6,
                        ),
                        right: first
                            ? BorderSide(color: c.outlineVariant, width: .6)
                            : BorderSide.none,
                      ),
                    ),
                    child: heading
                        ? FittedBox(
                            fit: BoxFit.scaleDown,
                            child: first
                                ? Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      label,
                                      Icon(
                                        Icons.arrow_drop_down_rounded,
                                        size: 17,
                                        color: fg,
                                      ),
                                    ],
                                  )
                                : label,
                          )
                        : label,
                  ),
                ),
              ),
            );
          },
        );

        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: down,
          onPointerMove: update,
          onPointerUp: end,
          onPointerCancel: end,
          child: RawGestureDetector(
            gestures: {
              _Pinch: GestureRecognizerFactoryWithHandlers<_Pinch>(
                _Pinch.new,
                (g) => g.hasContact = () => contacts.isNotEmpty,
              ),
            },
            child: ValueListenableBuilder<double>(
              valueListenable: zoom,
              child: grid,
              builder: (context, raw, child) {
                final z = effective(raw);
                final frozen = nameWidth * z;
                final heading = headHeight * z;
                final grip = math.min(38.0, frozen * .55);
                return Semantics(
                  key: const ValueKey('plan-scale'),
                  container: true,
                  explicitChildNodes: true,
                  label: '表格缩放',
                  value: '${(z * 100).round()}%',
                  onIncrease: z < limit ? () => adjust(1) : null,
                  onDecrease: z > minZoom ? () => adjust(-1) : null,
                  increasedValue:
                      '${(effective(((z * 10).round() + 1) / 10) * 100).round()}%',
                  decreasedValue:
                      '${(effective(((z * 10).round() - 1) / 10) * 100).round()}%',
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onDoubleTap: z < .65 ? reset : null,
                        child: FittedBox(
                          alignment: Alignment.topLeft,
                          fit: BoxFit.fill,
                          child: SizedBox(
                            width: screen / z,
                            height: size.height / z,
                            child: child,
                          ),
                        ),
                      ),
                      if (z >= .65 || frozen >= 48)
                        Positioned(
                          left: 0,
                          top: 0,
                          width: frozen - grip / 2,
                          height: heading,
                          child: PopupMenuButton<String>(
                            popUpAnimationStyle: WikiMotion.menuStyle(context),
                            key: const ValueKey('plan-display'),
                            tooltip: '表格显示',
                            position: PopupMenuPosition.under,
                            onSelected: (choice) {
                              switch (choice) {
                                case 'out':
                                  adjust(-1);
                                case 'in':
                                  adjust(1);
                                case 'fit':
                                  resize(
                                    screen / docWidth,
                                    Offset(0, vertical.offset),
                                  );
                                case 'reset':
                                  reset();
                              }
                            },
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                key: ValueKey('plan-fit'),
                                value: 'fit',
                                child: Text('适合屏幕宽度'),
                              ),
                              const PopupMenuItem(
                                key: ValueKey('plan-zoom-out'),
                                value: 'out',
                                child: Text('缩小表格'),
                              ),
                              PopupMenuItem(
                                key: const ValueKey('plan-zoom-in'),
                                value: 'in',
                                enabled: z < limit,
                                child: const Text('放大表格'),
                              ),
                              const PopupMenuItem(
                                key: ValueKey('plan-zoom-reset'),
                                value: 'reset',
                                child: Text('恢复默认比例和列宽'),
                              ),
                            ],
                            child: const SizedBox.expand(),
                          ),
                        ),
                      if (order.length > 1)
                        Positioned(
                          top: 0,
                          left: frozen - grip / 2,
                          width: grip,
                          height: heading,
                          child: Semantics(
                            label: '固定列宽度',
                            value: '${frozen.round()}',
                            increasedValue:
                                '${((nameWidth + 12).clamp(minWidth, maxWidth) * z).round()}',
                            decreasedValue:
                                '${((nameWidth - 12).clamp(minWidth, maxWidth) * z).round()}',
                            onIncrease: () => pin(nameWidth + 12),
                            onDecrease: () => pin(nameWidth - 12),
                            child: Tooltip(
                              message: '左右拖动调整列宽，双击复原',
                              child: MouseRegion(
                                cursor: SystemMouseCursors.resizeColumn,
                                child: GestureDetector(
                                  key: const ValueKey('plan-resize'),
                                  behavior: HitTestBehavior.opaque,
                                  onDoubleTap: reset,
                                  onHorizontalDragUpdate: (d) => pin(
                                    (pinnedWidth ?? nameWidth) + d.delta.dx / z,
                                  ),
                                  child: Center(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: c.primaryContainer,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(
                                        Icons.drag_indicator_rounded,
                                        size: math.min(19.0, heading * .66),
                                        color: c.onPrimaryContainer,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
