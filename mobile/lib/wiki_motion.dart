import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderStack;

import 'wiki_style.dart';

import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;

import 'archive_motion.dart';

// Timings and spring from Wenku8_Flutter's NovelMotion.
abstract final class WikiMotion {
  static const contact = Duration(milliseconds: 120);
  static const enter = Duration(milliseconds: 420);
  static const exit = Duration(milliseconds: 320);
  static const stickerEnter = Duration(milliseconds: 580);
  static const stickerExit = Duration(milliseconds: 460);
  static const ease = Curves.easeOutCubic;
  static const settle = Cubic(.2, 1.08, .34, 1);
  static const spring = SpringDescription(
    mass: .64,
    stiffness: 270,
    damping: 19,
  );

  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);
}

Future<T?> showWikiSheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      sheetAnimationStyle: WikiMotion.reduced(context)
          ? AnimationStyle.noAnimation
          : const AnimationStyle(
              duration: WikiMotion.enter,
              reverseDuration: WikiMotion.exit,
            ),
      builder: (context) => ArchiveMotionScope(
        animation: ModalRoute.of(context)!.animation!,
        enabled: !WikiMotion.reduced(context),
        child: builder(context),
      ),
    );

Future<T?> showWikiDialog<T>(BuildContext context, WidgetBuilder builder) =>
    showDialog<T>(
      context: context,
      builder: builder,
      animationStyle: WikiMotion.reduced(context)
          ? AnimationStyle.noAnimation
          : const AnimationStyle(
              duration: WikiMotion.enter,
              curve: WikiMotion.ease,
              reverseCurve: Curves.easeInCubic,
            ),
    );

/// Compact placeholders use the same surface and typography rhythm as the
/// loaded list or article. The loading owner decides when to hand it off.
class WikiSkeleton extends StatelessWidget {
  const WikiSkeleton({super.key, this.article = false});

  final bool article;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      liveRegion: true,
      label: article ? '正在加载正文' : '正在加载',
      child: ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: LayoutBuilder(
          builder: (context, bounds) {
            Widget bar(double fraction, double height) => Align(
              alignment: AlignmentDirectional.centerStart,
              child: Container(
                width: (bounds.maxWidth - 40).clamp(0.0, 640.0) * fraction,
                height: height,
                decoration: BoxDecoration(
                  color: colors.outlineVariant,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            );

            return ListView(
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              children: [
                for (var group = 0; group < 3; group++) ...[
                  bar(group == 0 ? .62 : .46, article ? 20 : 17),
                  const SizedBox(height: 14),
                  bar(1, 11),
                  const SizedBox(height: 9),
                  bar(.84, 11),
                  const SizedBox(height: 9),
                  bar(group.isEven ? .72 : .57, 11),
                  const SizedBox(height: 24),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

/// A continuous position for two reading surfaces. Reversing a switch keeps
/// the current spring velocity. The lower surface stays opaque throughout.
class WikiSlidingPanes extends StatelessWidget {
  const WikiSlidingPanes({
    required this.showSecond,
    required this.first,
    required this.second,
    this.keepSecond = true,
    super.key,
  });
  final bool showSecond, keepSecond;
  final Widget first, second;
  static final _spring = glass.GlassSpring.smooth(
    duration: const Duration(milliseconds: 285),
  );

  @override
  Widget build(BuildContext context) {
    final reduced = WikiMotion.reduced(context);
    final paper = Theme.of(context).scaffoldBackgroundColor;
    final direction = Directionality.of(context) == TextDirection.ltr ? 1 : -1;
    Widget pane(Widget child, bool active) => IgnorePointer(
      ignoring: !active,
      child: ExcludeFocus(
        excluding: !active,
        child: ExcludeSemantics(
          excluding: !active,
          child: TickerMode(
            enabled: active,
            child: RepaintBoundary(
              child: ColoredBox(color: paper, child: child),
            ),
          ),
        ),
      ),
    );
    final back = pane(first, !showSecond);
    final front = pane(second, showSecond);
    final target = showSecond ? 1.0 : 0.0;
    return ClipRect(
      child: glass.SpringBuilder(
        value: target,
        spring: _spring,
        builder: (context, value, _) {
          final t = reduced ? target : value.clamp(0.0, 1.0);
          return Stack(
            fit: StackFit.expand,
            children: [
              Offstage(
                offstage: t == 1,
                child: FractionalTranslation(
                  translation: Offset(-.24 * t * direction, 0),
                  child: back,
                ),
              ),
              Offstage(
                offstage: t == 0,
                child: FractionalTranslation(
                  translation: Offset((1 - t) * direction, 0),
                  child: keepSecond || showSecond || t > 0
                      ? front
                      : const SizedBox.shrink(),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Two states of the same card. Keep the outgoing content for the entire
/// handoff and measure both sides at their natural heights. A reversal
/// redirects the library spring without remounting either subtree.
class WikiSwap extends StatelessWidget {
  const WikiSwap({
    required this.showSecond,
    required this.first,
    required this.second,
    this.keepFirst = true,
    super.key,
  });
  final bool showSecond, keepFirst;
  final Widget first, second;
  static final _spring = glass.GlassSpring.smooth(
    duration: const Duration(milliseconds: 232),
  );
  static final _calm = glass.GlassSpring.smooth(
    duration: const Duration(milliseconds: 172),
  );

  @override
  Widget build(BuildContext context) {
    final reduced = WikiMotion.reduced(context);
    final calm = context.design.motion == MotionChoice.calm;
    final target = showSecond ? 1.0 : 0.0;
    Widget content(Widget child, bool enabled) => IgnorePointer(
      ignoring: !enabled,
      child: ExcludeFocus(
        excluding: !enabled,
        child: ExcludeSemantics(
          excluding: !enabled,
          child: TickerMode(
            enabled: enabled,
            child: RepaintBoundary(child: child),
          ),
        ),
      ),
    );
    final a = content(first, !showSecond);
    final b = content(second, showSecond);
    return glass.SpringBuilder(
      value: target,
      spring: calm ? _calm : _spring,
      builder: (context, progress, _) {
        final t = reduced ? target : progress.clamp(0.0, 1.0);
        Widget layer(
          Widget child,
          double strength,
          double direction,
          bool keep,
        ) {
          return Offstage(
            offstage: strength == 0,
            child: Opacity(
              opacity: strength,
              child: Transform.translate(
                offset: Offset(0, (1 - strength) * direction * (calm ? 0 : 6)),
                child: keep || strength > 0 ? child : const SizedBox.shrink(),
              ),
            ),
          );
        }

        return ClipRect(
          clipBehavior: t == 0 || t == 1 ? Clip.none : Clip.hardEdge,
          child: _SwapStack(
            t,
            layer(a, 1 - t, -1, keepFirst || !showSecond),
            layer(b, t, 1, showSecond),
          ),
        );
      },
    );
  }
}

// Stack normally reports the larger child immediately. Interpolating just
// its reported height lets following rows reflow with the same spring as
// the opacity. Children keep their constraints (no per-frame text layout).
class _SwapStack extends MultiChildRenderObjectWidget {
  _SwapStack(this.progress, Widget a, Widget b) : super(children: [a, b]);
  final double progress;
  @override
  _SwapRenderStack createRenderObject(BuildContext context) =>
      _SwapRenderStack(progress);
  @override
  void updateRenderObject(BuildContext context, _SwapRenderStack renderObject) {
    renderObject.progress = progress;
  }
}

class _SwapRenderStack extends RenderStack {
  _SwapRenderStack(this._progress)
    : super(
        alignment: Alignment.topLeft,
        fit: StackFit.passthrough,
        clipBehavior: Clip.none,
      );
  double _progress;
  set progress(double value) {
    if (_progress == value) return;
    _progress = value;
    markNeedsLayout();
  }

  Size _blend(BoxConstraints limits, Size a, Size b) => limits.constrain(
    Size(
      a.width > b.width ? a.width : b.width,
      a.height + (b.height - a.height) * _progress,
    ),
  );
  @override
  Size computeDryLayout(BoxConstraints constraints) => _blend(
    constraints,
    firstChild!.getDryLayout(constraints),
    lastChild!.getDryLayout(constraints),
  );

  @override
  void performLayout() {
    super.performLayout();
    size = _blend(constraints, firstChild!.size, lastChild!.size);
  }
}
