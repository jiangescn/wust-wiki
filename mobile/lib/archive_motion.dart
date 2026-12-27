import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'wiki_style.dart';

/// A route/batch lends its finite clock to foreground labels and rules. Parts
/// never start their own ticker, and newly scrolled-in content stays static.
class ArchiveMotionScope extends InheritedWidget {
  const ArchiveMotionScope({
    super.key,
    required this.animation,
    required super.child,
    this.enabled = true,
    this.labels = false,
    this.start = .03,
    this.end = .94,
  });

  final Animation<double> animation;
  final bool enabled, labels;
  final double start, end;

  static Widget label(BuildContext context, Widget child) {
    final scope = maybeOf(context);
    if (scope == null || !scope.enabled || !scope.labels) return child;
    final reveal = ArchiveReveal(
      animation: scope.animation,
      axis: ArchiveRevealAxis.horizontal,
      start: scope.start,
      end: scope.end,
      travel: Offset.zero,
      inline: true,
      child: child,
    );
    if (child is! Text) return reveal;
    // A two-character label in an Expanded tablet row would otherwise
    // finish in the first few pixels of a full-width sweep. Let Text shape
    // itself once at the available measure and clip its natural bounds.
    return Align(
      alignment: switch (child.textAlign ??
          DefaultTextStyle.of(context).textAlign) {
        TextAlign.center => Alignment.center,
        TextAlign.end => AlignmentDirectional.centerEnd,
        TextAlign.right => Alignment.centerRight,
        TextAlign.left => Alignment.centerLeft,
        _ => AlignmentDirectional.centerStart,
      },
      widthFactor: 1,
      heightFactor: 1,
      child: reveal,
    );
  }

  static ArchiveMotionScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ArchiveMotionScope>();

  @override
  bool updateShouldNotify(ArchiveMotionScope oldWidget) =>
      animation != oldWidget.animation ||
      enabled != oldWidget.enabled ||
      labels != oldWidget.labels ||
      start != oldWidget.start ||
      end != oldWidget.end;
}

/// A committed tab change or a new result starts one finite clock. Keep the
/// same subtree and listen at paint time, including for cached, nested lists.
class ArchiveBatch extends StatefulWidget {
  const ArchiveBatch({
    super.key,
    required this.child,
    this.revision,
    this.scene = MotionScene.pages,
    this.playOnMount,
    this.active = true,
  });

  final Widget child;
  final Object? revision;
  final MotionScene scene;
  // Nested, lazily mounted rows normally just inherit the existing clock.
  // Explicitly opt in only for a page whose initial request can finish late.
  final bool? playOnMount;
  final bool active;

  @override
  State<ArchiveBatch> createState() => _ArchiveBatchState();
}

class _ArchiveBatchState extends State<ArchiveBatch>
    with SingleTickerProviderStateMixin {
  late final clock = AnimationController(vsync: this, value: 1);
  Animation<double>? parent, combined;
  bool first = true;
  bool changed = false;

  @override
  void didUpdateWidget(ArchiveBatch oldWidget) {
    super.didUpdateWidget(oldWidget);
    changed =
        oldWidget.revision != widget.revision ||
        !oldWidget.active && widget.active;
  }

  @override
  Widget build(BuildContext context) {
    final design = context.design;
    final scope = ArchiveMotionScope.maybeOf(context);
    final allowed =
        !MediaQuery.disableAnimationsOf(context) &&
        design.motion != MotionChoice.off;
    final inherited = allowed && scope != null && scope.labels && scope.enabled
        ? scope.animation
        : null;
    final enabled =
        allowed && design.transitions.forScene(widget.scene) != PageEffect.none;
    final visible = widget.active && TickerMode.valuesOf(context).enabled;
    final calm = design.motion == MotionChoice.calm;
    final initial =
        widget.playOnMount != false &&
        (scope?.labels != true ||
            widget.playOnMount == true && inherited?.value == 1);
    if (!enabled || !visible) {
      if (clock.value != 1 || clock.isAnimating) clock.value = 1;
    } else if (changed || first && initial) {
      clock.duration = design.transitions.duration(
        Duration(milliseconds: calm ? 240 : 410),
      );
      // Fast successive responses share the beginning of the current sweep.
      if (!clock.isAnimating || clock.value > .35) clock.forward(from: 0);
    }
    first = changed = false;
    if (parent != inherited) {
      parent = inherited;
      combined = inherited == null
          ? null
          : AnimationMin<double>(inherited, clock);
    }
    return ArchiveMotionScope(
      animation: combined ?? clock,
      labels: true,
      enabled: enabled || inherited != null,
      child: widget.child,
    );
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }
}

/// Keep Text's layout, selection and accessibility behavior. Only opt in
/// read-only labels, never the editable text of a search field or PIN pad.
class ArchiveText extends StatelessWidget {
  const ArchiveText(
    this.data, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
  });

  final String data;
  final TextStyle? style;
  final StrutStyle? strutStyle;
  final TextAlign? textAlign;
  final bool? softWrap;
  final TextOverflow? overflow;
  final TextScaler? textScaler;
  final int? maxLines;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) => ArchiveMotionScope.label(
    context,
    Text(
      data,
      style: style,
      strutStyle: strutStyle,
      textAlign: textAlign,
      softWrap: softWrap,
      overflow: overflow,
      textScaler: textScaler,
      maxLines: maxLines,
      semanticsLabel: semanticsLabel,
    ),
  );
}

/// Opt in plain text, fitted values or selectable fields without animating
/// their surrounding card, touch target, scroll view or input controls.
class ArchiveLabel extends StatelessWidget {
  const ArchiveLabel({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      ArchiveMotionScope.label(context, child);
}

enum ArchiveRevealAxis { horizontal, vertical }

/// Crisp terminal assembly: the rule opens first, followed by its address and
/// heading. The material behind it is not faded, filtered or re-laid out.
class ArchivePart extends StatelessWidget {
  const ArchivePart({
    super.key,
    required this.child,
    this.start = .08,
    this.end = .72,
    this.axis = ArchiveRevealAxis.horizontal,
    this.travel = Offset.zero,
  }) : rise = false;

  ArchivePart.staggered(int index, {required this.child, super.key})
    : start = .06 + .075 * math.min(index, 5),
      end = .56 + .085 * math.min(index, 5),
      axis = ArchiveRevealAxis.vertical,
      travel = Offset.zero,
      rise = true;

  final Widget child;
  final double start;
  final double end;
  final ArchiveRevealAxis axis;
  final Offset travel;
  final bool rise;

  @override
  Widget build(BuildContext context) {
    final scope = ArchiveMotionScope.maybeOf(context);
    if (scope == null ||
        !scope.enabled ||
        MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    if (rise && scope.labels) {
      return ArchiveMotionScope(
        animation: scope.animation,
        labels: true,
        start: start * .55,
        end: .40 + end * .60,
        child: child,
      );
    }
    if (rise) {
      return AnimatedBuilder(
        animation: scope.animation,
        child: child,
        builder: (_, child) {
          final progress = const Cubic(.22, .61, .36, 1).transform(
            ((scope.animation.value - start) / (end - start)).clamp(0.0, 1.0),
          );
          return Transform.translate(
            offset: Offset(0, 8 * (1 - progress)),
            child: Transform.scale(
              scale: .985 + .015 * progress,
              child: Opacity(opacity: .30 + .70 * progress, child: child),
            ),
          );
        },
      );
    }
    return ArchiveReveal(
      animation: scope.animation,
      start: start,
      end: end,
      axis: axis,
      travel: travel,
      child: scope.labels
          ? ArchiveMotionScope(animation: scope.animation, child: child)
          : child,
    );
  }
}

/// Headers retain a layer. Inline text uses the surrounding row's layer
/// and keeps its original touch target and accessibility label throughout.
class ArchiveReveal extends SingleChildRenderObjectWidget {
  ArchiveReveal({
    super.key,
    required this.animation,
    required Widget child,
    this.start = 0,
    this.end = 1,
    this.axis = ArchiveRevealAxis.vertical,
    this.travel = const Offset(-8, -6),
    this.inline = false,
  }) : assert(start >= 0 && start < end && end <= 1),
       assert(!inline || travel == Offset.zero),
       super(child: inline ? child : RepaintBoundary(child: child));

  final Animation<double> animation;
  final double start;
  final double end;
  final ArchiveRevealAxis axis;
  final Offset travel;
  final bool inline;

  @override
  ArchiveRevealRender createRenderObject(BuildContext context) =>
      ArchiveRevealRender(animation, start, end, axis, travel, inline);

  @override
  void updateRenderObject(
    BuildContext context,
    ArchiveRevealRender renderObject,
  ) => renderObject.update(animation, start, end, axis, travel, inline);
}

abstract class _ArchiveAnimatedRender extends RenderProxyBox {
  _ArchiveAnimatedRender(this._animation);

  Animation<double> _animation;
  Animation<double> get animation => _animation;
  int debugLayoutCount = 0;
  int debugPaintCount = 0;

  void tick() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  void updateAnimation(Animation<double> value) {
    if (_animation == value) return;
    if (attached) _animation.removeListener(tick);
    _animation = value;
    if (attached) _animation.addListener(tick);
  }

  void recordPaint() {
    assert(() {
      debugPaintCount++;
      return true;
    }());
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _animation.addListener(tick);
  }

  @override
  void detach() {
    _animation.removeListener(tick);
    super.detach();
  }

  @override
  void performLayout() {
    super.performLayout();
    assert(() {
      debugLayoutCount++;
      return true;
    }());
  }
}

class ArchiveRevealRender extends _ArchiveAnimatedRender {
  ArchiveRevealRender(
    super.animation,
    this._start,
    this._end,
    this._axis,
    this._travel,
    this._inline,
  );

  bool _inline;

  double _start;
  double _end;
  ArchiveRevealAxis _axis;
  Offset _travel;
  final _clipLayer = LayerHandle<ClipRectLayer>();
  final _transformLayer = LayerHandle<TransformLayer>();
  double? _observedProgress;

  @override
  void tick() {
    final next = progress;
    final previous = _observedProgress;
    if (previous == next) return;
    _observedProgress = next;
    markNeedsPaint();
    // A batch clock continues after its early rows have landed. Those rows
    // need neither another paint nor a fresh accessibility tree every frame.
    // Keep listening: reversing the shared clock must reveal the same path.
    if (!_inline && (previous == null || (previous >= .05) != (next >= .05))) {
      markNeedsSemanticsUpdate();
    }
  }

  double get progress => Interval(
    _start,
    _end,
    curve: Curves.easeOutCubic,
  ).transform(animation.value.clamp(0.0, 1.0));

  Offset get displacement => _travel * (1 - progress);

  Rect get viewport => Rect.fromLTWH(
    0,
    0,
    size.width * (_axis == ArchiveRevealAxis.horizontal ? progress : 1),
    size.height * (_axis == ArchiveRevealAxis.vertical ? progress : 1),
  );

  Matrix4 get _transform =>
      Matrix4.translationValues(displacement.dx, displacement.dy, 0);

  void update(
    Animation<double> value,
    double start,
    double end,
    ArchiveRevealAxis axis,
    Offset travel,
    bool inline,
  ) {
    if (animation == value &&
        _start == start &&
        _end == end &&
        _axis == axis &&
        _travel == travel &&
        _inline == inline)
      return;
    updateAnimation(value);
    _inline = inline;
    _start = start;
    _end = end;
    _axis = axis;
    _travel = travel;
    _observedProgress = progress;
    super.tick();
  }

  @override
  Rect get paintBounds => (Offset.zero & size).inflate(_travel.distance);

  @override
  void paint(PaintingContext context, Offset offset) {
    recordPaint();
    if (child == null || size.isEmpty || progress == 0) return;
    if (progress == 1) {
      _clipLayer.layer = null;
      _transformLayer.layer = null;
      super.paint(context, offset);
      return;
    }
    if (_travel == Offset.zero) {
      _transformLayer.layer = null;
      _paintClip(context, offset);
      return;
    }
    _transformLayer.layer = context.pushTransform(
      needsCompositing,
      offset,
      _transform,
      _paintClip,
      oldLayer: _transformLayer.layer,
    );
  }

  void _paintClip(PaintingContext context, Offset offset) {
    _clipLayer.layer = context.pushClipRect(
      needsCompositing,
      offset,
      viewport,
      super.paint,
      clipBehavior: Clip.hardEdge,
      oldLayer: _clipLayer.layer,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_transform);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (_inline) return super.hitTest(result, position: position);
    if (progress < .05 || !viewport.shift(displacement).contains(position)) {
      return false;
    }
    return result.addWithPaintTransform(
      transform: _transform,
      position: position,
      hitTest: (result, position) => super.hitTest(result, position: position),
    );
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_inline || progress >= .05) super.visitChildrenForSemantics(visitor);
  }

  @override
  void dispose() {
    _clipLayer.layer = null;
    _transformLayer.layer = null;
    super.dispose();
  }
}

enum ArchivePlaneKind { incoming, outgoing, sheet }

/// Archive sheets exchange on a shallow diagonal. Unlike a page-wide fade,
/// opaque text stays crisp and the previous sheet remains under the reveal.
/// No perspective/scale is applied to live glass or its hit-test coordinates.
class ArchivePlaneTransition extends SingleChildRenderObjectWidget {
  const ArchivePlaneTransition({
    super.key,
    required this.animation,
    required super.child,
    this.kind = ArchivePlaneKind.incoming,
    this.direction = 1,
    this.bottomClearance = 24,
    this.linear = false,
  });

  final Animation<double> animation;
  final ArchivePlaneKind kind;
  final double direction;
  final double bottomClearance;

  /// True for a finger or a spring which already supplies the easing curve.
  final bool linear;

  @override
  ArchivePlaneRender createRenderObject(BuildContext context) =>
      ArchivePlaneRender(animation, kind, direction, bottomClearance, linear);

  @override
  void updateRenderObject(
    BuildContext context,
    ArchivePlaneRender renderObject,
  ) => renderObject.update(animation, kind, direction, bottomClearance, linear);
}

class ArchivePlaneRender extends _ArchiveAnimatedRender {
  ArchivePlaneRender(
    super.animation,
    this._kind,
    this._direction,
    this._bottomClearance,
    this._linear,
  );

  ArchivePlaneKind _kind;
  double _direction;
  double _bottomClearance;
  bool _linear;
  final _clipLayer = LayerHandle<ClipPathLayer>();
  final _transformLayer = LayerHandle<TransformLayer>();

  // The same path is used when reversed midway: no status-dependent jump.
  double get progress => _linear
      ? animation.value.clamp(0.0, 1.0)
      : const Cubic(
          .18,
          .72,
          .18,
          1,
        ).transform(animation.value.clamp(0.0, 1.0));

  Offset get displacement => switch (_kind) {
    ArchivePlaneKind.incoming => Offset(
      -24 * _direction * (1 - progress),
      12 * (1 - progress),
    ),
    ArchivePlaneKind.outgoing => Offset(
      10 * _direction * progress,
      -4 * progress,
    ),
    ArchivePlaneKind.sheet => Offset(
      -18 * (1 - progress),
      (size.height + _bottomClearance) * (1 - progress),
    ),
  };

  Path get viewport => turnViewport(size, progress, _direction);

  static Path turnViewport(Size size, double progress, double direction) {
    final slant = math.min(180.0, size.width * .46);
    final edge = (size.width + slant) * progress;
    double x(double value) => direction >= 0 ? value : size.width - value;
    return Path()
      ..moveTo(x(0), 0)
      ..lineTo(x(edge), 0)
      ..lineTo(x(edge - slant), size.height)
      ..lineTo(x(0), size.height)
      ..close();
  }

  Matrix4 get _transform =>
      Matrix4.translationValues(displacement.dx, displacement.dy, 0);

  void update(
    Animation<double> value,
    ArchivePlaneKind kind,
    double direction,
    double bottomClearance,
    bool linear,
  ) {
    updateAnimation(value);
    _kind = kind;
    _direction = direction;
    _bottomClearance = bottomClearance;
    _linear = linear;
    tick();
  }

  @override
  Rect get paintBounds => (Offset.zero & size).expandToInclude(
    (Offset.zero & size).shift(displacement),
  );

  void _paintPlane(PaintingContext context, Offset offset) {
    _transformLayer.layer = context.pushTransform(
      needsCompositing,
      offset,
      _transform,
      super.paint,
      oldLayer: _transformLayer.layer,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    recordPaint();
    if (child == null || size.isEmpty) return;
    if (_kind != ArchivePlaneKind.outgoing && progress == 0) return;
    if (_kind != ArchivePlaneKind.outgoing && progress == 1) {
      _clipLayer.layer = null;
      _transformLayer.layer = null;
      super.paint(context, offset);
    } else if (_kind == ArchivePlaneKind.incoming) {
      _clipLayer.layer = context.pushClipPath(
        needsCompositing,
        offset,
        Offset.zero & size,
        viewport,
        _paintPlane,
        clipBehavior: Clip.hardEdge,
        oldLayer: _clipLayer.layer,
      );
    } else {
      _clipLayer.layer = null;
      _paintPlane(context, offset);
    }
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_transform);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (_kind == ArchivePlaneKind.incoming &&
        (progress < .05 || (progress < 1 && !viewport.contains(position)))) {
      return false;
    }
    if (_kind == ArchivePlaneKind.sheet && progress < .05) return false;
    return result.addWithPaintTransform(
      transform: _transform,
      position: position,
      hitTest: (result, position) => super.hitTest(result, position: position),
    );
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (progress >= .05 || _kind == ArchivePlaneKind.outgoing) {
      super.visitChildrenForSemantics(visitor);
    }
  }

  @override
  void dispose() {
    _clipLayer.layer = null;
    _transformLayer.layer = null;
    super.dispose();
  }
}
