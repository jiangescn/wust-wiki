import 'navigation_catalog.dart';

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;
import 'package:motor/motor.dart' as motor;

import 'third_party/prism_elastic_press.dart';
import 'wiki_style.dart';

/// Both library controls only mount a refracting indicator while the user
/// presses or slides. The opaque tracks do not need a backdrop or a shader.
abstract final class WikiGlass {
  static glass.GlassQuality qualityFor(bool supported) =>
      supported ? glass.GlassQuality.premium : glass.GlassQuality.standard;

  static glass.GlassQuality get lensQuality =>
      qualityFor(ui.ImageFilter.isShaderFilterSupported);

  static glass.LiquidGlassSettings track(ColorScheme c, {Color? fill}) =>
      glass.LiquidGlassSettings(
        glassColor:
            fill ??
            (c.brightness == Brightness.light
                ? c.surfaceContainerLowest
                : c.surfaceContainerHigh),
        blur: 0,
        lightIntensity: 0,
        thickness: 0,
        ambientStrength: 0,
        saturation: 1,
        shadowElevation: 0,
      );
}

/// The floating bar slides out without changing Scaffold's media insets.
/// Resizing that inset on each frame would rebuild the entire home editor.
class WikiDockVisibility extends StatelessWidget {
  const WikiDockVisibility({
    required this.hidden,
    required this.floating,
    required this.child,
    super.key,
  });
  final bool hidden, floating;
  final Widget child;
  static final _spring = glass.GlassSpring.smooth(
    duration: const Duration(milliseconds: 220),
  );
  @override
  Widget build(BuildContext context) {
    final disabled = MediaQuery.disableAnimationsOf(context);
    return glass.SpringBuilder(
      spring: _spring,
      value: hidden ? 1.0 : 0.0,
      child: IgnorePointer(
        ignoring: hidden,
        child: ExcludeSemantics(
          excluding: hidden,
          child: ExcludeFocus(
            excluding: hidden,
            child: TickerMode(
              enabled: !hidden,
              child: RepaintBoundary(child: child),
            ),
          ),
        ),
      ),
      builder: (context, value, bar) {
        final t = disabled ? (hidden ? 1.0 : 0.0) : value.clamp(0.0, 1.0);
        if (floating) {
          return FractionalTranslation(translation: Offset(0, t), child: bar);
        }
        return ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: 1 - t,
            child: bar,
          ),
        );
      },
    );
  }
}

/// FlClash reserves a scroll-end inset independently of its floating dock.
/// Padding belongs to the list's content, so rows can pass under the lens.
class WikiGlassDock extends StatelessWidget {
  const WikiGlassDock({
    required this.index,
    required this.onSelected,
    required this.slots,
    this.preview = false,
    super.key,
  });

  final int index;
  final ValueChanged<int> onSelected;
  final List<DockItem> slots;
  final bool preview;

  static const _edge = 10.0;
  static double _height(BuildContext context) => context.design.navLabels
      ? 65 + (MediaQuery.textScalerOf(context).scale(12) - 12).clamp(0, 7)
      : 54;
  static double insetOf(BuildContext context) => WikiStyle.glass(context)
      ? _height(context) + _edge * 2 + MediaQuery.paddingOf(context).bottom
      : 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final inset = preview
        ? (slots.length >= 5 ? 10.0 : 14.0)
        : slots.length > 4
        ? 8.0
        : MediaQuery.sizeOf(context).width < 350
        ? 12.0
        : 18.0;
    final design = context.design;
    final track = design.resolve(
      ColorZone.dock,
      c,
      fill: dark ? c.surfaceContainerHigh : c.surfaceContainerLowest,
    );
    final focus = design.resolve(
      WikiDesign.dockZone(slots[index]),
      c,
      fill: track.accentChanged ? track.tint : c.primaryContainer,
      ink: track.accentChanged
          ? track.onTint
          : dark
          ? c.primary
          : c.onPrimaryContainer,
      fallbackAccent: track.accent,
    );
    final active = focus.accentChanged ? focus.emphasis : focus.ink;
    final ink = track.ink;
    final label = theme.textTheme.labelMedium!.copyWith(
      fontSize: 12,
      height: 1.2,
    );
    return SafeArea(
      top: false,
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 472),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: slots.length >= 6
                ? 1.08
                : slots.length == 5
                ? 1.2
                : 1.5,
            child: glass.GlassTabBar.bottom(
              key: const ValueKey('wiki-glass-dock'),
              tabs: [
                for (final (i, item) in slots.indexed)
                  glass.GlassTab(
                    icon: Icon(item.icon),
                    activeIcon: Icon(item.selectedIcon),
                    label: design.navLabels ? item.shortLabel : null,
                    semanticLabel: item.label,
                    semanticsIdentifier: preview
                        ? 'preview-slot-$i'
                        : item.identifier,
                  ),
              ],
              selectedIndex: index,
              onTabSelected: onSelected,
              barHeight: _height(context),
              horizontalPadding: inset,
              verticalPadding: preview ? 14 : _edge,
              iconSize: 24,
              iconLabelSpacing: 2,
              labelFontSize: 12,
              selectedLabelStyle: label.copyWith(
                fontWeight: FontWeight.w800,
                color: active,
              ),
              unselectedLabelStyle: label.copyWith(
                fontWeight: FontWeight.w600,
                color: ink,
              ),
              selectedIconColor: active,
              selectedLabelColor: active,
              unselectedIconColor: ink,
              unselectedLabelColor: ink,
              quality: WikiGlass.lensQuality,
              backgroundQuality: glass.GlassQuality.minimal,
              settings: WikiGlass.track(c, fill: track.fill),
              indicatorColor: focus.fill,
              indicatorLens: glass.IndicatorLensOptics.native,
              indicatorJelly: const glass.IndicatorJellyPhysics(),
              indicatorExpansion: preview
                  ? const EdgeInsets.symmetric(horizontal: 5, vertical: 4)
                  : const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
              // The library already masks the selected layer to the lens.
              // Extra tab shadows and a pointer glow use different origins.
              interactionGlowColor: Colors.transparent,
              glowOpacity: 0,
              magnification: 1.12,
              pressScale: preview ? 1.025 : 1.035,
            ),
          ),
        ),
      ),
    );
  }
}

/// Filter labels slide under the same elastic lens used by the bottom dock.
class WikiGlassSegments extends StatelessWidget {
  const WikiGlassSegments({
    required this.labels,
    required this.selected,
    required this.onSelected,
    super.key,
  });
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme.labelLarge!;
    final filter = context.design.resolve(
      ColorZone.filters,
      c,
      fill: c.surfaceContainerHigh,
    );
    final selectedFill = filter.accentChanged
        ? contrastRatio(filter.accent, filter.fill) < 1.5
              ? filter.ink
              : filter.accent
        : c.brightness == Brightness.dark
        ? c.primaryContainer
        : c.surfaceContainerLowest;
    final selectedInk = readableInk(selectedFill, c.primary);
    return glass.GlassSegmentedControl(
      segments: [
        for (final label in labels)
          glass.GlassSegment(label: label, semanticLabel: label),
      ],
      selectedIndex: selected,
      onSegmentSelected: onSelected,
      height: 48,
      labelPadding: const EdgeInsets.symmetric(horizontal: 3),
      // Standard never warps text. Let the library use its two-pass
      // segmented lens on shader-capable engines, retaining its fallback.
      quality: WikiGlass.lensQuality,
      backgroundColor: filter.fill,
      indicatorShadow: const [],
      activeSelectedColor: selectedInk,
      selectedTextStyle: text.copyWith(
        color: selectedInk,
        fontWeight: FontWeight.w800,
      ),
      unselectedTextStyle: text.copyWith(color: filter.ink),
      indicatorColor: selectedFill,
      indicatorJelly: const glass.IndicatorJellyPhysics(),
      indicatorLens: glass.IndicatorLensOptics.segmentedControl,
      indicatorExpansion: const EdgeInsets.symmetric(
        horizontal: 4,
        vertical: 4,
      ),
    );
  }
}

/// Directly reuse prism_ui's ElasticPress with the Motor ticker adapter.
class WikiElastic extends StatelessWidget {
  const WikiElastic({
    required this.child,
    this.growth = 5,
    this.pull = 5,
    super.key,
  });
  final Widget child;
  final double growth, pull;
  @override
  Widget build(BuildContext context) =>
      WikiStyle.glass(context) && context.design.motion == MotionChoice.full
      ? ElasticPress(
          maxGrowth: growth,
          maxPull: pull,
          child: ElasticHover(child: child),
        )
      : child;
}

/// Each tab keeps its own spring. A reversal targets the same running track,
/// so its velocity survives rapid taps and drag/release changes of direction.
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

  void select(int index, {bool animate = true}) {
    for (final (i, controller) in controllers.indexed) {
      final target = i == index ? 1.0 : 0.0;
      if (!animate) {
        controller.value = target;
      } else if (controller.value != target || controller.isAnimating) {
        controller.animateTo(target);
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
  }) {
    // Keep the previous surface opaque until the incoming one covers it.
    // Fading both over the Scaffold makes text and color wash out halfway.
    final progress = t.clamp(0.0, 1.0);
    return Transform.translate(
      offset: Offset(0, (incoming ? 1 : -1) * (calm ? 3 : 8) * (1 - t)),
      child: Transform.scale(
        scale: 1 - (calm ? .006 : .018) * (1 - t),
        child: Opacity(opacity: incoming ? progress : 1, child: child),
      ),
    );
  }
}

/// Keep Material's tile for the classic, static and accessibility modes.
/// In liquid mode only the travelling thumb changes material.
Widget wikiSwitchTile(
  BuildContext context, {
  Key? key,
  required Widget title,
  Widget? subtitle,
  Widget? secondary,
  EdgeInsetsGeometry? contentPadding,
  required bool value,
  required ValueChanged<bool>? onChanged,
}) {
  if (!WikiStyle.glass(context)) {
    return SwitchListTile(
      key: key,
      title: title,
      subtitle: subtitle,
      secondary: secondary,
      contentPadding: contentPadding,
      value: value,
      onChanged: onChanged,
    );
  }
  final c = Theme.of(context).colorScheme;
  return MergeSemantics(
    child: ListTile(
      key: key,
      leading: secondary,
      title: title,
      subtitle: subtitle,
      enabled: onChanged != null,
      contentPadding: contentPadding,
      onTap: onChanged == null ? null : () => onChanged(!value),
      trailing: glass.GlassSwitch(
        value: value,
        onChanged: onChanged,
        width: 58,
        height: 28,
        activeColor: c.primary,
        inactiveColor: c.outlineVariant,
        thumbShadow: const [],
        quality: WikiGlass.lensQuality,
      ),
    ),
  );
}
