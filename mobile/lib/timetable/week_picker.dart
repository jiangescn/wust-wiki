import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../academic/models.dart';
import '../archive_motion.dart';
import '../wiki_motion.dart';
import '../wiki_style.dart';

class WeekPicker extends StatefulWidget {
  const WeekPicker({
    required this.selected,
    required this.current,
    required this.total,
    required this.lessons,
    required this.select,
  });
  static bool compactFor(Size viewport) => viewport.height < 500;

  final int selected, total;
  final int? current;
  final List<Lesson> lessons;
  final ValueChanged<int> select;
  @override
  State<WeekPicker> createState() => _WeekPickerState();
}

class _WeekPickerState extends State<WeekPicker> {
  bool compact = false;
  double get _itemWidth => compact ? 120 : 70;
  Size? viewport;
  static const _edge = 4.0;
  late final scroll = ScrollController();
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(context);
    if (viewport == size) return;
    viewport = size;
    compact = WeekPicker.compactFor(size);
    _revealSelection(animate: false);
  }

  @override
  void didUpdateWidget(WeekPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) _revealSelection(animate: true);
  }

  void _revealSelection({required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !scroll.hasClients) return;
      final position = scroll.position;
      final left = _edge + (widget.selected - 1) * _itemWidth;
      final width = position.viewportDimension;
      if (animate &&
          left >= scroll.offset &&
          left + _itemWidth <= scroll.offset + width)
        return;
      final target = (left + (_itemWidth - width) / 2)
          .clamp(0.0, position.maxScrollExtent)
          .toDouble();
      if (!animate || WikiMotion.reduced(context)) {
        scroll.jumpTo(target);
      } else {
        scroll.animateTo(
          target,
          duration: WikiMotion.enter,
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final height = compact
        ? 61.0
        : 83.0 + MediaQuery.textScalerOf(context).scale(16).clamp(16, 25);
    final classic = WikiStyle.classic(context);
    return SizedBox(
      height: height,
      child: ListView.builder(
        controller: scroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: _edge),
        itemCount: widget.total,
        itemExtent: _itemWidth,
        itemBuilder: (ctx, i) {
          final n = i + 1,
              selected = n == widget.selected,
              current = n == widget.current;
          final occupied = <int>{
            for (final l in widget.lessons)
              if (l.weeks!.contains(n))
                for (final section in l.sections!)
                  (l.day - 1) * 5 + math.min(4, (section - 1) ~/ 2),
          };
          final strong = selected && !classic;
          final ink = strong ? c.onPrimary : c.primary;
          final label = Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (current)
                Container(
                  width: 5,
                  height: 5,
                  margin: const EdgeInsets.only(right: 2),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: ink),
                ),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: ArchiveText(
                    '第 $n 周',
                    style: TextStyle(
                      fontSize: 12,
                      color: strong ? c.onPrimary : c.onSurface,
                      fontWeight: selected
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ),
              ),
            ],
          );
          final mini = CustomPaint(
            key: ValueKey('week-mini-$n'),
            size: compact ? const Size(44, 40) : const Size(55, 54),
            painter: _WeekPreview(
              occupied,
              ink,
              strong ? c.onPrimary.withValues(alpha: .25) : c.outlineVariant,
            ),
          );
          return Semantics(
            selected: selected,
            button: true,
            onTap: () => widget.select(n),
            label: '第 $n 周${current ? '，本周' : ''}',
            child: ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(1.5, 2, 1.5, 7),
                child: Material(
                  color: classic
                      ? (selected ? c.primaryContainer : c.surface)
                      : (selected ? c.primary : c.surfaceContainer),
                  borderRadius: BorderRadius.circular(strong ? 20 : 10),
                  animationDuration: WikiMotion.reduced(context)
                      ? Duration.zero
                      : WikiMotion.contact,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => widget.select(n),
                    child: compact
                        ? Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Row(
                              children: [
                                Expanded(child: label),
                                const SizedBox(width: 5),
                                mini,
                              ],
                            ),
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [label, const SizedBox(height: 4), mini],
                          ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _WeekPreview extends CustomPainter {
  final Set<int> cells;
  final Color fill, empty;
  _WeekPreview(this.cells, this.fill, this.empty);
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (int day = 0; day < 7; day++)
      for (int block = 0; block < 5; block++) {
        paint.color = cells.contains(day * 5 + block) ? fill : empty;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              day * size.width / 7,
              block * size.height / 5,
              size.width / 7 - 1,
              size.height / 5 - 1,
            ),
            const Radius.circular(1.6),
          ),
          paint,
        );
      }
  }

  @override
  bool shouldRepaint(_WeekPreview old) =>
      fill != old.fill || empty != old.empty || !setEquals(cells, old.cells);
}

/// The timetable scrolls vertically but the header and week strip do not.
/// Observe grid scrolls without competing with course presses or horizontal swipes.
class WeekOverviewGesture extends StatefulWidget {
  const WeekOverviewGesture({
    super.key,
    required this.open,
    required this.onToggle,
    required this.child,
  });

  final bool open;
  final VoidCallback onToggle;
  final Widget child;

  @override
  State<WeekOverviewGesture> createState() => _WeekOverviewGestureState();
}

class _WeekOverviewGestureState extends State<WeekOverviewGesture> {
  static const threshold = 36.0;
  double distance = 0;
  bool handled = false;

  void start() {
    distance = 0;
    handled = false;
  }

  void move(double dy) {
    if (handled) return;
    distance = math.max(0.0, distance + (widget.open ? -dy : dy));
    if (distance < threshold) return;
    handled = true;
    widget.onToggle();
  }

  bool onScroll(ScrollNotification event) {
    final metrics = event.metrics;
    if (event.depth != 0 || metrics.axis != Axis.vertical) return false;
    if (event is ScrollStartNotification) {
      start();
    } else if (event is OverscrollNotification && event.dragDetails != null) {
      move(-event.overscroll);
    } else if (event is ScrollUpdateNotification && event.dragDetails != null) {
      if (widget.open || metrics.pixels < metrics.minScrollExtent) {
        move(-(event.scrollDelta ?? 0));
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onVerticalDragStart: (_) => start(),
    onVerticalDragUpdate: (details) => move(details.delta.dy),
    child: NotificationListener<ScrollNotification>(
      onNotification: onScroll,
      child: widget.child,
    ),
  );
}
