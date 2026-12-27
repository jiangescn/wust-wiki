import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show VelocityTracker, kTouchSlop;
import 'package:flutter/physics.dart';

import 'responsive_layout.dart';
import 'navigation_catalog.dart';
import 'wiki_glass.dart';
import 'wiki_motion.dart';
import 'wiki_style.dart';

/// The editor and the dashboard use exactly the same positions and gestures.
/// A slot can open a route without changing the current dashboard page.
class WikiDock extends StatefulWidget {
  const WikiDock({
    super.key,
    required this.index,
    required this.onSelected,
    this.preview = false,
    this.onScrub,
    this.onScrubEnd,
  });
  final int index;
  final ValueChanged<int> onSelected;
  final bool preview;
  final ValueChanged<double>? onScrub;
  final void Function(int? slot, double velocity)? onScrubEnd;
  @override
  State<WikiDock> createState() => _WikiDockState();
}

class _WikiDockState extends State<WikiDock>
    with SingleTickerProviderStateMixin {
  late final dock = AnimationController.unbounded(
    value: widget.index.toDouble(),
    vsync: this,
  );
  bool draggingDock = false;
  double? releaseVelocity;
  int? pointer, pending;
  int? pressedPage;
  VelocityTracker? tracker;
  Offset? origin;
  double? dragSlot;
  double cellWidth = 1;
  DockOrder? order;

  @override
  void dispose() {
    dock.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final layout = context.design.dock;
    if (order != layout ||
        WikiMotion.reduced(context) ||
        WikiStyle.glass(context, GlassArea.dock)) {
      order = layout;
      draggingDock = false;
      dock.value = widget.index.toDouble();
    }
  }

  @override
  void didUpdateWidget(WikiDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index != oldWidget.index) {
      settle(widget.index, velocity: releaseVelocity);
      releaseVelocity = null;
    }
  }

  void moveDock(double pixels, double cell) {
    dock.value = (pixels / cell - .5).clamp(
      0.0,
      (order!.slots.length - 1).toDouble(),
    );
    widget.onScrub?.call(dock.value);
  }

  void cancelDrag() {
    if (!draggingDock) return;
    widget.onScrubEnd?.call(null, 0);
    settle(widget.index, velocity: 0);
  }

  void finish(double position, double velocity) {
    // Project only between real pages. A fast swipe ending on a page
    // must never launch an adjacent shortcut.
    final nearest = position.round();
    final projected = (position + (velocity * .045).clamp(-.21, .21))
        .round()
        .clamp(0, order!.slots.length - 1);
    final slots = order!.slots;
    final target = slots[nearest].tab == null || slots[projected].tab == null
        ? nearest
        : projected;
    widget.onScrubEnd?.call(target, velocity);
    select(target, velocity: velocity);
  }

  void settle(int index, {double? velocity}) {
    final position = index.toDouble();
    draggingDock = false;
    if (WikiStyle.glass(context, GlassArea.dock) ||
        WikiMotion.reduced(context) ||
        (dock.value - position).abs() < .001) {
      dock.value = position;
    } else {
      dock.animateWith(
        SpringSimulation(
          context.design.transitions.speed == 1 &&
                  context.design.transitions.bounce == .3 &&
                  context.design.motion == MotionChoice.full
              ? WikiMotion.spring
              : WikiMotion.springFor(context, PageEffect.spring, 310),
          dock.value,
          position,
          (velocity ?? dock.velocity).clamp(-9.0, 9.0),
        ),
      );
    }
  }

  void select(int i, {double? velocity}) {
    if (pointer != null && (dragSlot != null || order!.slots[i].tab == null)) {
      // GlassTabBar reports real page taps on tap-down. Only a shortcut
      // or a drag needs to wait for the final pointer position.
      pending = i;
      return;
    }
    releaseVelocity = velocity;
    if (i != widget.index || order!.slots[i].tab == null) {
      widget.onSelected(i);
    }
    // Pushing a shortcut or a sheet leaves the original tab selected.
    if (draggingDock) {
      settle(widget.index, velocity: velocity);
    }
  }

  // Observe the actual constrained track. GlassTabBar still owns gesture
  // recognition and lens physics. Its tap-down may later become a drag.
  Widget trackLens(Widget bar, double inset) => LayoutBuilder(
    builder: (_, bounds) {
      final cell = (bounds.maxWidth - inset * 2) / order!.slots.length;
      return Listener(
        onPointerDown: (e) {
          if (pointer != null) return;
          pointer = e.pointer;
          pending = null;
          origin = e.localPosition;
          dragSlot = null;
          cellWidth = cell;
          tracker = VelocityTracker.withKind(e.kind)
            ..addPosition(e.timeStamp, e.position);
        },
        onPointerMove: (e) {
          if (e.pointer != pointer || widget.onScrub == null) return;
          tracker?.addPosition(e.timeStamp, e.position);
          final delta = e.localPosition - origin!;
          if (dragSlot == null &&
              (delta.dx.abs() < kTouchSlop || delta.dx.abs() < delta.dy.abs()))
            return;
          final slot = ((e.localPosition.dx - inset) / cell - .5).clamp(
            0.0,
            order!.slots.length - 1.0,
          );
          dragSlot = slot;
          widget.onScrub?.call(slot);
        },
        onPointerUp: released,
        onPointerCancel: released,
        child: bar,
      );
    },
  );

  void released(PointerEvent event) {
    if (event.pointer != pointer) return;
    scheduleMicrotask(() {
      if (!mounted || event.pointer != pointer) return;
      pointer = null;
      final choice = pending, position = dragSlot;
      final velocity =
          (tracker?.getVelocity().pixelsPerSecond.dx ?? 0) / cellWidth;
      pending = null;
      dragSlot = null;
      tracker = null;
      if (event is PointerCancelEvent) {
        widget.onScrubEnd?.call(null, 0);
      } else if (position != null) {
        finish(position, velocity);
      } else if (choice != null && choice < order!.slots.length) {
        select(choice);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final design = context.design;
    final slots = design.dock.slots;
    if (WikiStyle.glass(context, GlassArea.dock)) {
      final defer =
          widget.onScrub != null ||
          (!widget.preview && slots.any((s) => s.tab == null));
      return WikiGlassDock(
        key: ValueKey(design.dock.ids.join('|')),
        index: widget.index,
        slots: slots,
        preview: widget.preview,
        onSelected: select,
        wrapBar: defer ? trackLens : null,
      );
    }
    final classic = WikiStyle.classic(context);
    final colors = Theme.of(context).colorScheme;
    final track = design.resolve(
      ColorZone.dock,
      colors,
      fill: classic ? colors.surface : colors.surfaceContainer,
    );
    final selected = design.resolve(
      WikiDesign.dockZone(slots[widget.index]),
      colors,
      fill: classic ? track.accent.withValues(alpha: .16) : track.accent,
      ink: classic ? track.accent : track.onAccent,
      fallbackAccent: track.accent,
    );
    return Material(
      color: track.fill,
      child: SafeArea(
        top: false,
        child: WikiPageWidth(
          maxWidth: !widget.preview && WikiPageWidth.wide(context)
              ? WikiPageWidth.form
              : double.infinity,
          child: LayoutBuilder(
            builder: (_, bounds) {
              final cell = bounds.maxWidth / slots.length;
              final reduced = WikiMotion.reduced(context);
              // A platform cancellation after the horizontal recognizer has
              // won may still emit a zero-velocity drag end. Cancel first.
              return Listener(
                onPointerCancel: (_) => cancelDrag(),
                child: GestureDetector(
                  onHorizontalDragStart: reduced
                      ? null
                      : (event) {
                          draggingDock = true;
                          moveDock(event.localPosition.dx, cell);
                        },
                  onHorizontalDragUpdate: reduced
                      ? null
                      : (event) {
                          moveDock(event.localPosition.dx, cell);
                        },
                  onHorizontalDragEnd: reduced
                      ? null
                      : (event) {
                          if (draggingDock)
                            finish(
                              dock.value,
                              (event.primaryVelocity ?? 0) / cell,
                            );
                        },
                  onHorizontalDragCancel: reduced ? null : cancelDrag,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: IgnorePointer(
                          child: AnimatedBuilder(
                            animation: dock,
                            builder: (_, _) {
                              final position = dock.value;
                              final between = (position - position.round())
                                  .abs();
                              final width = math.min(
                                cell,
                                classic
                                    ? 50.0 + (draggingDock ? between * 20 : 0)
                                    : 64.0 + between * (draggingDock ? 26 : 14),
                              );
                              final left = (cell * (position + .5) - width / 2)
                                  .clamp(0.0, bounds.maxWidth - width);
                              return Stack(
                                children: [
                                  Positioned(
                                    key: const ValueKey('wiki-dock-indicator'),
                                    top: 8,
                                    left: left,
                                    width: width,
                                    height: classic ? 28 : 34,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(
                                          classic ? 14 : 18 - between * 14,
                                        ),
                                        color: selected.fill,
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          for (final (i, item) in slots.indexed)
                            Expanded(
                              child: Semantics(
                                selected: i == widget.index,
                                identifier: widget.preview
                                    ? 'preview-slot-$i'
                                    : item.identifier,
                                label: item.label,
                                excludeSemantics: true,
                                onTap: () => select(i),
                                button: true,
                                child: InkWell(
                                  onTapDown: item.tab == null
                                      ? null
                                      : (_) {
                                          pressedPage = i;
                                          select(i);
                                        },
                                  onTapCancel: () => pressedPage = null,
                                  onTap: () {
                                    // A pointer tap already selected the page.
                                    // Keyboard activation has no preceding down.
                                    if (pressedPage != i) select(i);
                                    pressedPage = null;
                                  },
                                  splashFactory: NoSplash.splashFactory,
                                  highlightColor: Colors.transparent,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Padding(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: slots.length > 4
                                                ? 2
                                                : 8,
                                            vertical: classic ? 2 : 5,
                                          ),
                                          child: classic
                                              ? Icon(
                                                  item.tab == WikiTab.campus
                                                      ? Icons.newspaper_outlined
                                                      : item.icon,
                                                  color: i == widget.index
                                                      ? readableAccent(
                                                          track.fill,
                                                          selected.accent,
                                                        )
                                                      : track.muted,
                                                )
                                              : AnimatedBuilder(
                                                  animation: dock,
                                                  builder: (context, _) {
                                                    final distance =
                                                        (dock.value - i).abs();
                                                    final covered =
                                                        (1 - distance * 3)
                                                            .clamp(0.0, 1.0);
                                                    return Icon(
                                                      i == widget.index
                                                          ? item.selectedIcon
                                                          : item.icon,
                                                      size: 24,
                                                      color: Color.lerp(
                                                        track.muted,
                                                        selected.accentChanged
                                                            ? selected.emphasis
                                                            : selected.ink,
                                                        covered,
                                                      ),
                                                    );
                                                  },
                                                ),
                                        ),
                                        if (design.navLabels)
                                          Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 2,
                                              vertical: classic ? 0 : 3,
                                            ),
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Text(
                                                item.shortLabel,
                                                maxLines: 1,
                                                style: classic
                                                    ? TextStyle(
                                                        color: i == widget.index
                                                            ? readableAccent(
                                                                track.fill,
                                                                selected.accent,
                                                              )
                                                            : track.muted,
                                                      )
                                                    : Theme.of(context)
                                                          .textTheme
                                                          .labelMedium
                                                          ?.copyWith(
                                                            fontWeight:
                                                                i ==
                                                                    widget.index
                                                                ? FontWeight
                                                                      .w800
                                                                : FontWeight
                                                                      .w500,
                                                            color:
                                                                i ==
                                                                    widget.index
                                                                ? readableAccent(
                                                                    track.fill,
                                                                    selected
                                                                        .accent,
                                                                  )
                                                                : track.muted,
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
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
