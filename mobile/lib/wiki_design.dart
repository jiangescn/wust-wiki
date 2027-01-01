import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'color_values.dart';
import 'course_preferences.dart';
import 'motion_preferences.dart';
import 'navigation/keys.dart' show toolRedirects;
import 'navigation_catalog.dart';
import 'wallet_preferences.dart';

export 'color_values.dart';
export 'course_preferences.dart';
export 'motion_preferences.dart';
export 'wallet_preferences.dart';

/// Stable local preference keys. Per-tool and per-course colors inherit from
/// their group until the user gives that item an explicit override.
enum ColorZone {
  appBar('通用顶栏'),
  homeBar('首页顶栏'),
  weekBar('课表顶栏'),
  campusBar('校园顶栏'),
  profileBar('个人顶栏'),
  dock('底栏'),
  dockHome('首页选中项'),
  dockWeek('课表选中项'),
  dockCampus('校园选中项'),
  dockProfile('个人选中项'),
  dockWallet('钱包选中项'),
  schedule('今日课表'),
  clock('时钟'),
  agenda('今日课程列表'),
  exams('考试卡片'),
  study('学习工具'),
  life('生活工具'),
  lessons('课表课程'),
  filters('校园分类栏'),
  campusCards('校园文章卡片'),
  account('账号卡片'),
  lists('分组列表'),
  grades('成绩查询'),
  gpa('绩点计算'),
  countdown('考试倒计时');

  const ColorZone(this.label);

  static bool isExam(Object area) =>
      area == ColorZone.exams || area == ColorZone.countdown;

  // Keep the warm light palette. Dark exam controls follow the selected
  // theme seed, including Android dynamic color.
  static bool _primaryExam(ColorScheme colors, bool classic) =>
      classic || colors.brightness == Brightness.dark;

  static Color onExamAccent(ColorScheme colors, {required bool classic}) =>
      _primaryExam(colors, classic)
      ? colors.onPrimaryContainer
      : colors.onTertiaryContainer;

  static Color defaultAccent(
    Object area,
    ColorScheme colors, {
    required bool classic,
  }) {
    if (isExam(area)) {
      return _primaryExam(colors, classic)
          ? colors.primaryContainer
          : colors.tertiaryContainer;
    }
    return colors.primary;
  }

  final String label;
  static ColorZone tab(int i) =>
      const [dockHome, dockWeek, dockCampus, dockProfile, dockWallet][i];
}

enum SurfaceMode {
  normal('默认底色'),
  plain('素色'),
  tint('淡化强调色'),
  strong('跟随强调色'),
  custom('自选底色');

  const SurfaceMode(this.label);
  final String label;
}

enum ViewDensity {
  compact('紧凑'),
  standard('标准'),
  roomy('宽松');

  const ViewDensity(this.label);
  final String label;
  double get factor => const [.79, 1.0, 1.23][index];
}

enum MotionChoice {
  full('完整'),
  calm('轻柔'),
  off('关闭');

  const MotionChoice(this.label);
  final String label;
}

String _id(Object key) => key is ColorZone ? key.name : key as String;

double contrastRatio(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

Color readableInk(Color fill, Color preferred) {
  if (contrastRatio(fill, preferred) >= 4.5) return preferred;
  return fill.computeLuminance() > .179 ? Colors.black : Colors.white;
}

/// Preserve the hue of a user-selected foreground on a light or dark card.
/// A pure black/white fallback would discard the user's choice completely.
Color readableAccent(Color fill, Color accent) {
  if (contrastRatio(fill, accent) >= 4.5) return accent;
  final edge = fill.computeLuminance() > .179 ? Colors.black : Colors.white;
  var lo = 0.0, hi = 1.0;
  for (var i = 0; i < 10; i++) {
    final amount = (lo + hi) / 2;
    if (contrastRatio(fill, Color.lerp(accent, edge, amount)!) >= 4.5) {
      hi = amount;
    } else {
      lo = amount;
    }
  }
  return Color.lerp(accent, edge, hi)!;
}

class AreaStyle {
  const AreaStyle({
    this.accent,
    this.mode = SurfaceMode.normal,
    this.background,
    this.strength = 17,
  });
  final int? accent, background;
  final SurfaceMode mode;
  final int strength;

  bool get empty => accent == null && mode == SurfaceMode.normal;
  factory AreaStyle.restore(Map data) => AreaStyle(
    accent: readRgb(data['accent']),
    background: readRgb(data['background']),
    mode:
        SurfaceMode.values.where((v) => v.name == data['mode']).firstOrNull ??
        SurfaceMode.normal,
    strength: data['strength'] is int
        ? (data['strength'] as int).clamp(5, 60)
        : 17,
  );
  Map<String, Object> toJson() => {
    if (accent != null) 'accent': accent!,
    'mode': mode.name,
    if (background != null) 'background': background!,
    // The tint also colors icons and selection backgrounds in other modes.
    if (strength != 17) 'strength': strength,
  };

  AreaStyle inheriting(AreaStyle group) {
    if (empty) return group;
    if (group.empty) return this;
    final surface = mode == SurfaceMode.normal ? group : this;
    return AreaStyle(
      accent: accent ?? group.accent,
      mode: surface.mode,
      background: surface.background,
      strength: surface.strength,
    );
  }

  AreaColors resolve(
    ColorScheme c, {
    required Color fill,
    Color? ink,
    Color? fallbackAccent,
  }) {
    final paper = c.brightness == Brightness.dark
        ? c.surfaceContainer
        : c.surfaceContainerLowest;
    final color = accent == null
        ? fallbackAccent ?? c.primary
        : opaque(accent!);
    final tinted = Color.alphaBlend(
      color.withValues(alpha: strength / 100),
      paper,
    );
    final base = switch (mode) {
      SurfaceMode.normal => fill,
      SurfaceMode.plain => paper,
      SurfaceMode.tint => tinted,
      SurfaceMode.strong => color,
      SurfaceMode.custom => background == null ? fill : opaque(background!),
    };
    final preferred = mode == SurfaceMode.normal
        ? ink ?? c.onSurface
        : c.onSurface;
    return AreaColors(
      fill: base,
      ink: empty ? preferred : readableInk(base, preferred),
      muted: empty ? c.onSurfaceVariant : readableInk(base, c.onSurfaceVariant),
      accent: color,
      onAccent: readableInk(color, c.onPrimary),
      tint: tinted,
      onTint: readableAccent(tinted, color),
      accentChanged: accent != null,
      fillChanged: mode != SurfaceMode.normal,
    );
  }
}

class AreaColors {
  const AreaColors({
    required this.fill,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.onAccent,
    required this.tint,
    required this.onTint,
    required this.accentChanged,
    required this.fillChanged,
  });
  final Color fill, ink, muted, accent, onAccent, tint, onTint;
  final bool accentChanged, fillChanged;
  bool get changed => accentChanged || fillChanged;
  Color get emphasis => readableAccent(fill, accent);
}

/// Personalization is independent of authentication and home layout. The
/// default values leave existing Material and classic themes intact.
class WikiDesign {
  const WikiDesign({
    this.seed,
    this.areas = const {},
    this.radius,
    this.density = ViewDensity.standard,
    this.motion = MotionChoice.full,
    this.transitions = const MotionPreferences(),
    this.campusLeading,
    this.campusWatermark,
    this.navLabels = true,
    this.dock = const DockOrder(),
    this.courses = const CoursePreferences(),
    this.wallet = const WalletLayout(),
    this.showRooms = true,
    this.showTeachers = false,
    this.showCampusDescriptions = true,
    this.showDate = true,
    this.coloredIcons = true,
  });
  final int? seed;
  final Map<String, AreaStyle> areas;
  final double? radius;
  final ViewDensity density;
  final MotionChoice motion;
  final MotionPreferences transitions;
  // Null follows the selected interface until the user picks a value.
  final bool? campusLeading, campusWatermark;
  bool showCampusLeading(bool classic) => campusLeading ?? !classic;
  bool showCampusWatermark(bool classic) => campusWatermark ?? classic;
  final DockOrder dock;
  final CoursePreferences courses;
  final WalletLayout wallet;

  static Object dockZone(DockItem slot) =>
      slot.tab == null ? 'dock:${slot.id}' : ColorZone.tab(slot.tab!.index);
  final bool navLabels,
      showRooms,
      showTeachers,
      showCampusDescriptions,
      showDate,
      coloredIcons;
  double corner(double normal, {double? max}) =>
      radius == null ? normal : math.min(radius!, max ?? 40);
  double spacing(double value) => value * density.factor;

  static String tool(String path) => 'tool:$path';
  static String course(String name) => 'course:$name';
  // Resolve each channel independently. Overriding an icon does not drop
  // the background of the tool group, or vice versa.
  AreaStyle style(Object key, {Object? parent}) {
    final own = areas[_id(key)];
    final group = parent == null ? null : areas[_id(parent)];
    if (own == null) return group ?? const AreaStyle();
    return group == null ? own : own.inheriting(group);
  }

  AreaColors resolve(
    Object key,
    ColorScheme c, {
    required Color fill,
    Color? ink,
    Color? fallbackAccent,
    Object? parent,
  }) => style(
    key,
    parent: parent,
  ).resolve(c, fill: fill, ink: ink, fallbackAccent: fallbackAccent);

  WikiDesign paint(Object key, AreaStyle style) {
    final updated = Map.of(areas);
    if (style.empty) {
      updated.remove(_id(key));
    } else {
      updated[_id(key)] = style;
    }
    return copyWith(areas: updated);
  }

  WikiDesign copyWith({
    int? seed,
    bool clearSeed = false,
    Map<String, AreaStyle>? areas,
    double? radius,
    bool resetRadius = false,
    ViewDensity? density,
    MotionChoice? motion,
    MotionPreferences? transitions,
    bool? campusLeading,
    bool? campusWatermark,
    bool resetCampusIcons = false,
    DockOrder? dock,
    bool? navLabels,
    CoursePreferences? courses,
    WalletLayout? wallet,
    bool? showRooms,
    bool? showTeachers,
    bool? showCampusDescriptions,
    bool? showDate,
    bool? coloredIcons,
  }) => WikiDesign(
    seed: clearSeed ? null : seed ?? this.seed,
    areas: areas == null ? this.areas : Map.unmodifiable(areas),
    radius: resetRadius ? null : radius ?? this.radius,
    density: density ?? this.density,
    motion: motion ?? this.motion,
    transitions: transitions ?? this.transitions,
    campusLeading: resetCampusIcons
        ? null
        : campusLeading ?? this.campusLeading,
    campusWatermark: resetCampusIcons
        ? null
        : campusWatermark ?? this.campusWatermark,
    dock: dock ?? this.dock,
    navLabels: navLabels ?? this.navLabels,
    courses: courses ?? this.courses,
    wallet: wallet ?? this.wallet,
    showRooms: showRooms ?? this.showRooms,
    showTeachers: showTeachers ?? this.showTeachers,
    showCampusDescriptions:
        showCampusDescriptions ?? this.showCampusDescriptions,
    showDate: showDate ?? this.showDate,
    coloredIcons: coloredIcons ?? this.coloredIcons,
  );

  String encode() => jsonEncode({
    if (seed != null) 'seed': seed,
    'areas': areas,
    'radius': radius,
    'density': density.name,
    'motion': motion.name,
    'transitions': transitions,
    if (campusLeading != null) 'campusLeading': campusLeading,
    if (campusWatermark != null) 'campusWatermark': campusWatermark,
    'dock': dock.ids,
    'dockVersion': 2,
    'navLabels': navLabels,
    'courseStyle': courses,
    'wallet': wallet,
    'rooms': showRooms,
    'teachers': showTeachers,
    'descriptions': showCampusDescriptions,
    'homeDate': showDate,
    'coloredIcons': coloredIcons,
  });

  factory WikiDesign.restore(Object? raw) {
    if (raw is! String) return const WikiDesign();
    try {
      final data = jsonDecode(raw);
      if (data is! Map) return const WikiDesign();
      final areas = data['areas'], radius = data['radius'];
      if (areas is Map) {
        for (final group in ['tool', 'dock']) {
          for (final alias in toolRedirects.entries) {
            final old = areas.remove('$group:${alias.key}');
            if (old is Map) {
              areas.putIfAbsent('$group:${alias.value}', () => old);
            }
          }
        }
      }
      return WikiDesign(
        seed: readRgb(data['seed']),
        areas: Map.unmodifiable(<String, AreaStyle>{
          if (areas is Map)
            for (final e in areas.entries)
              if (e.key is String && e.value is Map)
                e.key as String: AreaStyle.restore(e.value as Map),
        }),
        radius: radius is num && radius.isFinite
            ? radius.toDouble().clamp(0, 36)
            : null,
        density:
            ViewDensity.values
                .where((v) => v.name == data['density'])
                .firstOrNull ??
            ViewDensity.standard,
        motion:
            MotionChoice.values
                .where((v) => v.name == data['motion'])
                .firstOrNull ??
            MotionChoice.full,
        transitions: MotionPreferences.restore(data['transitions']),
        campusLeading: data['campusLeading'] is bool
            ? data['campusLeading']
            : null,
        campusWatermark: data['campusWatermark'] is bool
            ? data['campusWatermark']
            : null,
        dock: DockOrder.restore(
          data['dock'],
          legacy: data['dockVersion'] == null,
        ),
        navLabels: data['navLabels'] != false,
        courses: CoursePreferences.restore(data['courseStyle']),
        wallet: WalletLayout.restore(data['wallet']),
        showRooms: data['rooms'] != false,
        showTeachers: data['teachers'] == true,
        showCampusDescriptions: data['descriptions'] != false,
        showDate: data['homeDate'] != false,
        coloredIcons: data['coloredIcons'] != false,
      );
    } on FormatException {
      return const WikiDesign();
    }
  }
}

extension WalletPanelColors on WalletPanel {
  AreaColors colors(WikiDesign design, ColorScheme scheme, Color fill) {
    final parent = this == WalletPanel.electricity
        ? design.style(ColorZone.lists)
        : design.style(
            WikiDesign.tool('/services/campus-card'),
            parent: ColorZone.life,
          );
    return design.style(area).inheriting(parent).resolve(scheme, fill: fill);
  }
}

class _AreaAccent extends InheritedWidget {
  const _AreaAccent(this.tones, {required super.child});
  final AreaColors tones;
  @override
  bool updateShouldNotify(_AreaAccent oldWidget) =>
      tones.accent != oldWidget.tones.accent ||
      tones.tint != oldWidget.tones.tint;
}

class AreaContent extends StatelessWidget {
  static AreaColors? accentOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_AreaAccent>()?.tones;

  const AreaContent(this.tones, {required this.child, super.key});
  final AreaColors tones;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (!tones.changed) return child;
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(
          onSurface: tones.ink,
          onSurfaceVariant: tones.muted,
          primary: tones.accentChanged ? tones.accent : null,
          onPrimary: tones.accentChanged ? tones.onAccent : null,
          primaryContainer: tones.accentChanged ? tones.tint : null,
          onPrimaryContainer: tones.accentChanged ? tones.onTint : null,
        ),
        textTheme: theme.textTheme.apply(
          bodyColor: tones.ink,
          displayColor: tones.ink,
        ),
        listTileTheme: theme.listTileTheme.copyWith(
          textColor: tones.ink,
          iconColor: tones.accentChanged ? tones.emphasis : tones.muted,
        ),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: tones.ink),
        child: tones.accentChanged ? _AreaAccent(tones, child: child) : child,
      ),
    );
  }
}
