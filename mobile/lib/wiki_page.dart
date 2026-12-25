import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PredictiveBackEvent;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;

import 'wiki_style.dart';
import 'wiki_motion.dart';

export 'navigation_catalog.dart';

/// Includes ordinary MaterialPageRoute pushes (subpages, pickers and tables).
final wikiPageTransitions = PageTransitionsTheme(
  builders: {
    ...const PageTransitionsTheme().builders,
    TargetPlatform.android: const _WikiPageTransitions(),
  },
);

class _WikiPageTransitions extends glass.GlassPageTransitionsBuilder {
  const _WikiPageTransitions() : super(transitionCornerRadius: 28);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (WikiMotion.reduced(context)) return child;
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
    if (WikiStyle.classic(context)) {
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

  @override
  Duration get transitionDuration => reduceMotion
      ? Duration.zero
      : hasSticker
      ? WikiMotion.stickerEnter
      : WikiMotion.enter;
  @override
  Duration get reverseTransitionDuration => reduceMotion
      ? Duration.zero
      : hasSticker
      ? WikiMotion.stickerExit
      : WikiMotion.exit;
}
