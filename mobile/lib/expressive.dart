import 'responsive_layout.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'wiki_style.dart';
import 'wiki_motion.dart';

/// The Wiki palette uses blue for actions, jade for campus life and apricot for
/// reminders. Android's optional accent is a seed, never a raw text color.
ThemeData expressiveTheme(Brightness brightness, {Color? systemSeed}) {
  final dark = brightness == Brightness.dark;
  final base = ColorScheme.fromSeed(
    seedColor: systemSeed ?? const Color(0xff275ce8),
    brightness: brightness,
    dynamicSchemeVariant: systemSeed == null
        ? DynamicSchemeVariant.vibrant
        : DynamicSchemeVariant.tonalSpot,
  );
  final c = systemSeed != null
      ? base
      : base.copyWith(
          primary: dark ? const Color(0xffafc7ff) : const Color(0xff2455ce),
          onPrimary: dark ? const Color(0xff002c78) : Colors.white,
          primaryContainer: dark
              ? const Color(0xff233f79)
              : const Color(0xffdbe6ff),
          onPrimaryContainer: dark
              ? const Color(0xffe1eaff)
              : const Color(0xff0c317f),
          secondary: dark ? const Color(0xff7cdbc9) : const Color(0xff006b5d),
          onSecondary: dark ? const Color(0xff00382f) : Colors.white,
          secondaryContainer: dark
              ? const Color(0xff124f48)
              : const Color(0xffb3f1e2),
          onSecondaryContainer: dark
              ? const Color(0xffb6f9e9)
              : const Color(0xff00493f),
          tertiary: dark ? const Color(0xffffb78d) : const Color(0xff934209),
          onTertiary: dark ? const Color(0xff542300) : Colors.white,
          tertiaryContainer: dark
              ? const Color(0xff653419)
              : const Color(0xffffdec8),
          onTertiaryContainer: dark
              ? const Color(0xffffe5d4)
              : const Color(0xff6b2f00),
          surface: dark ? const Color(0xff10131c) : const Color(0xfff3f5fc),
          surfaceContainerLowest: dark ? const Color(0xff0c0f16) : Colors.white,
          surfaceContainerLow: dark
              ? const Color(0xff191e29)
              : const Color(0xffeef1fa),
          surfaceContainer: dark
              ? const Color(0xff202633)
              : const Color(0xffe7ecf7),
          surfaceContainerHigh: dark
              ? const Color(0xff292f3d)
              : const Color(0xffe0e6f3),
          surfaceContainerHighest: dark
              ? const Color(0xff343b4b)
              : const Color(0xffd9dfed),
          onSurface: dark ? const Color(0xffeff1fa) : const Color(0xff181d2c),
          onSurfaceVariant: dark
              ? const Color(0xffc1c8da)
              : const Color(0xff495166),
          outlineVariant: dark
              ? const Color(0xff41495c)
              : const Color(0xffc9d0df),
          outline: dark ? const Color(0xff929bb0) : const Color(0xff70788b),
          surfaceTint: dark ? const Color(0xffafc7ff) : const Color(0xff2455ce),
        );
  final theme = ThemeData(useMaterial3: true, colorScheme: c);
  final type = theme.textTheme;
  final text = type.copyWith(
    headlineLarge: type.headlineLarge!.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -.8,
    ),
    headlineMedium: type.headlineMedium!.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -.5,
    ),
    headlineSmall: type.headlineSmall!.copyWith(
      fontSize: 24,
      fontWeight: FontWeight.w700,
      letterSpacing: -.3,
    ),
    titleLarge: type.titleLarge!.copyWith(
      fontSize: 22,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
    ),
    titleMedium: type.titleMedium!.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
    ),
    titleSmall: type.titleSmall!.copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
    ),
    labelLarge: type.labelLarge!.copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
    ),
  );
  final field = OutlineInputBorder(
    borderRadius: BorderRadius.circular(18),
    borderSide: BorderSide.none,
  );
  // Resolve only the button's shape so FilledButton.tonal keeps its own roles.
  final shape = WidgetStateProperty.resolveWith<OutlinedBorder>(
    (states) => RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(
        states.contains(WidgetState.pressed) ? 12 : 32,
      ),
    ),
  );
  // Match the Chinese text geometry that Theme.of merges into Material
  // defaults. AnimatedDefaultTextStyle cannot tween a raw, inheriting
  // override against a localized style when the classic look is toggled.
  final controls = theme.typography.dense.merge(text);
  final action = ButtonStyle(
    shape: shape,
    animationDuration: WikiMotion.contact,
    minimumSize: const WidgetStatePropertyAll(Size(64, 48)),
  );
  return theme.copyWith(
    textTheme: text,
    scaffoldBackgroundColor: c.surface,
    appBarTheme: AppBarThemeData(
      systemOverlayStyle: dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      centerTitle: false,
      titleSpacing: 16,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: c.surface,
      foregroundColor: c.onSurface,
      titleTextStyle: text.titleLarge!.copyWith(color: c.onSurface),
    ),
    filledButtonTheme: FilledButtonThemeData(style: action),
    outlinedButtonTheme: OutlinedButtonThemeData(style: action),
    elevatedButtonTheme: ElevatedButtonThemeData(style: action),
    textButtonTheme: TextButtonThemeData(style: ButtonStyle(shape: shape)),
    iconButtonTheme: IconButtonThemeData(style: ButtonStyle(shape: shape)),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? c.primary
              : c.surfaceContainer,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? c.onPrimary : c.onSurface,
        ),
        side: const WidgetStatePropertyAll(BorderSide.none),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: BorderSide.none,
      backgroundColor: c.surfaceContainerHigh,
      selectedColor: c.primary,
      secondarySelectedColor: c.primary,
      checkmarkColor: c.onPrimary,
      labelStyle: controls.labelLarge!.copyWith(color: c.onSurface),
      secondaryLabelStyle: controls.labelLarge!.copyWith(color: c.onPrimary),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: c.surfaceContainerHigh,
      border: field,
      enabledBorder: field,
      focusedBorder: field.copyWith(
        borderSide: BorderSide(color: c.primary, width: 2),
      ),
      errorBorder: field.copyWith(borderSide: BorderSide(color: c.error)),
      focusedErrorBorder: field.copyWith(
        borderSide: BorderSide(color: c.error, width: 2),
      ),
      prefixIconColor: c.onSurfaceVariant,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: c.onSurfaceVariant,
      titleTextStyle: controls.titleMedium!.copyWith(color: c.onSurface),
      subtitleTextStyle: controls.bodyMedium!.copyWith(
        color: c.onSurfaceVariant,
        fontSize: 14,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: c.outline,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
      titleTextStyle: text.headlineSmall!.copyWith(color: c.onSurface),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: c.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      elevation: 2,
      focusElevation: 4,
      highlightElevation: 1,
      backgroundColor: c.primary,
      foregroundColor: c.onPrimary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.primary,
      linearTrackColor: c.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
      linearMinHeight: 6,
    ),
    dividerTheme: DividerThemeData(
      color: c.outlineVariant.withValues(alpha: .58),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.surfaceContainer,
      indicatorColor: c.primaryContainer,
    ),
  );
}

extension WikiSurfaces on ColorScheme {
  /// Light cards rise to white. Dark cards rise one tonal step above the page.
  Color get panel =>
      brightness == Brightness.dark ? surfaceContainer : surfaceContainerLowest;

  Color accent(double hue) => switch (hue) {
    220 => primary,
    177 || 178 || 180 => secondary,
    32 => tertiary,
    _ => HSLColor.fromAHSL(
      1,
      hue,
      .62,
      brightness == Brightness.dark ? .8 : .34,
    ).toColor(),
  };

  Color tone(double hue) => switch (hue) {
    220 => primaryContainer,
    177 || 178 || 180 => secondaryContainer,
    32 => tertiaryContainer,
    _ => Color.alphaBlend(accent(hue).withValues(alpha: .18), panel),
  };
}

/// Connected surfaces share a small inner corner and a wide outer silhouette.
BorderRadius segmentCorners(int index, int count, {double outside = 24}) {
  final inside = Radius.circular(math.min(6, outside));
  return BorderRadius.vertical(
    top: index == 0 ? Radius.circular(outside) : inside,
    bottom: index == count - 1 ? Radius.circular(outside) : inside,
  );
}

class ExpressiveList extends StatelessWidget {
  const ExpressiveList({
    required this.children,
    this.zone = ColorZone.lists,
    this.adaptive = false,
    super.key,
  });
  final List<Widget> children;
  final ColorZone zone;
  final bool adaptive;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final classic = WikiStyle.classic(context);
    final design = context.design;
    final tones = design.resolve(
      zone,
      colors,
      fill: classic ? colors.surface : colors.panel,
    );
    final rows = adaptive ? WikiResultRows.group(context, children) : children;
    final parts = <Widget>[
      for (final (index, child) in rows.indexed) ...[
        if (index != 0)
          classic
              ? const Divider(height: 1, indent: 64, endIndent: 16)
              : SizedBox(height: design.spacing(3)),
        if (classic)
          child
        else
          Material(
            color: tones.fill,
            borderRadius: segmentCorners(
              index,
              rows.length,
              outside: design.corner(24),
            ),
            clipBehavior: Clip.antiAlias,
            child: child,
          ),
      ],
    ];
    final list = AreaContent(
      tones,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: parts,
      ),
    );
    if (!classic) return list;
    return Material(
      color: tones.fill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(design.corner(16)),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: list,
    );
  }
}

/// Rounded radial silhouettes for the book, clock, avatars and waiting state.
/// A closed cubic spline keeps its tangents continuous while the shape changes.
class ExpressiveShape extends CustomPainter {
  const ExpressiveShape(
    this.color, {
    this.lobes = 8,
    this.depth = .075,
    this.phase = 0,
  });
  final Color color;
  final int lobes;
  final double depth, phase;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide / 2;
    final center = size.center(Offset.zero);
    final count = lobes * 4;
    Offset point(int i) {
      final a = i * math.pi * 2 / count - math.pi / 2;
      final r = radius * (1 - depth + depth * math.cos(a * lobes));
      return center + Offset.fromDirection(a + phase, r);
    }

    final points = List.generate(count, point);
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < count; i++) {
      final end = points[(i + 1) % count];
      final first = points[i] + (end - points[(i - 1) % count]) / 6;
      final second = end - (points[(i + 2) % count] - points[i]) / 6;
      path.cubicTo(first.dx, first.dy, second.dx, second.dy, end.dx, end.dy);
    }
    canvas.drawPath(path..close(), Paint()..color = color);
  }

  @override
  bool shouldRepaint(ExpressiveShape oldDelegate) =>
      color != oldDelegate.color ||
      lobes != oldDelegate.lobes ||
      depth != oldDelegate.depth ||
      phase != oldDelegate.phase;
}

class ExpressiveBadge extends StatelessWidget {
  const ExpressiveBadge(
    this.icon, {
    this.size = 44,
    this.hue = 220,
    this.lobes = 8,
    super.key,
  });
  final IconData icon;
  final double size, hue;
  final int lobes;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final badge = wikiIconAccent(context, c.accent(hue));
    if (WikiStyle.classic(context)) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: badge.withValues(alpha: .13),
          borderRadius: BorderRadius.circular(size * .28),
        ),
        child: Icon(icon, color: badge, size: size * .53),
      );
    }
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: ExpressiveShape(badge, lobes: lobes),
        child: Icon(
          icon,
          color: readableInk(badge, c.surface),
          size: size * .51,
        ),
      ),
    );
  }
}

/// Both schedule views assign courses in sorted name order. The timeline needs
/// a strong accent whereas a narrow, text-heavy week cell needs a tonal fill.
({Color fill, Color text, Color accent}) courseTone(ColorScheme c, int index) {
  final dark = c.brightness == Brightness.dark;
  const light = [
    (0xffc6d9ff, 0xff102f72, 0xff2251bc),
    (0xff9eeade, 0xff053f38, 0xff00695d),
    (0xffffd1df, 0xff66223c, 0xffa53158),
    (0xffe3d4ff, 0xff41256c, 0xff6842a5),
    (0xffafe3fc, 0xff0a3b55, 0xff03678f),
    (0xffc9edaf, 0xff233e12, 0xff416b26),
    (0xffffd6b0, 0xff5a2a06, 0xff92440b),
    (0xffffeca1, 0xff493604, 0xff78601b),
  ];
  // Catppuccin Mocha accents, mixed into the new dark surface.
  const mocha = [
    0xff89b4fa,
    0xff94e2d5,
    0xffeba0ac,
    0xffcba6f7,
    0xff89dceb,
    0xffa6e3a1,
    0xfffab387,
    0xfff9e2af,
  ];
  if (dark) {
    final accent = index < mocha.length
        ? Color(mocha[index])
        : HSLColor.fromAHSL(1, (index * 137.508) % 360, .65, .76).toColor();
    return (
      fill: Color.lerp(c.surface, accent, .33)!,
      text: Color.lerp(accent, Colors.white, .72)!,
      accent: accent,
    );
  }
  if (index < light.length) {
    final (fill, text, accent) = light[index];
    return (fill: Color(fill), text: Color(text), accent: Color(accent));
  }
  final hue = (index * 137.508) % 360;
  return (
    fill: HSLColor.fromAHSL(1, hue, .68, .84).toColor(),
    text: HSLColor.fromAHSL(1, hue, .55, .17).toColor(),
    accent: HSLColor.fromAHSL(1, hue, .65, .31).toColor(),
  );
}

/// Short indeterminate work. The loader collapses to a circle as it changes
/// silhouette. Only the painter ticks, leaving the surrounding list at rest.
class ExpressiveLoader extends StatefulWidget {
  const ExpressiveLoader({this.size = 36, super.key});
  final double size;
  @override
  State<ExpressiveLoader> createState() => _ExpressiveLoaderState();
}

class _ExpressiveLoaderState extends State<ExpressiveLoader>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (WikiMotion.reduced(context) || WikiStyle.classic(context)) {
      _clock.stop();
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Semantics(
      label: '正在加载',
      child: SizedBox.square(
        dimension: widget.size,
        child: WikiMotion.reduced(context)
            ? Icon(
                Icons.hourglass_top_rounded,
                size: widget.size,
                color: c.primary,
              )
            : WikiStyle.classic(context)
            ? const CircularProgressIndicator()
            : RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _clock,
                  builder: (context, _) {
                    final t = _clock.value * 4;
                    final lobeCount = const [4, 8, 5, 10][t.floor() % 4];
                    return CustomPaint(
                      painter: ExpressiveShape(
                        c.primary,
                        lobes: lobeCount,
                        depth: .115 * math.sin(math.pi * (t % 1)),
                        phase: _clock.value * math.pi * 2,
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}
