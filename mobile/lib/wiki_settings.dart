import 'archive_motion.dart';
import 'responsive_layout.dart';
import 'balanced_text.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'blog_surface.dart';
import 'expressive.dart';
import 'wiki_style.dart';
import 'wiki_glass.dart';

class WikiAppearance extends ChangeNotifier {
  static const _platform = MethodChannel('wiki/native');
  ThemeMode theme = ThemeMode.dark;
  // The Android host supplies the default (glass on). A missing platform
  // channel keeps a usable Material shell until the user explicitly opts in.
  bool classicStyle = false;
  bool liquidGlass = false;
  WikiLook get look => classicStyle
      ? WikiLook.classic
      : liquidGlass && !lowPerformance
      ? WikiLook.liquid
      : WikiLook.expressive;
  bool lowPerformance = false;
  bool openScheduleOnLaunch = false;
  Color? _systemSeed;
  bool systemColor = false;
  bool get hasSystemColor => _systemSeed != null;
  WikiDesign design = const WikiDesign();
  Color? get personalSeed => design.seed == null ? null : opaque(design.seed!);
  Color? get seed => systemColor && hasSystemColor ? _systemSeed : personalSeed;
  bool get motionOff => lowPerformance || design.motion == MotionChoice.off;

  // Distinct type scales must switch atomically. Color-only changes can tween.
  bool animatePalette = false;
  bool _edited = false;
  bool _disposed = false;

  Future<void> restore() async {
    try {
      final values = await _platform
          .invokeMapMethod<String, dynamic>('loadAppearance')
          .timeout(const Duration(seconds: 2));
      if (_edited || _disposed || values == null) return;
      theme = ThemeMode.values.firstWhere(
        (mode) => mode.name == values['theme'],
        orElse: () => ThemeMode.dark,
      );
      if (values['systemSeed'] case final int value) _systemSeed = Color(value);
      systemColor = values['systemColor'] == true;
      final photo = values['backgroundBytes'];
      design = WikiDesign.restore(
        values['wikiDesign'],
        backgroundBytes: photo is Uint8List ? photo : null,
      );
      classicStyle = values['classicStyle'] == true;
      liquidGlass = values['liquidGlass'] == true;
      lowPerformance = values['lowPerformance'] == true;
      openScheduleOnLaunch = values['openScheduleOnLaunch'] == true;
      notifyListeners();
    } on Exception {
      return;
    }
  }

  Future<void> refreshSystemColor() async {
    if (!hasSystemColor || _disposed) return;
    try {
      final values = await _platform.invokeMapMethod<String, dynamic>(
        'loadAppearance',
        {'paletteOnly': true},
      );
      if (values?['systemSeed'] case final int value when !_disposed) {
        final next = Color(value);
        if (next == _systemSeed) return;
        _systemSeed = next;
        if (systemColor) notifyListeners();
      }
    } on Exception {
      // Keep the last usable palette while Android recreates the activity.
    }
  }

  /// A home edit writes its layout, pins and colors in one native transaction.
  void appliedHomeDesign(WikiDesign next) {
    if (_disposed || identical(next, design)) return;
    design = next;
    notifyListeners();
  }

  Future<void> change({
    ThemeMode? theme,
    bool? systemColor,
    bool? classicStyle,
    bool? liquidGlass,
    bool? lowPerformance,
    bool? openScheduleOnLaunch,
  }) async {
    _edited = true;
    animatePalette =
        classicStyle == null && (theme != null || systemColor != null);
    this.theme = theme ?? this.theme;
    this.systemColor = systemColor ?? this.systemColor;
    this.classicStyle = classicStyle ?? this.classicStyle;
    this.liquidGlass = liquidGlass ?? this.liquidGlass;
    this.lowPerformance = lowPerformance ?? this.lowPerformance;
    this.openScheduleOnLaunch =
        openScheduleOnLaunch ?? this.openScheduleOnLaunch;
    notifyListeners();
    try {
      await _saveAppearance(design);
    } on Exception {
      return;
    }
  }

  Future<void> _saveAppearance(WikiDesign style) async {
    await _platform.invokeMethod<void>('saveAppearance', {
      'theme': this.theme.name,
      'wikiDesign': style.encode(),
      if (hasSystemColor)
        'systemColor': systemColor && style.seed == design.seed,
      // An omitted key leaves the file alone. An explicit null removes it.
      if (!identical(style.background?.bytes, design.background?.bytes))
        'backgroundBytes': style.background?.bytes,
      'classicStyle': this.classicStyle,
      'liquidGlass': this.liquidGlass,
      'lowPerformance': this.lowPerformance,
      'openScheduleOnLaunch': this.openScheduleOnLaunch,
    });
  }

  /// Keep the previous design active until Android accepts the entire draft.
  Future<void> saveDesign(WikiDesign next) async {
    await _saveAppearance(next);
    if (_disposed) return;
    _edited = true;
    if (next.seed != design.seed) {
      systemColor = false;
      animatePalette = true;
    }
    design = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class WikiSettingsPage extends StatelessWidget {
  const WikiSettingsPage(this.appearance, {this.mark, super.key});

  final WikiAppearance appearance;
  final WikiPageMark? mark;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: WikiPageTitle('设置', mark: mark)),
    body: SafeArea(
      child: WikiPageWidth(
        maxWidth: WikiPageWidth.results(context),
        child: ArchiveBatch(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [WikiSettingsPanel(appearance)],
          ),
        ),
      ),
    ),
  );
}

/// The same live preferences are available inline on the tablet profile.
/// The surrounding page owns the scroll position in either presentation.
class WikiSettingsPanel extends StatelessWidget {
  const WikiSettingsPanel(this.appearance, {this.embedded = false, super.key});
  final bool embedded;

  final WikiAppearance appearance;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => ListenableBuilder(
      listenable: appearance,
      builder: (context, _) {
        final classic = appearance.classicStyle;
        final reduced = MediaQuery.disableAnimationsOf(context);
        final contrast = MediaQuery.highContrastOf(context);
        final compact =
            constraints.maxWidth - 202 <
            MediaQuery.textScalerOf(context).scale(16) * 8;
        final controls = <Widget>[
          wikiSwitchTile(
            context,
            key: const ValueKey('wiki-classic-setting'),
            secondary: compact ? null : const BlogIcon(Icons.history_rounded),
            title: const BalancedText('使用旧版界面'),
            subtitle: const BalancedText('蓝灰配色与经典布局'),
            value: classic,
            onChanged: (value) => appearance.change(classicStyle: value),
          ),
          if (!classic)
            wikiSwitchTile(
              context,
              key: const ValueKey('wiki-glass-setting'),
              secondary: compact
                  ? null
                  : const BlogIcon(Icons.water_drop_outlined, hue: 178),
              title: const BalancedText('液态玻璃'),
              subtitle: BalancedText(
                appearance.lowPerformance
                    ? '低性能模式下暂停'
                    : reduced || contrast
                    ? '系统辅助功能已简化效果'
                    : '按住开关或拖动底栏预览',
              ),
              value: appearance.liquidGlass,
              onChanged: (value) => appearance.change(liquidGlass: value),
            ),
          if (!classic && appearance.hasSystemColor)
            wikiSwitchTile(
              context,
              secondary: compact
                  ? null
                  : const BlogIcon(Icons.palette_outlined, hue: 266),
              title: const BalancedText('使用系统配色'),
              subtitle: const BalancedText('跟随 Android 主题色'),
              value: appearance.systemColor,
              onChanged: (value) => appearance.change(systemColor: value),
            ),
          wikiSwitchTile(
            context,
            secondary: compact
                ? null
                : const BlogIcon(Icons.speed_rounded, hue: 178),
            title: const BalancedText('低性能模式'),
            subtitle: classic ? null : const BalancedText('停用玻璃并简化动画'),
            value: appearance.lowPerformance,
            onChanged: (value) => appearance.change(lowPerformance: value),
          ),
          wikiSwitchTile(
            context,
            secondary: compact
                ? null
                : const BlogIcon(Icons.calendar_month_outlined),
            title: const BalancedText('启动时打开课表'),
            value: appearance.openScheduleOnLaunch,
            onChanged: (value) =>
                appearance.change(openScheduleOnLaunch: value),
          ),
        ];
        if (classic && !embedded) {
          return ExpressiveList(
            adaptive: true,
            children: [
              ListTile(
                leading: compact
                    ? null
                    : const BlogIcon(Icons.palette_outlined),
                title: const ArchiveText('主题'),
                trailing: DropdownButton<ThemeMode>(
                  value: appearance.theme,
                  underline: const SizedBox.shrink(),
                  items: const [
                    DropdownMenuItem(
                      value: ThemeMode.system,
                      child: ArchiveText('跟随系统'),
                    ),
                    DropdownMenuItem(
                      value: ThemeMode.light,
                      child: ArchiveText('浅色'),
                    ),
                    DropdownMenuItem(
                      value: ThemeMode.dark,
                      child: ArchiveText('深色'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) appearance.change(theme: value);
                  },
                ),
              ),
              ...controls,
            ],
          );
        }
        final theme = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 2, 6, 14),
                child: ArchiveText(
                  '主题',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
            ),
            _ThemeChoices(appearance),
          ],
        );
        if (!embedded && WikiPageWidth.tablet(context)) {
          return WikiSections(
            first: theme,
            second: ExpressiveList(children: controls),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            theme,
            const SizedBox(height: 24),
            ExpressiveList(children: controls),
          ],
        );
      },
    ),
  );
}

/// Summarize the active palette and spacing on the tablet's design shortcut.
/// The editor remains the only place that applies a custom design.
class WikiDesignSummary extends StatelessWidget {
  const WikiDesignSummary(this.appearance, {super.key});
  final WikiAppearance appearance;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final name =
        !appearance.classicStyle &&
            appearance.systemColor &&
            appearance.hasSystemColor
        ? '系统配色'
        : appearance.design.seed == null
        ? '默认配色'
        : '自选配色';
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BalancedText('$name · ${appearance.design.density.label}间距'),
          const SizedBox(height: 10),
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                height: 20,
                child: Row(
                  children: [
                    for (final color in [
                      c.primary,
                      c.primaryContainer,
                      c.secondary,
                      c.secondaryContainer,
                      c.tertiary,
                      c.tertiaryContainer,
                    ])
                      Expanded(
                        child: ColoredBox(
                          color: color,
                          child: const SizedBox.expand(),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeChoices extends StatelessWidget {
  const _ThemeChoices(this.appearance);
  final WikiAppearance appearance;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    final large =
        !WikiPageWidth.tablet(context) &&
            MediaQuery.textScalerOf(context).scale(14) > 19 ||
        MediaQuery.sizeOf(context).width < 350;
    Widget choice(ThemeMode mode, String label, IconData icon) {
      final active = appearance.theme == mode;
      final ink = active ? c.onPrimary : c.onSurface;
      final content = <Widget>[
        Icon(icon, size: 27, color: ink),
        SizedBox(width: large ? 12 : 0, height: large ? 0 : 10),
        ArchiveText(
          label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(color: ink),
        ),
      ];
      return Semantics(
        selected: active,
        button: true,
        child: WikiElastic(
          child: Material(
            animationDuration: duration,
            color: active ? c.primary : c.panel,
            borderRadius: BorderRadius.circular(
              appearance.classicStyle
                  ? 12
                  : active
                  ? 32
                  : 14,
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => appearance.change(theme: mode),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: large ? 14 : 22),
                child: large
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: content,
                      )
                    : Column(mainAxisSize: MainAxisSize.min, children: content),
              ),
            ),
          ),
        ),
      );
    }

    final items = [
      choice(ThemeMode.system, '跟随系统', Icons.brightness_auto_rounded),
      choice(ThemeMode.light, '浅色', Icons.light_mode_rounded),
      choice(ThemeMode.dark, '深色', Icons.dark_mode_rounded),
    ];
    return large
        ? Column(
            spacing: 4,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: items,
          )
        : Row(
            spacing: 4,
            children: [for (final item in items) Expanded(child: item)],
          );
  }
}
