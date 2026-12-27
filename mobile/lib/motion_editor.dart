import 'package:flutter/material.dart';

import 'archive_motion.dart';
import 'balanced_text.dart';
import 'expressive.dart';
import 'motion_preview.dart';
import 'responsive_layout.dart';
import 'week_menu.dart';
import 'wiki_glass.dart';
import 'wiki_motion.dart';
import 'wiki_style.dart';

class MotionEditor extends StatefulWidget {
  const MotionEditor({
    required this.design,
    required this.theme,
    required this.lowPerformance,
    required this.onChanged,
    super.key,
  });
  final WikiDesign design;
  final ThemeData theme;
  final bool lowPerformance;
  final ValueChanged<WikiDesign> onChanged;

  @override
  State<MotionEditor> createState() => _MotionEditorState();
}

class _MotionEditorState extends State<MotionEditor> {
  bool? expanded;
  MotionScene? scene;
  int revision = 0;
  MotionPreferences get preferences => widget.design.transitions;
  bool get restricted =>
      widget.lowPerformance ||
      MediaQueryData.fromView(View.of(context)).disableAnimations;

  void update(MotionPreferences value) =>
      widget.onChanged(widget.design.copyWith(transitions: value));

  void demonstrate(MotionScene? target) => setState(() {
    scene = target;
    revision++;
  });

  void choose(PageEffect effect) {
    update(preferences.copyWith(effect: effect));
    demonstrate(null);
  }

  Future<T?> picker<T>(String title, Map<T, String> items, T current) =>
      showWikiSheet<T>(
        context,
        (inner) => SafeArea(
          top: false,
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 16),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
                child: Text(title, style: Theme.of(inner).textTheme.titleLarge),
              ),
              for (final entry in items.entries)
                ListTile(
                  key: ValueKey('motion-choice-${entry.key}'),
                  selected: current == entry.key,
                  title: Text(entry.value),
                  trailing: current == entry.key
                      ? const Icon(Icons.check_rounded)
                      : null,
                  onTap: () => Navigator.pop(inner, entry.key),
                ),
            ],
          ),
        ),
      );

  Future<void> setScene(MotionScene target) async {
    final selected = await picker(target.label, {
      for (final e in PageEffect.values)
        e: e == PageEffect.automatic ? '跟随全局' : e.label,
    }, preferences.scenes[target] ?? PageEffect.automatic);
    if (selected == null || !mounted) return;
    update(preferences.withScene(target, selected));
    demonstrate(target);
  }

  Future<void> setMenu() async {
    final value = await picker('弹出菜单', {
      for (final e in MenuEffect.values) e: e.label,
    }, preferences.menu);
    if (mounted && value != null) update(preferences.copyWith(menu: value));
  }

  Widget heading(String title, {Widget? trailing}) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 12, 0, 8),
    child: Row(
      children: [
        Expanded(
          child: BalancedText(
            title,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        ?trailing,
      ],
    ),
  );

  Widget group(List<Widget> rows) => Material(
    color: Theme.of(context).colorScheme.panel,
    borderRadius: BorderRadius.circular(22),
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    ),
  );

  Widget styles() => LayoutBuilder(
    builder: (context, bounds) {
      final c = Theme.of(context).colorScheme;
      final font = MediaQuery.textScalerOf(context).scale(14);
      final n = bounds.maxWidth >= (font * 4 + 34) * 3 ? 3 : 2;
      final width = (bounds.maxWidth - (n - 1) * 8) / n;
      Widget option(PageEffect effect) {
        final selected = preferences.effect == effect;
        final ink = selected ? c.onPrimaryContainer : c.onSurface;
        return SizedBox(
          width: width,
          child: Semantics(
            selected: selected,
            button: true,
            child: Material(
              color: selected ? c.primaryContainer : c.panel,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: ValueKey('effect-${effect.name}'),
                onTap: () => choose(effect),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 12,
                  ),
                  child: Column(
                    children: [
                      Icon(
                        effect.icon,
                        color: selected ? ink : c.primary,
                        size: 26,
                      ),
                      const SizedBox(height: 7),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: ArchiveText(
                          effect.label,
                          maxLines: 1,
                          style: TextStyle(
                            color: ink,
                            fontSize: 14,
                            fontWeight: selected
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }

      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final e in PageEffect.values)
            if (e != PageEffect.automatic) option(e),
        ],
      );
    },
  );

  Widget slider(
    String key,
    String title,
    String label,
    double value,
    double min,
    double max,
    int divisions,
    ValueChanged<double> onChanged,
  ) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: ArchiveText(title)),
            ArchiveText(
              label,
              style: TextStyle(color: Theme.of(context).colorScheme.primary),
            ),
          ],
        ),
        Slider(
          key: ValueKey(key),
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          semanticFormatterCallback: (v) => key == 'motion-speed'
              ? '${v.toStringAsFixed(1)} 倍'
              : '${(v * 100).round()}%',
          onChanged: onChanged,
          onChangeEnd: (_) => demonstrate(scene),
        ),
      ],
    ),
  );

  Widget setting(String key, String title, String value, VoidCallback change) {
    final size = MediaQuery.sizeOf(context);
    final large =
        MediaQuery.textScalerOf(context).scale(16) > 20 ||
        size.width < 350 ||
        (size.width >= 640 && size.height < 600);
    return ListTile(
      key: ValueKey(key),
      title: BalancedText(title),
      subtitle: large ? ArchiveText(value) : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!large)
            ArchiveText(
              value,
              style: TextStyle(color: Theme.of(context).colorScheme.primary),
            ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
      onTap: change,
    );
  }

  Widget controls({Widget? preview}) => WikiStyle(
    look: WikiStyle.of(context),
    design: widget.design,
    child: MediaQuery(
      data: MediaQuery.of(context).copyWith(
        disableAnimations:
            restricted || widget.design.motion == MotionChoice.off,
      ),
      child: Builder(builder: (c) => controlList(c, preview)),
    ),
  );

  Widget controlList(BuildContext context, Widget? preview) {
    final p = preferences;
    final look = WikiStyle.of(context);
    final motion = widget.design.motion;
    final glass =
        look == WikiLook.liquid && !MediaQuery.highContrastOf(context);
    final general = <Widget>[
      heading(
        '全局转场',
        trailing: FilterChip(
          key: const ValueKey('effect-automatic'),
          selected: p.effect == PageEffect.automatic,
          selectedColor: Theme.of(context).colorScheme.primary,
          checkmarkColor: Theme.of(context).colorScheme.onPrimary,
          label: ArchiveText(
            '跟随界面',
            style: TextStyle(
              color: p.effect == PageEffect.automatic
                  ? Theme.of(context).colorScheme.onPrimary
                  : null,
            ),
          ),
          onSelected: (_) => choose(PageEffect.automatic),
        ),
      ),
      styles(),
      if (restricted || motion == MotionChoice.off)
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 10, 6, 0),
          child: BalancedText(
            widget.lowPerformance
                ? '低性能模式下暂停动画'
                : restricted
                ? '系统已开启减少动态效果'
                : '动画强度已关闭，选择完整或轻柔可恢复',
          ),
        ),
      heading('速度与手感'),
      group([
        slider(
          'motion-speed',
          '切换速度',
          '${p.speed.toStringAsFixed(1)}×',
          p.speed,
          .5,
          2,
          15,
          (v) => update(p.copyWith(speed: v)),
        ),
        slider(
          'motion-bounce',
          '弹性强度',
          '${(p.bounce * 100).round()}%',
          p.bounce,
          0,
          1,
          20,
          (v) => update(p.copyWith(bounce: v)),
        ),
        wikiSwitchTile(
          context,
          key: const ValueKey('motion-scrub'),
          title: const BalancedText('拖动底栏时页面跟手'),
          value: p.followDrag,
          onChanged: (v) {
            update(p.copyWith(followDrag: v));
            setState(() => scene = MotionScene.tabs);
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ArchiveText('动画强度'),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final m in MotionChoice.values)
                    ChoiceChip(
                      key: ValueKey('intensity-${m.name}'),
                      selected: motion == m,
                      showCheckmark: false,
                      label: ArchiveText(m.label),
                      onSelected: (_) {
                        widget.onChanged(widget.design.copyWith(motion: m));
                        demonstrate(scene);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 4),
              BalancedText(
                '轻柔会减少回弹，关闭会同时停用玻璃动效。',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ]),
    ];
    final settings = ListView(
      key: const PageStorageKey('design-motion'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
      children: [
        if (preview == null) ...general,
        heading('分场景设置'),
        group([
          for (final target in MotionScene.values)
            setting(
              'scene-${target.name}',
              target.label,
              p.scenes[target]?.label ?? '跟随全局',
              () => setScene(target),
            ),
          setting('scene-menu', '弹出菜单', p.menu.label, setMenu),
          ListTile(
            title: const BalancedText('试用课表菜单'),
            subtitle: !glass && p.menuEffect == MenuEffect.merge
                ? const BalancedText('开启液态玻璃后显示融合效果')
                : null,
            trailing: WeekMenu(
              campus: 'huangjiahu',
              canClear: false,
              canExport: false,
              onSelected: (_) {},
            ),
          ),
        ]),
        heading('玻璃交互'),
        if (!glass || motion == MotionChoice.off || restricted)
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: BalancedText('偏好会保留，启用液态玻璃和动画后生效。'),
          ),
        group([
          for (final area in GlassArea.values)
            wikiSwitchTile(
              context,
              key: ValueKey('glass-${area.name}'),
              title: ArchiveText(area.label),
              value: !p.disabledGlass.contains(area),
              onChanged: (v) => update(p.withGlass(area, v)),
            ),
        ]),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          key: const ValueKey('restore-classic-motion'),
          icon: const Icon(Icons.auto_stories_outlined),
          label: const ArchiveText('恢复经典动效'),
          onPressed: () {
            widget.onChanged(
              widget.design.copyWith(
                motion: MotionChoice.full,
                transitions: MotionPreferences(
                  effect: PageEffect.turn,
                  disabledGlass: p.disabledGlass,
                ),
              ),
            );
            demonstrate(null);
          },
        ),
      ],
    );
    if (preview == null) return settings;
    return Row(
      key: const ValueKey('motion-panes'),
      children: [
        Expanded(
          child: Column(
            children: [
              preview,
              Expanded(
                child: ListView(
                  primary: false,
                  key: const PageStorageKey('design-motion-general'),
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  children: general,
                ),
              ),
            ],
          ),
        ),
        Expanded(child: settings),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final sideBySide = bounds.maxWidth >= 640 && bounds.maxHeight < 475;
      final canPreview = bounds.maxHeight >= 300 || sideBySide;
      final open =
          canPreview && (expanded ?? (sideBySide || bounds.maxHeight >= 410));
      final label = scene?.label ?? '全局转场';
      final preview = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 18, end: 6),
            child: Row(
              children: [
                Expanded(
                  child: FittedBox(
                    alignment: AlignmentDirectional.centerStart,
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '实时预览 · $label',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                ),
                if (open)
                  IconButton(
                    key: const ValueKey('replay-motion'),
                    tooltip: '重播动画',
                    icon: const Icon(Icons.replay_rounded),
                    onPressed: () => demonstrate(scene),
                  ),
                if (canPreview)
                  IconButton(
                    tooltip: open ? '收起预览' : '展开预览',
                    icon: Icon(open ? Icons.expand_less : Icons.expand_more),
                    onPressed: () => setState(() => expanded = !open),
                  ),
              ],
            ),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
              child: MotionPreview(
                design: widget.design,
                theme: widget.theme,
                scene: scene,
                revision: revision,
                disabled: restricted,
              ),
            ),
        ],
      );
      if (WikiPageWidth.tablet(context) && bounds.maxHeight >= 390) {
        return controls(preview: preview);
      }
      if (sideBySide && open) {
        return Row(
          children: [
            Expanded(child: SingleChildScrollView(child: preview)),
            Expanded(child: controls()),
          ],
        );
      }
      return Column(
        children: [
          preview,
          Expanded(child: controls()),
        ],
      );
    },
  );
}
