import 'wiki_design.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

export 'wiki_design.dart';

extension ContextDesign on BuildContext {
  WikiDesign get design =>
      dependOnInheritedWidgetOfExactType<WikiStyle>()?.design ??
      const WikiDesign();
}

/// Keep category hues in the default palette. With a personal theme even
/// custom category hues (such as violet) take on the selected primary color.
Color wikiIconAccent(BuildContext context, Color category) {
  final local = AreaContent.accentOf(context);
  if (local != null) return local.accent;
  final primary = Theme.of(context).colorScheme.primary;
  final design = context.design;
  if (!design.coloredIcons) return primary;
  return design.seed == null ? category : Color.lerp(primary, category, .3)!;
}

/// Appearance sits above Navigator. Switching does not replace pages, scroll
/// controllers, the active account or the locally edited schedule.
enum WikiLook { classic, expressive, liquid }

class WikiStyle extends InheritedWidget {
  const WikiStyle({
    required this.look,
    this.design = const WikiDesign(),
    required super.child,
    super.key,
  });
  final WikiDesign design;

  final WikiLook look;

  static WikiLook of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WikiStyle>()?.look ??
      WikiLook.expressive;

  static bool classic(BuildContext context) => of(context) == WikiLook.classic;

  static bool glass(BuildContext context, [GlassArea? area]) =>
      (area == null ||
          !context.design.transitions.disabledGlass.contains(area)) &&
      context.design.motion != MotionChoice.off &&
      of(context) == WikiLook.liquid &&
      !MediaQuery.disableAnimationsOf(context) &&
      !MediaQuery.highContrastOf(context);

  @override
  bool updateShouldNotify(WikiStyle oldWidget) =>
      look != oldWidget.look || design != oldWidget.design;
}

// Retained from WikiApp.theme in the pre-Expressive Android client.
ThemeData classicTheme(Brightness brightness, {Color? customSeed}) {
  final dark = brightness == Brightness.dark;
  // Wiki blue/zinc shell; blog content has its own scoped CSS palette.
  final accent = customSeed == null
      ? dark
            ? const Color(0xff51a2ff)
            : const Color(0xff2b7fff)
      : ColorScheme.fromSeed(
          seedColor: customSeed,
          brightness: brightness,
        ).primary;
  final ink = dark ? const Color(0xffe4e4e7) : const Color(0xff27272a);
  final paper = dark ? const Color(0xff232329) : Colors.white;
  final edge = dark ? const Color(0xff313137) : const Color(0xffe4e4e7);
  final strongBlue = dark || customSeed != null
      ? accent
      : const Color(0xff245ac0);
  final scheme = ColorScheme.fromSeed(seedColor: accent, brightness: brightness)
      .copyWith(
        primary: accent,
        secondary: dark ? const Color(0xff76dad8) : const Color(0xff167b80),
        surface: paper,
        onSurface: ink,
        outlineVariant: edge,
        onSurfaceVariant: dark
            ? const Color(0xffb5b5be)
            : const Color(0xff52525b),
        onPrimaryContainer: strongBlue,
        primaryContainer: Color.alphaBlend(
          accent.withValues(alpha: .12),
          paper,
        ),
        secondaryContainer: Color.alphaBlend(
          accent.withValues(alpha: .14),
          paper,
        ),
        onSecondaryContainer: strongBlue,
        onPrimary: const Color(0xff07182d),
      );
  final controlShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(12),
  );
  final border = OutlineInputBorder(
    borderSide: BorderSide(color: scheme.outlineVariant),
    borderRadius: BorderRadius.circular(12),
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: dark
        ? const Color(0xff1b1b1f)
        : const Color(0xfffafafa),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: controlShape,
        backgroundColor: strongBlue,
        foregroundColor: dark ? const Color(0xff111827) : Colors.white,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: strongBlue),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: paper,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: scheme.outlineVariant,
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: controlShape,
        foregroundColor: strongBlue,
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: paper,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: edge),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: accent, width: 2),
      ),
    ),
    listTileTheme: ListTileThemeData(iconColor: accent),
    appBarTheme: AppBarTheme(
      systemOverlayStyle: dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: scheme.onSurface,
      centerTitle: false,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: 'Roboto',
        color: scheme.onSurface,
        fontSize: 23,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}
