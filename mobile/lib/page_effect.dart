import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:motor/motor.dart' as motor;

import 'archive_motion.dart';
import 'wiki_style.dart';

/// Only the automatic choice depends on the interface. An explicit choice
/// stays the same across Material, liquid glass and classic.
PageEffect pageEffectOf(BuildContext context, MotionScene scene) {
  final design = context.design;
  if (MediaQuery.disableAnimationsOf(context) ||
      design.motion == MotionChoice.off) {
    return PageEffect.none;
  }
  final effect = design.transitions.forScene(scene);
  if (effect != PageEffect.automatic) return effect;
  return switch (scene) {
    MotionScene.tabs =>
      WikiStyle.classic(context) ? PageEffect.turn : PageEffect.spring,
    MotionScene.cards => PageEffect.spring,
    MotionScene.pages => PageEffect.automatic,
  };
}

/// Apply easing only to time-based route animations, never finger positions.
/// The end points must be exact for Hero flights and predictive back.
double pageProgress(double time, PageEffect effect, WikiDesign design) {
  if (time <= 0 || time >= 1) return time;
  if (effect == PageEffect.turn) {
    return const Cubic(.18, .72, .18, 1).transform(time);
  }
  if (effect == PageEffect.spring && design.motion == MotionChoice.full) {
    final strength = design.transitions.bounce;
    return Cubic(
      .18,
      .88 + strength * .56,
      .32,
      1 + strength * .14,
    ).transform(time);
  }
  return Curves.easeOutCubic.transform(time);
}

/// One stable widget tree for a dashboard tab, route or card. Changing the
/// effect must not replace its scroll position, focus, or page state.
/// [enter] moves from 0 to 1 as this layer enters. [cover] follows the next
/// layer on top, so the old page remains opaque during a crossfade.
class PagePlane extends StatelessWidget {
  const PagePlane({
    required this.effect,
    required this.child,
    this.enter = 1,
    this.cover = 0,
    this.direction = 1,
    this.coverDirection,
    this.calm = false,
    this.card = false,
    super.key,
  });
  final PageEffect effect;
  final Widget child;
  final double enter, cover, direction;
  final double? coverDirection;
  final bool calm, card;

  @override
  Widget build(BuildContext context) {
    final a = enter.clamp(0.0, 1.0);
    final b = cover.clamp(0.0, 1.0);
    final out = coverDirection ?? direction;
    var offset = Offset.zero;
    var fraction = Offset.zero;
    var scale = 1.0;
    var opacity = 1.0;
    var radius = 0.0;
    switch (effect) {
      case PageEffect.turn:
        break;
      case PageEffect.spring:
        final distance = (1 - enter) + cover;
        offset = Offset(
          0,
          (1 - enter - cover) *
              (calm
                  ? 3
                  : card
                  ? 6
                  : 8),
        );
        if (!card) scale = 1 - (calm ? .006 : .018) * distance;
        opacity = a;
      case PageEffect.slide:
        fraction = Offset(direction * (1 - a) - out * b, 0);
      case PageEffect.stack:
        fraction = Offset(
          direction * (1 - a) - out * b * (calm ? .02 : .07),
          0,
        );
        scale = 1 - (calm ? .025 : .075) * b;
        radius = (card ? 12 : 24) * math.max(b, 4 * a * (1 - a));
      case PageEffect.fade:
        opacity = a;
      case PageEffect.automatic:
        // Original reading panes, with a parallax shift underneath.
        fraction = Offset(direction * (1 - a) - out * b * .24, 0);
      case PageEffect.none:
        break;
    }
    // Cards may have a transparent material behind their text. Fade the
    // outgoing content there so text from two states cannot stay stacked.
    if (card && (effect == PageEffect.spring || effect == PageEffect.fade)) {
      opacity *= 1 - b;
    }
    final turn = effect == PageEffect.turn;
    final outgoing = turn && b > 0 && a == 1;
    final progress = !turn
        ? 1.0
        : outgoing
        ? b
        : a;
    return ArchivePlaneTransition(
      linear: true,
      animation: progress == 1
          ? kAlwaysCompleteAnimation
          : AlwaysStoppedAnimation(progress),
      direction: outgoing ? out : direction,
      kind: outgoing ? ArchivePlaneKind.outgoing : ArchivePlaneKind.incoming,
      child: FractionalTranslation(
        translation: fraction,
        child: Transform.translate(
          offset: offset,
          child: Transform.scale(
            scale: scale,
            child: Opacity(
              opacity: opacity,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                clipBehavior: radius > 0 ? Clip.antiAlias : Clip.none,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Each tab keeps its own Motor track. Retargeting preserves position and
/// velocity, including when a gesture is released in the opposite direction.
class WikiPageSprings {
  WikiPageSprings(TickerProvider vsync, int count, int initial)
    : controllers = List.generate(
        count,
        (i) => motor.SingleMotionController(
          vsync: vsync,
          initialValue: i == initial ? 1 : 0,
          motion: const motor.Motion.cupertino(
            duration: Duration(milliseconds: 310),
            bounce: .035,
          ),
          debugLabel: 'Wiki tab $i',
        ),
      );

  final List<motor.SingleMotionController> controllers;

  void configure(WikiDesign design, PageEffect effect) {
    final preferences = design.transitions;
    final elastic =
        effect == PageEffect.spring && design.motion == MotionChoice.full;
    final spring = motor.Motion.cupertino(
      duration: preferences.duration(
        Duration(
          milliseconds: switch (effect) {
            PageEffect.turn => 425,
            PageEffect.fade => 265,
            _ => 310,
          },
        ),
      ),
      bounce: elastic ? preferences.bounce * preferences.bounce * .39 : 0,
    );
    for (final controller in controllers) {
      controller.motion = spring;
    }
  }

  void select(int index, {bool animate = true, Map<int, double>? velocities}) {
    for (final (i, controller) in controllers.indexed) {
      final target = i == index ? 1.0 : 0.0;
      if (!animate) {
        controller.value = target;
      } else if (controller.value != target || controller.isAnimating) {
        controller.animateTo(target, withVelocity: velocities?[i]);
      }
    }
  }

  void dispose() {
    for (final controller in controllers) {
      controller.dispose();
    }
  }

  static Widget transform(
    double t,
    Widget child, {
    bool incoming = true,
    bool calm = false,
  }) => PagePlane(
    effect: PageEffect.spring,
    enter: incoming ? t : 1,
    cover: incoming ? 0 : 1 - t,
    calm: calm,
    child: child,
  );
}
