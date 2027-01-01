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
  final int selected, total;
  final int? current;
  final List<Lesson> lessons;
  final ValueChanged<int> select;
  @override
  State<WeekPicker> createState() => _WeekPickerState();
}

class _WeekPickerState extends State<WeekPicker> {
  static const _itemWidth = 58.0;
  static const _edge = 4.0;
  late final scroll = ScrollController();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !scroll.hasClients) return;
      scroll.jumpTo(
        (_edge +
                (widget.selected - .5) * _itemWidth -
                scroll.position.viewportDimension / 2)
            .clamp(0, scroll.position.maxScrollExtent)
            .toDouble(),
      );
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
    final height = 58.0 + MediaQuery.textScalerOf(context).scale(14);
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
          return Semantics(
            selected: selected,
            button: true,
            onTap: () => widget.select(n),
            label: '第 $n 周${current ? '，本周' : ''}',
            child: ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(1.5, 2, 1.5, 7),
                child: Material(
                  color: WikiStyle.classic(context)
                      ? (selected ? c.primaryContainer : c.surface)
                      : (selected ? c.primary : c.surfaceContainer),
                  borderRadius: BorderRadius.circular(
                    selected && !WikiStyle.classic(context) ? 20 : 10,
                  ),
                  animationDuration: WikiMotion.reduced(context)
                      ? Duration.zero
                      : WikiMotion.contact,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => widget.select(n),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (current)
                              Container(
                                width: 5,
                                height: 5,
                                margin: const EdgeInsets.only(right: 2),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: selected && !WikiStyle.classic(context)
                                      ? c.onPrimary
                                      : c.primary,
                                ),
                              ),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: ArchiveText(
                                  '第 $n 周',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color:
                                        selected && !WikiStyle.classic(context)
                                        ? c.onPrimary
                                        : c.onSurface,
                                    fontWeight: selected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: SizedBox(
                            width: double.infinity,
                            height: 23,
                            child: CustomPaint(
                              painter: _WeekPreview(
                                occupied,
                                selected && !WikiStyle.classic(context)
                                    ? c.onPrimary
                                    : c.primary,
                                selected && !WikiStyle.classic(context)
                                    ? c.onPrimary.withValues(alpha: .25)
                                    : c.outlineVariant,
                              ),
                            ),
                          ),
                        ),
                      ],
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
            const Radius.circular(1),
          ),
          paint,
        );
      }
  }

  @override
  bool shouldRepaint(_WeekPreview old) =>
      fill != old.fill || empty != old.empty || !setEquals(cells, old.cells);
}
