import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PredictiveBackEvent;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;

import 'wiki_style.dart';
import 'page_effect.dart';
import 'wiki_motion.dart';

export 'navigation_catalog.dart';

/// Includes ordinary MaterialPageRoute pushes (subpages, pickers and tables).
final wikiPageTransitions = wikiTransitionsFor(const WikiDesign());

PageTransitionsTheme wikiTransitionsFor(
  WikiDesign design, {
  bool disabled = false,
}) {
  final settings = design.transitions;
  final effect = disabled || design.motion == MotionChoice.off
      ? PageEffect.none
      : settings.forScene(MotionScene.pages);
  return PageTransitionsTheme(
    builders: {
      ...const PageTransitionsTheme().builders,
      TargetPlatform.android: _WikiPageTransitions(effect, settings.speed),
    },
  );
}

class _WikiPageTransitions extends glass.GlassPageTransitionsBuilder {
  const _WikiPageTransitions(this.effect, this.speed)
    : super(transitionCornerRadius: 28);

  final PageEffect effect;
  final double speed;

  @override
  Duration get transitionDuration => effect == PageEffect.none
      ? Duration.zero
      : super.transitionDuration * (1 / speed);

  @override
  Duration get reverseTransitionDuration =>
      effect == PageEffect.none ? Duration.zero : WikiMotion.exit * (1 / speed);

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      effect == PageEffect.automatic ? super.delegatedTransition : null;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final chosen = pageEffectOf(context, MotionScene.pages);
    final design = context.design;
    if (chosen == PageEffect.automatic) {
      return _AndroidBack(
        route: route,
        child: super.buildTransitions(
          route,
          context,
          animation,
          secondaryAnimation,
          child,
        ),
      );
    }
    return _AndroidBack(
      route: route,
      child: AnimatedBuilder(
        animation: Listenable.merge([animation, secondaryAnimation]),
        child: child,
        builder: (context, page) {
          double progress(double t) =>
              route.popGestureInProgress ? t : pageProgress(t, chosen, design);
          return PagePlane(
            effect: chosen,
            enter: progress(animation.value),
            cover: progress(secondaryAnimation.value),
            direction: Directionality.of(context) == TextDirection.rtl ? -1 : 1,
            calm: design.motion == MotionChoice.calm,
            child: page!,
          );
        },
      ),
    );
  }
}

// Flutter's default Material transition owns Android's back dispatch. Bridge
// the same route callbacks when the glass library supplies the slide instead.
// The library follows route.popGestureInProgress linearly, including cancel.
class _AndroidBack extends StatefulWidget {
  const _AndroidBack({required this.route, required this.child});
  final PageRoute<dynamic> route;
  final Widget child;
  @override
  State<_AndroidBack> createState() => _AndroidBackState();
}

class _AndroidBackState extends State<_AndroidBack>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent event) {
    final route = widget.route;
    if (event.isButtonEvent || !route.isCurrent || !route.popGestureEnabled)
      return false;
    route.handleStartBackGesture(progress: 1 - event.progress);
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent event) => widget
      .route
      .handleUpdateBackGestureProgress(progress: 1 - event.progress);
  @override
  void handleCancelBackGesture() => widget.route.handleCancelBackGesture();
  @override
  void handleCommitBackGesture() => widget.route.handleCommitBackGesture();
  @override
  Widget build(BuildContext context) => widget.child;
}

// Keep the original sticker timing so the source and title exchange at the
// end of the flight. Secondary pages use the same theme as the top route.
class WikiRoute extends MaterialPageRoute<void> {
  WikiRoute(Widget page, this.reduceMotion, {this.hasSticker = false})
    : super(builder: (_) => RepaintBoundary(child: page));
  final bool reduceMotion;
  final bool hasSticker;
  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (reduceMotion || WikiMotion.reduced(context)) return child;
    if (WikiStyle.classic(context) &&
        context.design.transitions.forScene(MotionScene.pages) ==
            PageEffect.automatic) {
      return const CupertinoPageTransitionsBuilder().buildTransitions(
        this,
        context,
        animation,
        secondaryAnimation,
        child,
      );
    }
    return super.buildTransitions(
      context,
      animation,
      secondaryAnimation,
      child,
    );
  }

  Duration _time(Duration base) {
    final context = navigator?.context;
    final style = context?.getInheritedWidgetOfExactType<WikiStyle>();
    final design = style?.design ?? const WikiDesign();
    final disabled =
        context
            ?.getInheritedWidgetOfExactType<MediaQuery>()
            ?.data
            .disableAnimations ??
        false;
    if (reduceMotion ||
        disabled ||
        design.motion == MotionChoice.off ||
        design.transitions.forScene(MotionScene.pages) == PageEffect.none) {
      return Duration.zero;
    }
    return design.transitions.duration(base);
  }

  @override
  Duration get transitionDuration =>
      _time(hasSticker ? WikiMotion.stickerEnter : WikiMotion.enter);
  @override
  Duration get reverseTransitionDuration =>
      _time(hasSticker ? WikiMotion.stickerExit : WikiMotion.exit);
}
