import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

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
  });
  final int index;
  final ValueChanged<int> onSelected;
  final bool preview;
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
        WikiStyle.glass(context)) {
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
  }

  void settle(int index, {double? velocity}) {
    final position = index.toDouble();
    draggingDock = false;
    if (WikiStyle.glass(context) ||
        WikiMotion.reduced(context) ||
        (dock.value - position).abs() < .001) {
      dock.value = position;
    } else {
      dock.animateWith(
        SpringSimulation(
          WikiMotion.spring,
          dock.value,
          position,
          (velocity ?? dock.velocity).clamp(-9.0, 9.0),
        ),
      );
    }
  }

  void select(int i, {double? velocity}) {
    if (pointer != null) {
      pending = i;
      return;
    }
    releaseVelocity = velocity;
    widget.onSelected(i);
    // Pushing a shortcut or a sheet leaves the original tab selected.
    if (draggingDock) {
      settle(widget.index, velocity: velocity);
    }
  }

  // GlassTabBar sends tap-down before it knows if the user will drag.
  // Only commit the last requested destination when the finger is lifted.
  void released(PointerEvent event) {
    if (event.pointer != pointer) return;
    scheduleMicrotask(() {
      if (!mounted || event.pointer != pointer) return;
      pointer = null;
      final choice = pending;
      pending = null;
      if (event is PointerUpEvent &&
          choice != null &&
          choice < order!.slots.length)
        select(choice);
    });
  }

  @override
  Widget build(BuildContext context) {
    final design = context.design;
    final slots = design.dock.slots;
    if (WikiStyle.glass(context)) {
      final bar = WikiGlassDock(
        key: ValueKey(design.dock.ids.join('|')),
        index: widget.index,
        slots: slots,
        preview: widget.preview,
        onSelected: select,
      );
      if (widget.preview || slots.every((s) => s.tab != null)) return bar;
      return Listener(
        onPointerDown: (e) {
          pointer = e.pointer;
          pending = null;
        },
        onPointerUp: released,
        onPointerCancel: released,
        child: bar,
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
        child: LayoutBuilder(
          builder: (_, bounds) {
            final cell = bounds.maxWidth / slots.length;
            final reduced = WikiMotion.reduced(context);
            return GestureDetector(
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
                      select(
                        dock.value.round().clamp(0, slots.length - 1),
                        velocity: (event.primaryVelocity ?? 0) / cell,
                      );
                    },
              onHorizontalDragCancel: reduced
                  ? null
                  : () => settle(widget.index, velocity: 0),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: dock,
                        builder: (_, _) {
                          final position = dock.value;
                          final between = (position - position.round()).abs();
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
                              onTap: () => select(i),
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
                                        horizontal: slots.length > 4 ? 2 : 8,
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
                                                    (1 - distance * 3).clamp(
                                                      0.0,
                                                      1.0,
                                                    );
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
                                                            i == widget.index
                                                            ? FontWeight.w800
                                                            : FontWeight.w500,
                                                        color: i == widget.index
                                                            ? readableAccent(
                                                                track.fill,
                                                                selected.accent,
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
            );
          },
        ),
      ),
    );
  }
}
