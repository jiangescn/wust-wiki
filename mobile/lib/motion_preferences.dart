import 'package:flutter/material.dart' show IconData, Icons;

/// Persist names, not enum indices. A missing scene follows the global choice.
/// Follow-interface remains available as an explicit choice.
enum PageEffect {
  automatic('跟随界面', Icons.auto_awesome_outlined),
  turn('经典翻页', Icons.auto_stories_outlined),
  spring('弹性浮入', Icons.layers_outlined),
  slide('横向滑动', Icons.swap_horiz_rounded),
  stack('层叠卡片', Icons.filter_none_rounded),
  fade('柔和渐变', Icons.tonality_rounded),
  none('无动画', Icons.motion_photos_off_outlined);

  const PageEffect(this.label, this.icon);
  final String label;
  final IconData icon;
}

enum MotionScene {
  tabs('底栏切换'),
  pages('子页面进入'),
  cards('卡片展开');

  const MotionScene(this.label);
  final String label;
}

enum MenuEffect {
  inherit('跟随全局'),
  merge('融合展开'),
  simple('简洁弹出'),
  none('无动画');

  const MenuEffect(this.label);
  final String label;
}

enum GlassArea {
  dock('底栏'),
  filters('筛选栏'),
  switches('开关'),
  press('按压回弹');

  const GlassArea(this.label);
  final String label;
}

class MotionPreferences {
  const MotionPreferences({
    this.effect = PageEffect.turn,
    this.scenes = const {},
    this.menu = MenuEffect.inherit,
    this.speed = 1,
    this.bounce = .3,
    this.followDrag = true,
    this.disabledGlass = const {},
  });

  final PageEffect effect;
  final Map<MotionScene, PageEffect> scenes;
  final MenuEffect menu;
  final double speed, bounce;
  final bool followDrag;
  final Set<GlassArea> disabledGlass;

  PageEffect forScene(MotionScene scene) => scenes[scene] ?? effect;

  MenuEffect get menuEffect => menu != MenuEffect.inherit
      ? menu
      : switch (effect) {
          PageEffect.none => MenuEffect.none,
          PageEffect.fade || PageEffect.slide => MenuEffect.simple,
          _ => MenuEffect.merge,
        };

  Duration duration(Duration base) => base * (1 / speed);

  MotionPreferences withScene(MotionScene scene, PageEffect? value) {
    final next = Map.of(scenes);
    if (value == null || value == PageEffect.automatic) {
      next.remove(scene);
    } else {
      next[scene] = value;
    }
    return copyWith(scenes: Map.unmodifiable(next));
  }

  MotionPreferences withGlass(GlassArea area, bool enabled) {
    final disabled = Set.of(disabledGlass);
    if (enabled) {
      disabled.remove(area);
    } else {
      disabled.add(area);
    }
    return copyWith(disabledGlass: Set.unmodifiable(disabled));
  }

  MotionPreferences copyWith({
    PageEffect? effect,
    Map<MotionScene, PageEffect>? scenes,
    MenuEffect? menu,
    double? speed,
    double? bounce,
    bool? followDrag,
    Set<GlassArea>? disabledGlass,
  }) => MotionPreferences(
    effect: effect ?? this.effect,
    scenes: scenes ?? this.scenes,
    menu: menu ?? this.menu,
    speed: speed ?? this.speed,
    bounce: bounce ?? this.bounce,
    followDrag: followDrag ?? this.followDrag,
    disabledGlass: disabledGlass ?? this.disabledGlass,
  );

  Map<String, Object> toJson() => {
    'effect': effect.name,
    // Earlier versions wrote "automatic" even when only a color was saved.
    if (effect == PageEffect.automatic) 'followInterface': true,
    'scenes': {for (final e in scenes.entries) e.key.name: e.value.name},
    'menu': menu.name,
    'speed': speed,
    'bounce': bounce,
    'followDrag': followDrag,
    'disabledGlass': [for (final area in disabledGlass) area.name],
  };

  factory MotionPreferences.restore(Object? raw) {
    if (raw is! Map) return const MotionPreferences();
    double number(String key, double fallback, double min, double max) {
      final value = raw[key];
      return value is num && value.isFinite
          ? value.toDouble().clamp(min, max)
          : fallback;
    }

    PageEffect? parse(Object? value) =>
        PageEffect.values.where((e) => e.name == value).firstOrNull;
    final targets = raw['scenes'], disabled = raw['disabledGlass'];
    final scenes = <MotionScene, PageEffect>{};
    if (targets is Map) {
      for (final scene in MotionScene.values) {
        final effect = parse(targets[scene.name]);
        if (effect != null && effect != PageEffect.automatic) {
          scenes[scene] = effect;
        }
      }
    }
    final effect = parse(raw['effect']);
    return MotionPreferences(
      effect:
          effect == null ||
              effect == PageEffect.automatic && raw['followInterface'] != true
          ? PageEffect.turn
          : effect,
      scenes: Map.unmodifiable(scenes),
      menu:
          MenuEffect.values.where((m) => m.name == raw['menu']).firstOrNull ??
          MenuEffect.inherit,
      speed: number('speed', 1, .5, 2),
      bounce: number('bounce', .3, 0, 1),
      followDrag: raw['followDrag'] != false,
      disabledGlass: Set.unmodifiable({
        if (disabled is List)
          for (final area in GlassArea.values)
            if (disabled.contains(area.name)) area,
      }),
    );
  }
}
