import 'archive_motion.dart';
import 'responsive_layout.dart';
import 'style_example.dart';
import 'wiki_motion.dart';
import 'wiki_glass.dart';
import 'dock_editor.dart';
import 'motion_editor.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'balanced_text.dart';
import 'color_picker.dart';
import 'expressive.dart';
import 'home_layout.dart';
import 'home_tools.dart';
import 'wiki_style.dart';

class DesignEditor extends StatefulWidget {
  const DesignEditor({
    required this.initial,
    required this.onApply,
    this.lowPerformance = false,
    this.layout = const HomeLayout(),
    this.systemSeed,
    required this.systemColor,
    required this.courses,
    super.key,
  });

  final WikiDesign initial;
  final Future<void> Function(WikiDesign) onApply;
  final bool lowPerformance;
  final HomeLayout layout;
  final Color? systemSeed;
  final bool systemColor;
  final List<String> courses;
  @override
  State<DesignEditor> createState() => _DesignEditorState();
}

class _DesignEditorState extends State<DesignEditor> {
  late WikiDesign draft = widget.initial;
  bool picking = false;
  bool saving = false;

  void change(WikiDesign next) => setState(() => draft = next);

  Future<void> pickBackground() async {
    if (picking || saving) return;
    setState(() => picking = true);
    try {
      final bytes = await const MethodChannel('wiki/native')
          .invokeMethod<Uint8List>('pickBackground');
      if (!mounted || bytes == null) return;
      change(
        draft.copyWith(
          background: WikiBackground(
            bytes,
            opacity: draft.background?.opacity ?? WikiBackground.defaultOpacity,
          ),
        ),
      );
    } on Exception catch (error) {
      if (mounted) {
        final unavailable =
            error is PlatformException && error.code == 'picker_unavailable';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(unavailable ? '无法打开系统图片选择器' : '无法读取这张图片，请选择其他图片'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  Future<void> apply() async {
    if (picking || saving) return;
    setState(() => saving = true);
    try {
      await widget.onApply(draft);
      if (mounted) Navigator.pop(context);
    } on Exception {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('样式保存失败，请重试')));
    }
  }

  Future<void> colorPicker() async {
    final current =
        draft.seed ??
        (Theme.of(context).colorScheme.primary.toARGB32() & 0xffffff);
    final rgb = await pickRgb(context, current);
    if (mounted && rgb != null) change(draft.copyWith(seed: rgb));
  }

  Widget heading(String label) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
    child: ArchiveText(
      label,
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.w800),
    ),
  );

  Widget card(List<Widget> children) => Material(
    color: Theme.of(context).colorScheme.panel,
    borderRadius: BorderRadius.circular(22),
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  bool? _expanded;
  Brightness? _brightness;

  Widget withPreview(Widget controls, ThemeData theme, {bool layout = false}) {
    return LayoutBuilder(
      builder: (context, box) {
        final tablet = WikiPageWidth.tablet(context);
        final sideBySide =
            tablet || box.maxWidth >= 920 && WikiPageWidth.split(context);
        final open = _expanded ?? box.maxHeight >= 440;
        final dark = theme.brightness == Brightness.dark;
        final floating =
            (!layout || tablet) &&
            WikiStyle.glass(context) &&
            !draft.transitions.disabledGlass.contains(GlassArea.dock);
        final sample = SizedBox(
          width: (box.maxWidth * (sideBySide ? .45 : 1) - 20).clamp(
            floating ? 0.0 : 300.0,
            tablet ? 610.0 : 490.0,
          ),
          child: StyleExample(
            design: draft,
            theme: theme,
            layout: widget.layout,
            showLayout: layout,
            overview: tablet,
          ),
        );
        final preview = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 18, right: 8),
              child: Row(
                children: [
                  Icon(
                    Icons.visibility_outlined,
                    color: Theme.of(context).colorScheme.primary,
                    size: 19,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: ArchiveText(
                        '实时预览',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  ),
                  if (open)
                    IconButton(
                      key: const ValueKey('sample-brightness'),
                      tooltip: dark ? '预览浅色' : '预览深色',
                      onPressed: () => setState(
                        () => _brightness = dark
                            ? Brightness.light
                            : Brightness.dark,
                      ),
                      icon: Icon(
                        dark
                            ? Icons.light_mode_outlined
                            : Icons.dark_mode_outlined,
                      ),
                    ),
                  IconButton(
                    tooltip: open ? '收起预览' : '展开预览',
                    icon: Icon(
                      open
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                    ),
                    onPressed: () => setState(() => _expanded = !open),
                  ),
                ],
              ),
            ),
            WikiSwap(
              key: const ValueKey('style-preview-transition'),
              showSecond: open,
              first: const SizedBox.shrink(),
              second: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: sideBySide
                      ? box.maxHeight - 56
                      : floating
                      ? (box.maxHeight * .39).clamp(116.0, double.infinity)
                      : box.maxHeight * .39,
                ),
                child: tablet
                    ? SingleChildScrollView(
                        key: const ValueKey('design-overview'),
                        primary: false,
                        child: sample,
                      )
                    : floating
                    ? sample
                    : FittedBox(fit: BoxFit.scaleDown, child: sample),
              ),
            ),
          ],
        );
        if (sideBySide && open) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 9, child: preview),
              Expanded(flex: 11, child: controls),
            ],
          );
        }
        return Column(
          children: [
            preview,
            Expanded(child: controls),
          ],
        );
      },
    );
  }

  Widget themePage() {
    final seed = draft.seed;
    final photo = draft.background;
    final highContrast = MediaQuery.highContrastOf(context);
    return ListView(
      key: const PageStorageKey('design-theme'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        heading('背景图片'),
        card([
          ListTile(
            key: const ValueKey('pick-background'),
            leading: picking
                ? const SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : photo == null
                ? const Icon(Icons.add_photo_alternate_outlined)
                : ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.memory(
                      photo.bytes,
                      width: 44,
                      height: 44,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) =>
                          const Icon(Icons.broken_image_outlined),
                    ),
                  ),
            title: BalancedText(photo == null ? '从相册选择' : '更换图片'),
            subtitle: BalancedText(
              highContrast ? '高对比度模式下隐藏背景' : '五个主页面共用，图片仅存本机',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: picking ? null : pickBackground,
          ),
          if (photo != null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('不透明度 ${photo.opacity}%'),
                  TextButton(
                    key: const ValueKey('clear-background'),
                    onPressed: picking
                        ? null
                        : () => change(draft.copyWith(clearBackground: true)),
                    child: const Text('恢复默认背景'),
                  ),
                ],
              ),
            ),
            Slider(
              key: const ValueKey('background-opacity'),
              min: WikiBackground.minOpacity.toDouble(),
              max: WikiBackground.maxOpacity.toDouble(),
              divisions: WikiBackground.maxOpacity - WikiBackground.minOpacity,
              value: photo.opacity.toDouble(),
              semanticFormatterCallback: (v) => '背景图片不透明度 ${v.round()}%',
              onChanged: (value) => change(
                draft.copyWith(background: photo.withOpacity(value.round())),
              ),
            ),
          ],
        ]),
        heading('主题色'),
        card([
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
            child: ColorSwatches(
              selected: seed,
              onChanged: (color) => change(draft.copyWith(seed: color)),
            ),
          ),
          ListTile(
            key: const ValueKey('custom-theme'),
            leading: const Icon(Icons.colorize_outlined),
            title: const BalancedText('自选主题色'),
            subtitle: ArchiveText(seed == null ? 'RGB / HEX' : hexColor(seed)),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: colorPicker,
          ),
          if (seed != null)
            TextButton(
              onPressed: () => change(draft.copyWith(clearSeed: true)),
              child: const ArchiveText('使用默认主题色'),
            ),
        ]),
        if (widget.systemColor)
          const Padding(
            padding: EdgeInsets.all(10),
            child: BalancedText('修改主题色后将停用系统配色'),
          ),
        heading('样式预设'),
        card([
          for (final (name, ink, radius, density, colorful) in const [
            ('清爽蓝', 0x2455ce, 24.0, ViewDensity.standard, true),
            ('松石绿', 0x007b7e, 30.0, ViewDensity.roomy, true),
            ('石墨灰', 0x505963, 10.0, ViewDensity.compact, false),
            ('暮樱粉', 0xb43979, 32.0, ViewDensity.standard, false),
          ])
            ListTile(
              leading: ColorDot(opaque(ink)),
              title: ArchiveText(name),
              subtitle: BalancedText(
                '${density.label} · ${radius.round()} 圆角 · ${colorful ? '多彩图标' : '统一图标色'}',
              ),
              onTap: () => change(
                draft.copyWith(
                  seed: ink,
                  radius: radius,
                  density: density,
                  coloredIcons: colorful,
                ),
              ),
              trailing:
                  draft.seed == ink &&
                      draft.radius == radius &&
                      draft.density == density &&
                      draft.coloredIcons == colorful
                  ? const Icon(Icons.check_rounded)
                  : null,
            ),
        ]),
      ],
    );
  }

  Widget colorsPage(ColorScheme c) {
    Widget entry(Object key, String title, {Object? parent}) {
      final style = draft.style(key);
      final effective = draft.style(key, parent: parent);
      final onlyAccent = key == ColorZone.clock;
      final tones = effective.resolve(
        c,
        fallbackAccent: ColorZone.defaultAccent(
          key,
          c,
          classic: WikiStyle.classic(context),
        ),
        fill: c.panel,
      );
      final details = [
        if (style.empty && parent != null)
          '跟随分组'
        else if (style.accent != null)
          '强调色 ${hexColor(style.accent!)}'
        else if (parent != null)
          '沿用分组强调色'
        else
          '默认强调色',
        if (!onlyAccent && !style.empty)
          style.mode == SurfaceMode.custom && style.background != null
              ? '底色 ${hexColor(style.background!)}'
              : parent != null && style.mode == SurfaceMode.normal
              ? '沿用分组底色'
              : style.mode.label,
      ];
      return ListTile(
        key: ValueKey('color-${key is ColorZone ? key.name : key}'),
        leading: Container(
          width: 44,
          height: 40,
          decoration: BoxDecoration(
            color: tones.fill,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          alignment: Alignment.center,
          child: ColorDot(tones.accent, size: 22),
        ),
        title: BalancedText(title),
        subtitle: BalancedText(details.join(' · ')),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () async {
          final next = await pickAreaStyle(
            context,
            title,
            style,
            scheme: c,
            area: key,
            design: draft,
            layout: widget.layout,
            accentOnly: onlyAccent,
          );
          if (!mounted || next == null) return;
          change(draft.paint(key, next));
        },
      );
    }

    Widget group(String title, List<Widget> children, {bool open = false}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: card([
            ExpansionTile(
              key: PageStorageKey('areas-$title'),
              initiallyExpanded: open,
              title: BalancedText(title),
              shape: const Border(),
              collapsedShape: const Border(),
              children: children,
            ),
          ]),
        );
    Widget zone(ColorZone key) => entry(key, key.label);
    return ListView(
      key: const PageStorageKey('design-colors'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      children: [
        group('首页', [
          for (final key in [
            ColorZone.schedule,
            ColorZone.clock,
            ColorZone.agenda,
            ColorZone.exams,
            ColorZone.study,
            ColorZone.life,
          ])
            zone(key),
        ], open: true),
        group('顶栏', [
          zone(ColorZone.appBar),
          for (final key in [
            ColorZone.homeBar,
            ColorZone.weekBar,
            ColorZone.campusBar,
            ColorZone.profileBar,
          ])
            entry(key, key.label, parent: ColorZone.appBar),
        ]),
        group('底栏配色', [
          zone(ColorZone.dock),
          for (final item in draft.dock.slots)
            entry(WikiDesign.dockZone(item), '${item.label}选中项'),
        ]),
        group('课表与课程', [
          zone(ColorZone.lessons),
          for (final name in widget.courses)
            entry(WikiDesign.course(name), name, parent: ColorZone.lessons),
          if (widget.courses.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: BalancedText('有课表后可按课程单独配色'),
            ),
        ]),
        for (final panel in [HomePanel.study, HomePanel.life])
          group('${panel.title}工具', [
            for (final tool in HomeToolGroup.entries(panel))
              entry(
                WikiDesign.tool(tool.path),
                tool.label,
                parent: panel == HomePanel.study
                    ? ColorZone.study
                    : ColorZone.life,
              ),
          ]),
        group('校园与个人', [
          for (final key in [
            ColorZone.filters,
            ColorZone.campusCards,
            ColorZone.account,
            ColorZone.lists,
          ])
            zone(key),
        ]),
        group('工具页面', [
          for (final key in [
            ColorZone.grades,
            ColorZone.gpa,
            ColorZone.countdown,
          ])
            zone(key),
        ]),
        if (draft.areas.isNotEmpty)
          TextButton(
            onPressed: () => change(draft.copyWith(areas: const {})),
            child: const ArchiveText('重置所有分区配色'),
          ),
      ],
    );
  }

  Widget layoutPage() {
    Widget options<T>(
      String title,
      Map<T, String> values,
      T current,
      ValueChanged<T> update,
    ) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ArchiveText(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            children: [
              for (final e in values.entries)
                ChoiceChip(
                  selected: e.key == current,
                  showCheckmark: false,
                  label: ArchiveText(e.value),
                  onSelected: (_) => update(e.key),
                ),
            ],
          ),
        ],
      ),
    );
    Widget option(String title, bool value, ValueChanged<bool> change) =>
        wikiSwitchTile(
          context,
          title: BalancedText(title),
          value: value,
          onChanged: change,
        );
    return ListView(
      key: const PageStorageKey('design-layout'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        heading('卡片与图标'),
        card([
          options(
            '疏密',
            {for (final d in ViewDensity.values) d: d.label},
            draft.density,
            (d) => change(draft.copyWith(density: d)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const ArchiveText('圆角'),
                Expanded(
                  child: Slider(
                    value: draft.radius ?? 24,
                    max: 36,
                    divisions: 36,
                    onChanged: (v) => change(draft.copyWith(radius: v)),
                  ),
                ),
                ArchiveText(
                  draft.radius == null ? '默认' : '${draft.radius!.round()}',
                ),
                if (draft.radius != null)
                  IconButton(
                    tooltip: '重置圆角',
                    icon: const Icon(Icons.undo_rounded),
                    onPressed: () => change(draft.copyWith(resetRadius: true)),
                  ),
              ],
            ),
          ),
          option(
            '多彩图标',
            draft.coloredIcons,
            (v) => change(draft.copyWith(coloredIcons: v)),
          ),
        ]),
        heading('显示内容'),
        card([
          option(
            '首页显示日期',
            draft.showDate,
            (v) => change(draft.copyWith(showDate: v)),
          ),
          option(
            '课程显示教室',
            draft.showRooms,
            (v) => change(draft.copyWith(showRooms: v)),
          ),
          option(
            '课程显示教师',
            draft.showTeachers,
            (v) => change(draft.copyWith(showTeachers: v)),
          ),
        ]),
        heading('校园卡片'),
        card([
          option(
            '左侧图标',
            draft.showCampusLeading(WikiStyle.classic(context)),
            (v) => change(draft.copyWith(campusLeading: v)),
          ),
          option(
            '右下角淡色图案',
            draft.showCampusWatermark(WikiStyle.classic(context)),
            (v) => change(draft.copyWith(campusWatermark: v)),
          ),
          option(
            '校园卡片显示简介',
            draft.showCampusDescriptions,
            (v) => change(draft.copyWith(showCampusDescriptions: v)),
          ),
          if (draft.campusLeading != null || draft.campusWatermark != null)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                key: const ValueKey('campus-icons-reset'),
                onPressed: () => change(draft.copyWith(resetCampusIcons: true)),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('图标跟随界面'),
              ),
            ),
        ]),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = Theme.of(context);
    final brightness = _brightness ?? current.brightness;
    final seed = widget.systemColor && draft.seed == widget.initial.seed
        ? widget.systemSeed
        : draft.seed == null
        ? null
        : opaque(draft.seed!);
    final sampleTheme = WikiStyle.classic(context)
        ? classicTheme(brightness, customSeed: seed)
        : expressiveTheme(brightness, systemSeed: seed);
    final scheme = sampleTheme.colorScheme;
    final tablet = WikiPageWidth.tablet(context);
    Widget paired(Widget controls) =>
        tablet ? withPreview(controls, sampleTheme) : controls;
    final editor = DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: const FittedBox(fit: BoxFit.scaleDown, child: Text('配色与样式')),
          actions: [
            IconButton(
              tooltip: '恢复默认样式',
              icon: const Icon(Icons.restart_alt_rounded),
              onPressed: picking ? null : () => change(const WikiDesign()),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton(
                key: const ValueKey('apply-design'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                onPressed: picking || saving ? null : apply,
                child: Text(saving ? '保存中' : '完成'),
              ),
            ),
          ],
          bottom: TabBar(
            labelPadding: EdgeInsets.symmetric(horizontal: 6),
            tabs: [
              for (final label in ['主题', '分区', '布局', '底栏', '动效'])
                Tab(
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
                ),
            ],
          ),
        ),
        body: SafeArea(
          child: WikiPageWidth(
            maxWidth: WikiPageWidth.dashboard,
            child: TabBarView(
              children:
                  <Widget>[
                        withPreview(themePage(), sampleTheme),
                        paired(colorsPage(scheme)),
                        withPreview(layoutPage(), sampleTheme, layout: true),
                        paired(
                          DockEditor(
                            design: draft,
                            theme: sampleTheme,
                            onChanged: change,
                            showSample: !tablet,
                          ),
                        ),
                        MotionEditor(
                          design: draft,
                          theme: sampleTheme,
                          lowPerformance: widget.lowPerformance,
                          onChanged: change,
                        ),
                      ]
                      .asMap()
                      .entries
                      .map((entry) => _DesignTab(entry.key, entry.value))
                      .toList(),
            ),
          ),
        ),
      ),
    );
    return PopScope(
      canPop: !saving,
      child: AbsorbPointer(absorbing: saving, child: editor),
    );
  }
}

class _DesignTab extends StatelessWidget {
  const _DesignTab(this.index, this.child);

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tabs = DefaultTabController.of(context);
    return ListenableBuilder(
      listenable: tabs,
      child: index == 0 || index == 2 || WikiPageWidth.tablet(context)
          ? child
          : WikiPageWidth(child: child),
      builder: (context, body) =>
          ArchiveBatch(active: tabs.index == index, child: body!),
    );
  }
}
