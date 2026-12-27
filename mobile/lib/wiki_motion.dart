import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show ClipPathLayer, LayerHandle, RenderStack;

import 'wiki_style.dart';

import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;

import 'archive_motion.dart';
import 'page_effect.dart';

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
      MediaQuery.disableAnimationsOf(context) ||
      context.design.motion == MotionChoice.off;

  static bool menusOff(BuildContext context) =>
      reduced(context) ||
      context.design.transitions.menuEffect == MenuEffect.none;

  static AnimationStyle menuStyle(
    BuildContext context, {
    bool surface = false,
  }) {
    if (menusOff(context)) return AnimationStyle.noAnimation;
    final settings = context.design.transitions;
    final simple = settings.menuEffect == MenuEffect.simple;
    return AnimationStyle(
      duration: settings.duration(
        simple
            ? const Duration(milliseconds: 185)
            : surface
            ? enter
            : const Duration(milliseconds: 300),
      ),
      reverseDuration: settings.duration(
        simple
            ? const Duration(milliseconds: 145)
            : surface
            ? exit
            : const Duration(milliseconds: 300),
      ),
      curve: surface ? ease : null,
      reverseCurve: surface ? Curves.easeInCubic : null,
    );
  }

  static SpringDescription springFor(
    BuildContext context,
    PageEffect effect,
    int ms,
  ) {
    final design = context.design;
    final settings = design.transitions;
    final spring =
        effect == PageEffect.spring && design.motion == MotionChoice.full;
    return glass.GlassSpring.smooth(
      duration: settings.duration(Duration(milliseconds: ms)),
      extraBounce: spring ? settings.bounce * settings.bounce * .36 : 0,
    );
  }
}

Future<T?> showWikiSheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      sheetAnimationStyle: WikiMotion.menuStyle(context, surface: true),
      builder: (context) => ArchiveMotionScope(
        animation: ModalRoute.of(context)!.animation!,
        enabled: !WikiMotion.menusOff(context),
        child: builder(context),
      ),
    );

Future<T?> showWikiDialog<T>(BuildContext context, WidgetBuilder builder) =>
    showDialog<T>(
      context: context,
      builder: builder,
      animationStyle: WikiMotion.menuStyle(context, surface: true),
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

  @override
  Widget build(BuildContext context) {
    final effect = pageEffectOf(context, MotionScene.pages);
    final reduced = effect == PageEffect.none;
    final paper = Theme.of(context).scaffoldBackgroundColor;
    final direction = Directionality.of(context) == TextDirection.ltr
        ? 1.0
        : -1.0;
    final calm = context.design.motion == MotionChoice.calm;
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
        value: reduced ? 0 : target,
        spring: WikiMotion.springFor(context, effect, 285),
        builder: (context, value, _) {
          final t = reduced ? target : value.clamp(0.0, 1.0);
          return Stack(
            fit: StackFit.expand,
            children: [
              Offstage(
                offstage: t == 1,
                child: PagePlane(
                  effect: effect,
                  cover: t,
                  direction: direction,
                  calm: calm,
                  child: back,
                ),
              ),
              Offstage(
                offstage: t == 0,
                child: PagePlane(
                  effect: effect,
                  enter: t,
                  direction: direction,
                  calm: calm,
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
    this.keepSecond = false,
    this.editor = false,
    super.key,
  });
  final bool showSecond, keepFirst, keepSecond, editor;
  final Widget first, second;

  @override
  Widget build(BuildContext context) {
    final selected = pageEffectOf(context, MotionScene.cards);
    // Editing changes the tools on the current surface. Keep the original
    // in-place spring even when other cards use a page turn.
    final effect = editor && selected == PageEffect.turn
        ? PageEffect.spring
        : selected;
    final reduced = effect == PageEffect.none;
    final calm = context.design.motion == MotionChoice.calm;
    final direction = Directionality.of(context) == TextDirection.ltr
        ? 1.0
        : -1.0;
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
      value: reduced ? 0 : target,
      spring: WikiMotion.springFor(context, effect, calm ? 172 : 232),
      builder: (context, progress, _) {
        final t = reduced ? target : progress.clamp(0.0, 1.0);
        Widget layer(Widget child, {required bool front, required bool keep}) {
          final hidden = front ? t == 0 : t == 1;
          return Offstage(
            offstage: hidden,
            child: PagePlane(
              effect: effect,
              enter: front ? t : 1,
              cover: front ? 0 : t,
              calm: calm,
              card: true,
              direction: direction,
              child: keep || !hidden ? child : const SizedBox.shrink(),
            ),
          );
        }

        return ClipRect(
          clipBehavior: t == 0 || t == 1 ? Clip.none : Clip.hardEdge,
          child: _SwapStack(
            t,
            effect == PageEffect.turn ? direction : null,
            layer(a, front: false, keep: keepFirst || !showSecond),
            layer(b, front: true, keep: keepSecond || showSecond),
          ),
        );
      },
    );
  }
}

/// Interpolate only the panel height. The expanded rows retain their natural
/// size and are exposed from the top, without applying a page transition.
class WikiDisclosure extends StatelessWidget {
  const WikiDisclosure({
    super.key,
    required this.progress,
    required this.closedHeight,
    required this.summary,
    required this.details,
  });

  final double progress, closedHeight;
  final Widget summary, details;

  @override
  Widget build(BuildContext context) {
    final closed = progress == 0;
    return ClipRect(
      clipBehavior: closed || progress == 1 ? Clip.none : Clip.hardEdge,
      child: _SwapStack(
        progress,
        null,
        SizedBox(
          height: closedHeight,
          child: Offstage(
            offstage: !closed,
            child: ExcludeFocus(excluding: !closed, child: summary),
          ),
        ),
        Offstage(
          offstage: closed,
          child: TickerMode(
            enabled: !closed,
            child: ExcludeFocus(
              excluding: progress != 1,
              child: IgnorePointer(ignoring: progress != 1, child: details),
            ),
          ),
        ),
      ),
    );
  }
}

// Stack normally reports the larger child immediately. Interpolating just
// its reported height lets following rows reflow with the same spring as
// the opacity. Children keep their constraints (no per-frame text layout).
class _SwapStack extends MultiChildRenderObjectWidget {
  _SwapStack(this.progress, this.turnDirection, Widget a, Widget b)
    : super(children: [a, b]);
  final double progress;
  final double? turnDirection;
  @override
  _SwapRenderStack createRenderObject(BuildContext context) =>
      _SwapRenderStack(progress, turnDirection);
  @override
  void updateRenderObject(BuildContext context, _SwapRenderStack renderObject) {
    renderObject
      ..progress = progress
      ..turnDirection = turnDirection;
  }
}

class _SwapRenderStack extends RenderStack {
  _SwapRenderStack(this._progress, this._turnDirection)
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

  double? _turnDirection;
  set turnDirection(double? value) {
    if (_turnDirection == value) return;
    _turnDirection = value;
    markNeedsPaint();
  }

  final _outgoingClip = LayerHandle<ClipPathLayer>();

  @override
  void paintStack(PaintingContext context, Offset offset) {
    final direction = _turnDirection;
    if (direction == null || _progress == 0 || _progress == 1) {
      _outgoingClip.layer = null;
      super.paintStack(context, offset);
      return;
    }

    // Transparent cards share a surface. Clip the old text to the exact
    // complement of the incoming page, measured at its own natural height.
    final bounds = Offset.zero & size;
    final incoming = ArchivePlaneRender.turnViewport(
      lastChild!.size,
      _progress,
      direction,
    );
    final remaining = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(bounds)
      ..addPath(incoming, Offset.zero);
    _outgoingClip.layer = context.pushClipPath(
      needsCompositing,
      offset,
      bounds,
      remaining,
      (c, o) => c.paintChild(firstChild!, o),
      clipBehavior: Clip.hardEdge,
      oldLayer: _outgoingClip.layer,
    );
    context.paintChild(lastChild!, offset);
  }

  @override
  void dispose() {
    _outgoingClip.layer = null;
    super.dispose();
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
