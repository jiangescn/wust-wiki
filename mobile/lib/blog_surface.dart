import 'wiki_glass.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart' show SpringSimulation;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassSpring;

import 'archive_motion.dart';
import 'balanced_text.dart';
import 'expressive.dart';
import 'wiki_motion.dart';
import 'wiki_style.dart';
import 'wiki_sticker_flight.dart';

// blog-v3 color.scss: primary hue 220°, accent hue 180°.
Color blogTint(BuildContext context, double hue) {
  if (!WikiStyle.classic(context))
    return Theme.of(context).colorScheme.accent(hue);
  final dark = Theme.of(context).brightness == Brightness.dark;
  if (hue == 220)
    return dark ? const Color(0xff6699ff) : const Color(0xff1a66ff);
  // Colored text uses a deeper tone on paper; fills mix this tint into the surface.
  return HSLColor.fromAHSL(1, hue, .70, dark ? .72 : .34).toColor();
}

class BlogPanel extends StatelessWidget {
  const BlogPanel(
    this.child, {
    this.hue = 220,
    this.padding = const EdgeInsets.all(16),
    this.quiet = false,
    this.zone,
    this.tones,
    super.key,
  }) : assert(tones == null || zone == null);
  final Widget child;
  final double hue;
  final EdgeInsetsGeometry padding;
  final bool quiet;
  final ColorZone? zone;

  /// Use the same resolved foreground and surface as a per-tool entry.
  final AreaColors? tones;

  @override
  Widget build(BuildContext context) {
    final classic = WikiStyle.classic(context);
    final colors = Theme.of(context).colorScheme;
    final design = context.design;
    final accent = blogTint(context, hue);
    Color wash(double alpha) =>
        Color.alphaBlend(accent.withValues(alpha: alpha), colors.surface);
    final fill = classic
        ? quiet
              ? colors.surface
              : wash(.06)
        : quiet
        ? colors.panel
        : Color.lerp(colors.panel, colors.tone(hue), .72)!;
    final area = zone == null ? const AreaStyle() : design.style(zone!);
    final tones =
        this.tones ?? area.resolve(colors, fill: fill, fallbackAccent: accent);
    return Material(
      color: tones.fill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(
          design.corner(
            classic
                ? 16
                : quiet
                ? 22
                : 28,
          ),
        ),
        side: classic
            ? BorderSide(color: quiet ? colors.outlineVariant : wash(.26))
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: AreaContent(
        tones,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class BlogIcon extends StatelessWidget {
  const BlogIcon(this.icon, {this.hue = 220, super.key});
  final IconData icon;
  final double hue;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final local = AreaContent.accentOf(context);
    final classic = WikiStyle.classic(context);
    final themed = context.design.seed != null;
    final iconColor = wikiIconAccent(context, blogTint(context, hue));
    final background =
        local?.tint ??
        (classic || themed
            ? Color.alphaBlend(
                iconColor.withValues(alpha: classic ? .13 : .18),
                colors.surface,
              )
            : colors.tone(context.design.coloredIcons ? hue : 220.0));
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(
          classic
              ? 12
              : hue == 220
              ? 24
              : 14,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(classic ? 8 : 9),
        child: Icon(
          icon,
          color: local?.onTint ?? readableAccent(background, iconColor),
          size: 22,
        ),
      ),
    );
  }
}

class WikiMenuTile extends StatelessWidget {
  const WikiMenuTile({
    required this.leading,
    required this.label,
    required this.onTap,
    this.detail,
    super.key,
  });

  final Widget leading;
  final String label;
  final Widget? detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: leading,
    title: BalancedText(label),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ?detail,
        const SizedBox(width: 4),
        const Icon(Icons.chevron_right_rounded),
      ],
    ),
    onTap: onTap,
  );
}

class WikiPageMark extends StatelessWidget {
  const WikiPageMark(
    this.path,
    this.icon, {
    this.hue = 220,
    this.face,
    this.inTitle = false,
    super.key,
  });
  final String path;
  final IconData icon;
  final double hue;
  final Widget? face;
  final bool inTitle;

  @override
  Widget build(BuildContext context) {
    final mark = BlogIcon(icon, hue: hue);
    final child = face ?? mark;
    return WikiMotion.reduced(context) ||
            context.design.transitions.forScene(MotionScene.pages) ==
                PageEffect.none
        ? child
        : Hero(
            tag: ('wiki-page', path),
            transitionOnUserGestures: true,
            createRectTween: (begin, end) => PaperCoverRectTween.toHero(
              context: context,
              begin: begin,
              end: end,
              returning: !inTitle,
            ),
            flightShuttleBuilder: (context, animation, direction, from, to) {
              final pushing = direction == HeroFlightDirection.push;
              final source = pushing ? from : to;
              final destination = pushing ? to : from;
              final route = ModalRoute.of(destination)?.animation;
              final clock = route ?? animation;
              final progress = pushing ? clock : ReverseAnimation(clock);
              final sourceFace = (source.widget as Hero).child;
              final targetFace = (destination.widget as Hero).child;
              final beginPlane = PaperCoverPlane.fromHero(source);
              final endPlane = PaperCoverPlane.fromHero(destination);
              final box = destination.findRenderObject();
              final faceSize =
                  box is RenderBox && box.hasSize && !box.size.isEmpty
                  ? box.size
                  : const Size.square(38);
              Widget paper(Widget face) => PaperCoverFlight(
                animation: clock,
                faceSize: faceSize,
                beginPlane: beginPlane,
                endPlane: endPlane,
                child: FittedBox(fit: BoxFit.fill, child: face),
              );

              final sameFace =
                  sourceFace is BlogIcon &&
                  targetFace is BlogIcon &&
                  sourceFace.icon == targetFace.icon &&
                  sourceFace.hue == targetFace.hue;
              final swap = clock.drive(
                CurveTween(
                  curve: const Interval(.88, .98, curve: Curves.easeInOut),
                ),
              );
              // Capture both faces even before either has faded into view.
              final visible = Tween<double>(begin: 1 / 255, end: 1);
              return WikiStickerRipple(
                progress: progress,
                color: blogTint(context, hue),
                child: sameFace
                    ? paper(sourceFace)
                    : Stack(
                        clipBehavior: Clip.none,
                        fit: StackFit.expand,
                        children: [
                          FadeTransition(
                            opacity: ReverseAnimation(swap).drive(visible),
                            child: paper(sourceFace),
                          ),
                          FadeTransition(
                            opacity: swap.drive(visible),
                            child: paper(targetFace),
                          ),
                        ],
                      ),
              );
            },
            child: child,
          );
  }
}

class WikiStickerRipple extends StatelessWidget {
  const WikiStickerRipple({
    required this.progress,
    required this.color,
    required this.child,
    super.key,
  });

  final Animation<double> progress;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => WikiMotion.reduced(context)
      ? child
      : RepaintBoundary(
          child: CustomPaint(
            foregroundPainter: StickerRipplePainter(progress, color),
            child: child,
          ),
        );
}

class StickerRipplePainter extends CustomPainter {
  StickerRipplePainter(this.progress, this.color) : super(repaint: progress);

  final Animation<double> progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final t = ((progress.value - .72) / .28).clamp(0.0, 1.0);
    if (size.isEmpty || t == 0 || t == 1) return;
    final bounds = Offset.zero & size;
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(bounds, const Radius.circular(12)),
    );
    for (final lag in [0.0, .20]) {
      final phase = ((t - lag) / (1 - lag)).clamp(0.0, 1.0);
      final alpha = math.sin(math.pi * phase);
      if (alpha <= 0) continue;
      final radius =
          size.shortestSide * (.12 + .64 * WikiMotion.ease.transform(phase));
      canvas.drawCircle(
        bounds.center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = color.withValues(alpha: alpha * .50),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(StickerRipplePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

class WikiPageTitle extends StatelessWidget {
  const WikiPageTitle(this.title, {this.mark, this.markColors, super.key});
  final String title;
  final WikiPageMark? mark;
  final AreaColors? markColors;

  @override
  Widget build(BuildContext context) {
    final label = Text(title, maxLines: 1, overflow: TextOverflow.ellipsis);
    final text = ContentReveal(
      title.runes.length <= 7
          ? Align(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: 1,
              child: FittedBox(fit: BoxFit.scaleDown, child: label),
            )
          : label,
      revision: title,
      revealFromEdge: true,
      axis: ArchiveRevealAxis.horizontal,
    );
    if (mark == null) return text;
    return Row(
      children: [
        ExcludeSemantics(
          child: WikiPageMark(
            mark!.path,
            mark!.icon,
            hue: mark!.hue,
            face: markColors?.accentChanged == true
                ? AreaContent(
                    markColors!,
                    child: BlogIcon(mark!.icon, hue: mark!.hue),
                  )
                : null,
            inTitle: true,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: text),
      ],
    );
  }
}

// Preserve the timed Wenku8 title hand-off and the staggered timetable.
// Other surfaces settle in place without hiding a focused field or list.
class ContentReveal extends StatefulWidget {
  const ContentReveal(
    this.child, {
    this.revision,
    this.axis = ArchiveRevealAxis.vertical,
    this.revealFromEdge = false,
    super.key,
  }) : grouped = false,
       lift = false;
  const ContentReveal.grouped(this.child, {this.revision, super.key})
    : axis = ArchiveRevealAxis.vertical,
      revealFromEdge = false,
      grouped = true,
      lift = true;
  const ContentReveal.sequence(
    this.child, {
    this.revision,
    this.revealFromEdge = false,
    super.key,
  }) : axis = ArchiveRevealAxis.vertical,
       grouped = true,
       lift = false;
  final Widget child;
  final Object? revision;
  final ArchiveRevealAxis axis;
  final bool grouped, revealFromEdge;
  final bool lift;
  @override
  State<ContentReveal> createState() => _ContentRevealState();
}

class _ContentRevealState extends State<ContentReveal>
    with SingleTickerProviderStateMixin {
  late final clock = AnimationController(
    vsync: this,
    duration: WikiMotion.enter,
  );
  late final rise = clock.drive(CurveTween(curve: WikiMotion.ease));
  bool get labelsOnly =>
      widget.grouped && !widget.lift && !widget.revealFromEdge;
  bool? reduced;
  bool settle = false, gentle = false;
  Animation<double>? arrival;
  static final _spring = GlassSpring.smooth(
    duration: const Duration(milliseconds: 280),
  );

  void settleContent({bool entering = false}) {
    // Seed velocity, not position, when redirecting a visible surface.
    final v = entering
        ? 0.0
        : (clock.velocity - (gentle ? 3.0 : 6.0)).clamp(-8.0, 0.0).toDouble();
    clock.animateWith(
      SpringSimulation(_spring, clock.value, 1, v, snapToEnd: true),
    );
  }

  void startOnArrival(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    final route = arrival;
    route?.removeStatusListener(startOnArrival);
    arrival = null;
    clock.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (labelsOnly) return;
    final next =
        WikiMotion.reduced(context) ||
        context.design.transitions.forScene(MotionScene.pages) ==
            PageEffect.none;
    settle = !widget.revealFromEdge && !WikiStyle.classic(context);
    gentle = context.design.motion == MotionChoice.calm;
    if (settle && !next) {
      arrival?.removeStatusListener(startOnArrival);
      arrival = null;
      if (reduced == null) {
        // A route in flight already moves the entire subtree. Avoid a
        // second reveal after landing, especially on cached pages.
        final route = ModalRoute.of(context)?.animation;
        if (route?.isAnimating == true ||
            !TickerMode.valuesOf(context).enabled) {
          clock.value = 1;
        } else {
          clock.value = gentle ? .8 : .42;
          settleContent(entering: true);
        }
      }
    } else if (next) {
      arrival?.removeStatusListener(startOnArrival);
      arrival = null;
      clock.value = 1;
    } else if (reduced == null) {
      final route = ModalRoute.of(context)?.animation;
      arrival = route;
      if (route == null) {
        startOnArrival(AnimationStatus.completed);
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || arrival != route) return;
          route.addStatusListener(startOnArrival);
          startOnArrival(route.status);
        });
      }
    }
    reduced = next;
  }

  @override
  void didUpdateWidget(ContentReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!labelsOnly &&
        oldWidget.revision != widget.revision &&
        reduced == false &&
        arrival == null) {
      if (settle) {
        settleContent();
      } else {
        clock.forward(from: widget.grouped ? .20 : .0);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (labelsOnly) {
      return ArchiveBatch(revision: widget.revision, child: widget.child);
    }
    if (reduced == true) return widget.child;
    if (settle) {
      final surface = widget.grouped
          ? ArchiveBatch(revision: widget.revision, child: widget.child)
          : widget.child;
      return AnimatedBuilder(
        animation: clock,
        child: RepaintBoundary(child: surface),
        builder: (_, child) {
          final travel = (1 - clock.value) * (gentle ? 4.0 : 12.0);
          return Transform.translate(
            offset: widget.axis == ArchiveRevealAxis.horizontal
                ? Offset(travel, 0)
                : Offset(0, travel),
            child: widget.grouped && !widget.lift
                ? child
                : Opacity(opacity: .78 + .22 * clock.value, child: child),
          );
        },
      );
    }
    if (widget.grouped) {
      final parts = widget.revealFromEdge
          ? ArchiveMotionScope(animation: clock, child: widget.child)
          : ArchiveBatch(revision: widget.revision, child: widget.child);
      if (!widget.lift) return parts;
      return AnimatedBuilder(
        animation: rise,
        child: RepaintBoundary(child: parts),
        builder: (_, child) => Transform.translate(
          offset: Offset(0, 10 * (1 - rise.value)),
          child: Opacity(opacity: .68 + .32 * rise.value, child: child),
        ),
      );
    }
    return ArchiveReveal(
      animation: clock,
      axis: widget.axis,
      travel: widget.axis == ArchiveRevealAxis.horizontal
          ? const Offset(-10, 0)
          : const Offset(0, 8),
      child: widget.child,
    );
  }

  @override
  void dispose() {
    arrival?.removeStatusListener(startOnArrival);
    clock.dispose();
    super.dispose();
  }
}

// Adapted from the press/cancel handling in Wenku8's app_ui.dart.
class WikiPress extends StatefulWidget {
  const WikiPress({required this.onTap, required this.child, super.key});
  final VoidCallback onTap;
  final Widget child;
  @override
  State<WikiPress> createState() => _WikiPressState();
}

class _WikiPressState extends State<WikiPress> {
  bool pressed = false, cancelled = false;
  @override
  Widget build(BuildContext context) {
    if (WikiStyle.glass(context, GlassArea.press)) {
      return WikiElastic(
        growth: 4,
        pull: 4,
        child: InkWell(
          splashFactory: NoSplash.splashFactory,
          highlightColor: Theme.of(context).colorScheme.primary
              .withValues(alpha: .08),
          onTap: widget.onTap,
          child: widget.child,
        ),
      );
    }
    return AnimatedScale(
      scale: pressed && !MediaQuery.disableAnimationsOf(context) ? .97 : 1,
      curve: WikiMotion.settle,
      duration: MediaQuery.disableAnimationsOf(context) || cancelled
          ? Duration.zero
          : (pressed ? WikiMotion.contact : WikiMotion.enter),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        splashFactory: WikiMotion.reduced(context)
            ? NoSplash.splashFactory
            : InkRipple.splashFactory,
        splashColor: Theme.of(context).colorScheme.primary
            .withValues(alpha: .20),
        onTap: widget.onTap,
        onTapCancel: () => cancelled = true,
        onHighlightChanged: (value) => setState(() {
          pressed = value;
          if (value) cancelled = false;
        }),
        child: widget.child,
      ),
    );
  }
}
