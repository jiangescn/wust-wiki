import 'package:flutter/material.dart';

import '../personal_schedule.dart';
import '../wiki_motion.dart';
import '../wiki_style.dart';

class CourseWeekSelector extends StatefulWidget {
  const CourseWeekSelector(this.weeks, this.lastScheduled);
  final List<int> weeks;
  final int lastScheduled;
  @override
  State<CourseWeekSelector> createState() => _CourseWeekSelectorState();
}

class _CourseWeekSelectorState extends State<CourseWeekSelector> {
  late final _selected = widget.weeks.toSet();
  int? _start, _end;
  Set<int>? _beforeDrag;

  void _select(Iterable<int> weeks) => setState(() {
    _selected
      ..clear()
      ..addAll(weeks);
  });

  void _extendDrag(int? week) {
    final start = _start, original = _beforeDrag;
    if (start == null || original == null || week == null || week == _end)
      return;
    _end = week;
    final first = start < week ? start : week;
    final last = start > week ? start : week;
    final range = List.generate(last - first + 1, (index) => first + index);
    final next = original.toSet();
    if (original.contains(start)) {
      next.removeAll(range);
    } else {
      next.addAll(range);
    }
    _select(next);
  }

  void _endDrag() {
    _start = _end = null;
    _beforeDrag = null;
  }

  Widget _grid(ColorScheme colors) => LayoutBuilder(
    builder: (context, bounds) {
      const gap = 4.0, height = 44.0;
      final columns = ((bounds.maxWidth + gap) / 52).floor().clamp(4, 9);
      final width = (bounds.maxWidth - gap * (columns - 1)) / columns;
      final rows = (maxPersonalWeeks / columns).ceil();
      final gridHeight = rows * (height + gap) - gap;

      int? weekAtPosition(Offset offset) {
        if (offset.dx < 0 ||
            offset.dx >= bounds.maxWidth ||
            offset.dy < 0 ||
            offset.dy >= gridHeight)
          return null;
        final column = (offset.dx / (width + gap)).floor();
        final row = (offset.dy / (height + gap)).floor();
        final week = row * columns + column + 1;
        return week <= maxPersonalWeeks ? week : null;
      }

      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanDown: (details) => _start = weekAtPosition(details.localPosition),
        onPanStart: (details) {
          _beforeDrag = _selected.toSet();
          _extendDrag(weekAtPosition(details.localPosition) ?? _start);
        },
        onPanUpdate: (details) =>
            _extendDrag(weekAtPosition(details.localPosition)),
        onPanEnd: (_) => _endDrag(),
        onPanCancel: () {
          if (_beforeDrag case final original?) _select(original);
          _endDrag();
        },
        child: SizedBox(
          height: gridHeight,
          child: Stack(
            children: [
              for (var index = 0; index < maxPersonalWeeks; index++)
                Positioned(
                  key: ValueKey('course-week-${index + 1}'),
                  left: index % columns * (width + gap),
                  top: index ~/ columns * (height + gap),
                  width: width,
                  height: height,
                  child: _weekCell(index + 1, colors),
                ),
            ],
          ),
        ),
      );
    },
  );

  Widget _weekCell(int week, ColorScheme colors) {
    final selected = _selected.contains(week);
    return Semantics(
      label: '第 $week 周',
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? (WikiStyle.classic(context)
                  ? colors.primaryContainer
                  : colors.primary)
            : colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(
          WikiStyle.classic(context)
              ? 9
              : selected
              ? 24
              : 10,
        ),
        animationDuration: WikiMotion.reduced(context)
            ? Duration.zero
            : WikiMotion.contact,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() {
            if (!_selected.remove(week)) _selected.add(week);
          }),
          child: Center(
            child: ExcludeSemantics(
              child: Text(
                '$week',
                style: TextStyle(
                  color: selected
                      ? (WikiStyle.classic(context)
                            ? colors.onPrimaryContainer
                            : colors.onPrimary)
                      : colors.onSurface,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weeks = List.generate(maxPersonalWeeks, (index) => index + 1);
    final first = widget.weeks.first;
    final last = widget.lastScheduled;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      constraints: const BoxConstraints(maxWidth: 480),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                Text('选择上课周次', style: theme.textTheme.titleMedium),
                if (widget.weeks.length == 1 && first < last)
                  TextButton(
                    onPressed: () =>
                        _select(weeks.where((w) => w >= first && w <= last)),
                    child: Text('连选第 $first–$last 周'),
                  ),
              ],
            ),
            TextButtonTheme(
              data: TextButtonThemeData(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => _select(weeks),
                      child: const Text('全选'),
                    ),
                  ),
                  Expanded(
                    child: TextButton(
                      onPressed: () =>
                          _select(weeks.where((week) => week.isOdd)),
                      child: const Text('单周'),
                    ),
                  ),
                  Expanded(
                    child: TextButton(
                      onPressed: () =>
                          _select(weeks.where((week) => week.isEven)),
                      child: const Text('双周'),
                    ),
                  ),
                  Expanded(
                    child: TextButton(
                      onPressed: _selected.isEmpty
                          ? null
                          : () => _select(const []),
                      child: const Text('清空'),
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(child: _grid(theme.colorScheme)),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '已选 ${_selected.length} 周',
                    style: theme.textTheme.labelMedium,
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('取消'),
                ),
                const SizedBox(width: 4),
                FilledButton(
                  onPressed: _selected.isEmpty
                      ? null
                      : () =>
                            Navigator.pop(context, _selected.toList()..sort()),
                  child: const Text('确定'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
