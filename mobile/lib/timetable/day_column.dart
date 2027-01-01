import 'package:flutter/material.dart';

import '../academic/models.dart';
import '../course_editor.dart';
import '../course_tile.dart';
import '../wiki_glass.dart';
import '../wiki_style.dart';
import 'course_details.dart';

class WeekDayColumn extends StatelessWidget {
  final int day, week, sections;
  final double unit;
  final List times;
  final List<Lesson> lessons;
  final String campus;
  final Map<String, int> colors;
  final CourseTouch touch;
  final void Function(Lesson, bool)? onManage;
  final ValueChanged<CourseSlot>? onAdd;
  final ValueChanged<Lesson>? onLook;
  const WeekDayColumn({
    required this.onAdd,
    required this.onLook,
    required this.touch,
    required this.colors,
    required this.day,
    required this.week,
    required this.sections,
    required this.unit,
    required this.times,
    required this.lessons,
    required this.campus,
    required this.onManage,
  });

  @override
  Widget build(BuildContext context) {
    final slots = [
      for (int s = 1; s <= sections; s++)
        lessons.where((l) => l.sections!.contains(s)).toList(),
    ];
    final active = [
      for (final slot in slots)
        slot.where((l) => l.weeks!.contains(week)).toList(),
    ];
    Lesson? front(int i) => active[i].firstOrNull ?? slots[i].firstOrNull;
    // Course cards are painted above this target and win hit testing.
    // The local y coordinate already accounts for scroll and font scaling.
    final blocks = <Widget>[
      if (onAdd != null && times.isNotEmpty)
        Positioned.fill(
          child: GestureDetector(
            key: ValueKey('week-empty-$day'),
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onLongPressStart: (event) {
              final index = (event.localPosition.dy / unit).floor();
              if (index < 0 || index >= slots.length || slots[index].isNotEmpty)
                return;
              final first = index ~/ 2 * 2 + 1;
              if (first + 1 > times.length) return;
              onAdd!((day: day, first: first, last: first + 1));
            },
          ),
        ),
    ];
    for (int i = 0; i < sections;) {
      final from = i, course = front(i);
      i++;
      if (course == null) continue;
      // A partial overlap must not cut the same visible lesson in two.
      while (i < sections && identical(front(i), course)) {
        i++;
      }
      final members = <Lesson>{for (int s = from; s < i; s++) ...slots[s]};
      final activeMembers = members
          .where((l) => l.weeks!.contains(week))
          .toList();
      final grey = activeMembers.isEmpty;
      final alternate = members.any(
        (l) => l.name != course.name && l.weeks!.any((w) => w != week),
      );
      final end = i;
      final all = [
        ...activeMembers,
        ...members.where((l) => !activeMembers.contains(l)),
      ];
      blocks.add(
        Positioned(
          top: from * unit + 1.5,
          height: (i - from) * unit - 3,
          left: 1.5,
          right: 1.5,
          child: _CourseCard(
            touch: touch,
            slot: (course, from),
            colorIndex: colors[course.name]!,
            course: course,
            grey: grey,
            alternate: alternate,
            extra: activeMembers.length - 1,
            onLongPress: onLook == null ? null : () => onLook!(course),
            open: () => showCourseDetails(
              context,
              colors: colors,
              lessons: all,
              week: week,
              day: day,
              from: from + 1,
              to: end,
              times: times,
              campus: campus,
              onManage: onManage,
            ),
          ),
        ),
      );
    }
    return Stack(fit: StackFit.expand, children: blocks);
  }
}

// Every visible lesson shares a single Wenku8-style contact/release clock.
class CourseTouch {
  CourseTouch(TickerProvider vsync) : clock = AnimationController(vsync: vsync);
  final AnimationController clock;
  final active = ValueNotifier<(Lesson, int)?>(null);
  late final scale = clock
      .drive(CurveTween(curve: const Cubic(.2, 1.08, .34, 1)))
      .drive(Tween(begin: 1.0, end: .97));
  void highlight((Lesson, int) slot, bool pressed) {
    if (pressed) {
      if (active.value != slot) {
        clock.value = 0;
        active.value = slot;
      }
      clock.animateTo(1, duration: const Duration(milliseconds: 120));
    } else if (active.value == slot) {
      clock.animateBack(0, duration: const Duration(milliseconds: 420));
    }
  }

  void clear() {
    clock.value = 0;
    active.value = null;
  }

  void dispose() {
    active.dispose();
    clock.dispose();
  }
}

class _CourseCard extends StatelessWidget {
  final CourseTouch touch;
  final (Lesson, int) slot;

  final int colorIndex;
  const _CourseCard({
    required this.touch,
    required this.slot,
    required this.colorIndex,
    required this.course,
    required this.grey,
    required this.alternate,
    required this.extra,
    required this.open,
    required this.onLongPress,
  });
  final Lesson course;
  final bool grey, alternate;
  final int extra;
  final VoidCallback open;
  final VoidCallback? onLongPress;
  @override
  Widget build(BuildContext context) {
    final liquid = WikiStyle.glass(context, GlassArea.press);
    final content = CourseTile(
      course: course,
      colorIndex: colorIndex,
      grey: grey,
      alternate: alternate,
      extra: extra,
      open: open,
      onLongPress: onLongPress,
      onHighlightChanged: (down) {
        if (!liquid && !MediaQuery.disableAnimationsOf(context)) {
          touch.highlight(slot, down);
        }
      },
      onTapCancel: () {
        if (touch.active.value == slot) touch.clear();
      },
    );
    if (liquid) return WikiElastic(growth: 4, pull: 4, child: content);
    return ValueListenableBuilder<(Lesson, int)?>(
      valueListenable: touch.active,
      builder: (_, active, child) => ScaleTransition(
        scale: active == slot ? touch.scale : const AlwaysStoppedAnimation(1.0),
        child: child,
      ),
      child: content,
    );
  }
}
