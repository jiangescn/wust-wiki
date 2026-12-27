import 'package:flutter/material.dart';

import 'archive_motion.dart';
import 'navigation_catalog.dart';
import 'page_effect.dart';
import 'wiki_style.dart';

/// The settings demo and the dashboard share this deck. Only committed tabs
/// own focus, Hero tags and semantics. Dragging never opens a shortcut.
class WikiTabDeck extends StatefulWidget {
  const WikiTabDeck({required this.selected, required this.page, super.key});

  final WikiTab selected;
  final Widget Function(WikiTab tab) page;

  @override
  State<WikiTabDeck> createState() => WikiTabDeckState();
}

class WikiTabDeckState extends State<WikiTabDeck>
    with TickerProviderStateMixin {
  late final springs = WikiPageSprings(
    this,
    WikiTab.values.length,
    widget.selected.index,
  );
  late final animation = Listenable.merge(springs.controllers);
  late final layers = [widget.selected];
  final visits = List<int>.filled(WikiTab.values.length, 0);
  final directions = <WikiTab, double>{};
  late DockOrder order;
  PageEffect effect = PageEffect.none;
  MotionPreferences? settings;
  MotionChoice? intensity;
  (WikiTab, WikiTab)? dragging;
  double span = 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final design = context.design;
    final next = pageEffectOf(context, MotionScene.tabs);
    order = design.dock;
    if (next != effect ||
        design.transitions != settings ||
        design.motion != intensity) {
      effect = next;
      settings = design.transitions;
      intensity = design.motion;
      dragging = null;
      springs.select(widget.selected.index, animate: false);
      springs.configure(design, effect);
    }
  }

  double weight(WikiTab tab) => springs.controllers[tab.index].value;

  void place(WikiTab from, WikiTab to) {
    if (from == to || weight(to) > .0001) return;
    directions[to] = order.indexOf(to) > order.indexOf(from) ? 1 : -1;
    layers
      ..remove(to)
      ..add(to);
  }

  @override
  void didUpdateWidget(WikiTabDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected != oldWidget.selected) {
      // A scrubbed or reversing pane is already visible. Never erase its
      // labels when the finger lifts or the direction changes.
      if (dragging == null && weight(widget.selected) <= .0001) {
        visits[widget.selected.index]++;
      }
      dragging = null;
      place(oldWidget.selected, widget.selected);
      springs.select(widget.selected.index, animate: effect != PageEffect.none);
    }
  }

  /// Interpolate only between actual pages, in the user's chosen order.
  /// A shortcut in between is a gap, not a page or an early navigation.
  void scrub(double slot) {
    if (!settings!.followDrag || effect == PageEffect.none) return;
    final pages = [
      for (final entry in order.slots)
        if (entry.tab != null)
          entry.tab!
        else if (entry.switcher && order.hidden.contains(widget.selected))
          widget.selected,
    ];
    if (pages.length < 2) return;
    var i = 1;
    while (i < pages.length - 1 && order.indexOf(pages[i]) < slot) {
      i++;
    }
    final a = pages[i - 1], b = pages[i];
    final left = order.indexOf(a);
    span = (order.indexOf(b) - left).toDouble();
    final p = ((slot - left) / span).clamp(0.0, 1.0);
    if (dragging != (a, b)) {
      setState(() {
        dragging = (a, b);
        // Keep the order of an in-flight pair when reversing a drag.
        if (weight(a) <= .0001 || weight(b) <= .0001) {
          final forward =
              weight(a) > weight(b) ||
              (weight(a) == weight(b) &&
                  order.indexOf(widget.selected) <= left);
          final (back, front) = forward ? (a, b) : (b, a);
          layers
            ..remove(back)
            ..remove(front)
            ..add(back)
            ..add(front);
          directions[front] = forward ? 1 : -1;
        }
      });
    }
    for (final (index, controller) in springs.controllers.indexed) {
      controller.value = index == a.index
          ? 1 - p
          : index == b.index
          ? p
          : 0;
    }
  }

  void finish(int? slot, double velocity) {
    final pair = dragging;
    if (pair == null) return;
    dragging = null;
    final target = slot == null ? null : order.slots[slot].tab;
    final destination = target ?? widget.selected;
    final (a, b) = pair;
    final v = (velocity / span).clamp(-7.0, 7.0);
    setState(() {
      place(weight(a) >= weight(b) ? a : b, destination);
      springs.select(destination.index, velocities: {a.index: -v, b.index: v});
    });
  }

  @override
  void dispose() {
    springs.dispose();
    super.dispose();
  }

  Widget owned(WikiTab tab) {
    final active = tab == widget.selected;
    return ExcludeFocus(
      excluding: !active,
      child: TickerMode(
        enabled: active,
        child: HeroMode(
          enabled: active,
          child: ExcludeSemantics(
            excluding: !active,
            child: IgnorePointer(
              ignoring: !active,
              child: RepaintBoundary(
                child: ColoredBox(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  child: ArchiveBatch(
                    scene: MotionScene.tabs,
                    revision: visits[tab.index],
                    playOnMount: active,
                    child: widget.page(tab),
                  ),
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
    // Keep even a partially exposed page mounted. Only transforms change
    // while the springs are running, not the page bodies or their lists.
    final children = {for (final tab in layers) tab: owned(tab)};
    return ListenableBuilder(
      listenable: animation,
      builder: (_, _) {
        final visible = layers.where((tab) => weight(tab) > .00001).toList();
        final total = visible.fold(0.0, (sum, tab) => sum + weight(tab));
        var under = 0.0;
        final planes = <Widget>[];
        for (final tab in layers) {
          final index = visible.indexOf(tab);
          final w = index < 0 ? 0.0 : weight(tab) / total;
          // For interrupted transitions reveal the new page over the whole
          // existing composition. Do not reorder the pair on a reversal.
          final slide = effect == PageEffect.slide;
          final enter = index <= 0
              ? 1.0
              : slide
              ? 1 - under
              : w / (under + w);
          final above = index >= 0 && index < visible.length - 1;
          final cover = above ? (1 - under - w).clamp(0.0, 1.0) : 0.0;
          final selected = tab == widget.selected;
          final extra =
              effect == PageEffect.spring && index >= 0 && weight(tab) > 1
              ? weight(tab) - 1
              : 0.0;
          planes.add(
            Offstage(
              key: ValueKey(tab),
              offstage: index < 0 && !selected,
              child: Opacity(
                opacity: index < 0 ? 0 : 1,
                child: PagePlane(
                  effect: effect,
                  enter: enter + extra,
                  cover: cover,
                  direction: directions[tab] ?? 1,
                  coverDirection: above ? directions[visible[index + 1]] : null,
                  calm: intensity == MotionChoice.calm,
                  child: children[tab]!,
                ),
              ),
            ),
          );
          under += w;
        }
        return Stack(fit: StackFit.expand, children: planes);
      },
    );
  }
}
