import 'package:flutter/material.dart';

import 'archive_motion.dart';
import 'balanced_text.dart';
import 'blog_surface.dart' show ContentReveal, WikiPageMark;
import 'clock_picker.dart';
import 'wiki_page.dart';
import 'daily_timeline.dart';
import 'dashboard_edit.dart';
import 'exam_schedule.dart';
import 'home_clock.dart';
import 'home_exam_picker.dart';
import 'home_layout.dart';
import 'home_tools.dart';
import 'responsive_layout.dart';
import 'wiki_glass.dart';
import 'wiki_motion.dart';
import 'wiki_select.dart';
import 'wiki_style.dart';

/// Normal and editable cards occupy the same keyed, reorderable list.
/// The draft stays local until Done, including when opening a picker.
class HomeEditor extends StatefulWidget {
  const HomeEditor({
    required this.editing,
    required this.controller,
    required this.appBar,
    required this.status,
    required this.panels,
    required this.mark,
    required this.buildPreview,
    required this.bottomSpace,
    required this.layout,
    required this.now,
    required this.onSave,
    required this.design,
    required this.segments,
    required this.week,
    required this.exams,
    required this.onClose,
    super.key,
  });

  final bool editing;
  final WikiPageMark Function(Entry) mark;
  final ScrollController controller;
  final AppBar appBar;
  final Widget status;
  final Map<HomePanel, Widget> panels;
  final Map<HomePanel, Widget> Function(HomeLayout, WikiDesign) buildPreview;
  final double bottomSpace;
  final HomeLayout layout;
  final DateTime now;
  final Future<void> Function(HomeLayout, WikiDesign) onSave;
  final WikiDesign design;
  final List<DailySegment> segments;
  final List<ScheduledExam> exams;
  final int? week;
  final VoidCallback onClose;

  @override
  State<HomeEditor> createState() => _HomeEditorState();
}

class _HomeEditorState extends State<HomeEditor> {
  late HomeLayout draft = widget.layout;
  bool saving = false;

  late WikiDesign style = widget.design;
  void setDesign(WikiDesign value) {
    if (mounted && !saving) setState(() => style = value);
  }

  void reset() {
    final retained = Map.of(style.areas)
      ..removeWhere(
        (key, _) =>
            key.startsWith('tool:') ||
            [
              ColorZone.schedule,
              ColorZone.clock,
              ColorZone.agenda,
              ColorZone.exams,
              ColorZone.study,
              ColorZone.life,
            ].any((zone) => zone.name == key),
      );
    setDesign(style.copyWith(areas: retained));
    edit(const HomeLayout());
  }

  @override
  void didUpdateWidget(HomeEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.editing && !oldWidget.editing) {
      draft = widget.layout;
      style = widget.design;
      saving = false;
    } else if (!widget.editing && oldWidget.editing) {
      saving = false;
    }
  }

  void edit(HomeLayout value) {
    if (mounted && !saving) setState(() => draft = value);
  }

  Future<void> done() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      await widget.onSave(draft, style);
      if (mounted) widget.onClose();
    } on Exception {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('首页保存失败，请重试')));
    }
  }

  Future<void> configure(
    BuildContext anchor,
    HomePanel panel,
    ColorZone zone,
  ) async {
    final original = draft;
    final oldStyle = style;
    if (panel == HomePanel.exams) {
      final value = await pickHomeExams(
        anchor,
        draft.exams,
        widget.exams,
        onPreview: (value) => edit(draft.copyWith(exams: value)),
        onPaint: () => dashboardSettings(
          anchor,
          title: '考试配色',
          area: zone,
          design: () => style,
          onDesign: setDesign,
        ),
      );
      if (value == null) setDesign(oldStyle);
      edit(value == null ? original : draft.copyWith(exams: value));
      return;
    }
    final applied = await dashboardSettings(
      anchor,
      title: panel.title,
      area: zone,
      design: () => style,
      onDesign: setDesign,
      settings: (context, refresh) {
        void update(HomeLayout value) {
          edit(value);
          if (context.mounted) refresh();
        }

        if (panel == HomePanel.schedule) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ClockEditor(
                layout: draft,
                now: widget.now,
                onEdit: update,
                week: widget.week,
                segments: widget.segments,
                onStyle: (value) {
                  setDesign(value);
                  if (context.mounted) refresh();
                },
              ),
              wikiSwitchTile(
                context,
                title: const BalancedText('课程时间轴'),
                contentPadding: EdgeInsets.zero,
                value: draft.timeline,
                onChanged: (show) => update(draft.copyWith(timeline: show)),
              ),
            ],
          );
        }
        return WikiSelect<int>(
          label: '工具列数',
          tooltip: '${panel.title}工具列数',
          value: draft.columns[panel] ?? 0,
          options: {for (int n = 0; n <= 4; n++) n: n == 0 ? '自动列数' : '$n 列'},
          onChanged: (n) => update(draft.withColumns(panel, n == 0 ? null : n)),
        );
      },
    );
    if (!applied) edit(original);
  }

  Widget section(
    BuildContext context,
    int index,
    HomePanel panel,
    bool editing,
    Map<HomePanel, Widget> previews,
  ) {
    final tools = panel == HomePanel.study || panel == HomePanel.life;
    final zone = switch (panel) {
      HomePanel.schedule => ColorZone.schedule,
      HomePanel.exams => ColorZone.exams,
      HomePanel.study => ColorZone.study,
      HomePanel.life => ColorZone.life,
    };
    return dashboardEditSection(
      context,
      name: panel.name,
      title: panel == HomePanel.exams ? '考试倒计时' : panel.title,
      index: index,
      hidden: editing
          ? draft.hiddenPanels.contains(panel)
          : !previews.containsKey(panel),
      editing: editing,
      alreadyTitled: tools,
      interactive: tools,
      onEdit: (anchor) => configure(anchor, panel, zone),
      onToggle: () => edit(draft.togglePanel(panel)),
      child: editing && tools
          ? HomeToolGroup.edit(
              group: panel,
              layout: draft,
              mark: widget.mark,
              onEdit: edit,
              onColor: (anchor, entry) => dashboardSettings(
                anchor,
                title: entry.label,
                area: WikiDesign.tool(entry.path),
                design: () => style,
                onDesign: setDesign,
              ),
            )
          : previews[panel] ?? const SizedBox.shrink(),
    );
  }

  Widget _preview() {
    final panels = widget.buildPreview(draft, style);
    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: WikiStyle(
        look: WikiStyle.of(context),
        design: style,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 16, 14),
              child: ArchiveText(
                '实时预览',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            Expanded(
              child: HeroMode(
                enabled: false,
                child: ListView(
                  primary: false,
                  key: const ValueKey('home-draft-preview'),
                  padding: const EdgeInsets.fromLTRB(10, 0, 16, 24),
                  children: [
                    if (panels.isEmpty)
                      const Center(child: BalancedText('所有板块已隐藏')),
                    for (final panel in panels.entries)
                      IgnorePointer(
                        key: ValueKey('draft-${panel.key.name}'),
                        child: ExcludeFocus(
                          child: ExcludeSemantics(child: panel.value),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DashboardMorph(editing: widget.editing, builder: buildDashboard);
  }

  Widget buildDashboard(BuildContext context, bool editing) {
    final classic = WikiStyle.classic(context);
    final reduced =
        WikiMotion.reduced(context) || style.motion != MotionChoice.full;
    final panels = editing ? draft.panels : widget.layout.panels;
    final wide = WikiPageWidth.split(context);
    final tablet = WikiPageWidth.tablet(context);
    // On phones the keyed list and card faces stay mounted in both modes.
    Widget editPane(Widget child) => tablet && editing
        ? FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: .5,
            child: Padding(
              padding: const EdgeInsets.only(right: 10),
              child: child,
            ),
          )
        : child;
    final columns = wide && widget.panels.length >= 2;
    Widget columnLayout(int index) {
      if (index != 0) return const SizedBox.shrink();
      return WikiColumns(
        key: const ValueKey('home-columns'),
        children: [
          for (final id in widget.layout.panels)
            if (widget.panels[id] case final section?)
              KeyedSubtree(key: ValueKey(id.name), child: section),
        ],
      );
    }

    final previews = editing
        ? widget.buildPreview(draft, style)
        : const <HomePanel, Widget>{};

    final editorBar = dashboardEditBar(
      title: '编辑首页',
      saving: saving,
      onCancel: widget.onClose,
      onReset: reset,
      onDone: done,
    );
    return WikiPopScope(
      canPop: !editing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && editing && !saving) widget.onClose();
      },
      child: AbsorbPointer(
        absorbing: saving,
        child: Column(
          children: [
            DashboardToolbar(
              key: const ValueKey('home-edit-toolbar'),
              normal: widget.appBar,
              editor: editorBar,
              editing: widget.editing,
            ),
            Expanded(
              child: SafeArea(
                top: false,
                bottom: false,
                child: WikiPageWidth(
                  maxWidth: columns || (editing && tablet)
                      ? WikiPageWidth.dashboard
                      : WikiPageWidth.reading,
                  child: ArchiveBatch(
                    playOnMount: true,
                    revision: null,
                    scene: MotionScene.cards,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        DashboardEditList(
                          listKey: const ValueKey('home-scroll'),
                          controller: widget.controller,
                          padding: EdgeInsets.fromLTRB(
                            16,
                            classic ? 12 : 4,
                            16,
                            24 +
                                (editing
                                    ? MediaQuery.viewPaddingOf(context).bottom
                                    : widget.bottomSpace),
                          ),

                          header: WikiSwap(
                            editor: true,
                            showSecond: editing,
                            first: Column(
                              children: [
                                widget.status,
                                if (widget.panels.isEmpty)
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 48),
                                    child: Center(
                                      child: ArchiveText('点右上角的编辑图标添加板块'),
                                    ),
                                  ),
                              ],
                            ),
                            second: const SizedBox.shrink(),
                          ),
                          itemCount: panels.length,
                          itemBuilder: (context, index) {
                            final panel = panels[index];
                            final design = editing ? style : widget.design;
                            final face = WikiStyle(
                              look: WikiStyle.of(context),
                              design: design,
                              child: Builder(
                                builder: (context) => section(
                                  context,
                                  index,
                                  panel,
                                  editing,
                                  editing ? previews : widget.panels,
                                ),
                              ),
                            );
                            return KeyedSubtree(
                              key: ValueKey(panel),
                              child: columns && !editing
                                  ? columnLayout(index)
                                  : editPane(face),
                            );
                          },
                          onReorder: (from, to) {
                            if (editing) edit(draft.movePanel(from, to));
                          },
                          reduced: reduced,
                        ),
                        if (editing && tablet)
                          FractionallySizedBox(
                            alignment: Alignment.centerRight,
                            widthFactor: .5,
                            child: ContentReveal.grouped(_preview()),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClockEditor extends StatelessWidget {
  const _ClockEditor({
    required this.layout,
    required this.now,
    required this.onEdit,
    required this.segments,
    required this.onStyle,
    required this.week,
  });
  final HomeLayout layout;
  final DateTime now;
  final ValueChanged<HomeLayout> onEdit;
  final List<DailySegment> segments;
  final ValueChanged<WikiDesign> onStyle;
  final int? week;

  @override
  Widget build(BuildContext context) {
    final face = layout.clock(classic: WikiStyle.classic(context));
    final c = Theme.of(context).colorScheme;
    final leading = layout.clockLeading;
    final visible = face != ClockFace.hidden;
    Future<void> pick() async {
      final previous = context.design;
      final next = await pickClockFace(
        context,
        now,
        layout,
        week,
        onStyle,
        onEdit,
      );
      if (!context.mounted) return;
      if (next == null) onStyle(previous);
      onEdit(next ?? layout);
    }

    return Padding(
      padding: EdgeInsets.zero,
      child: LayoutBuilder(
        builder: (context, box) {
          final side = ((box.maxWidth < 280 ? 78.0 : 96.0) * layout.clockSize)
              .clamp(58.0, 115.0);
          final clock = HomeClock(face, now, side: side, segments: segments);
          final handle = Draggable<ClockFace>(
            data: face,
            axis: Axis.horizontal,
            maxSimultaneousDrags: 1,
            dragAnchorStrategy: pointerDragAnchorStrategy,
            onDragEnd: (details) {
              if (!context.mounted) return;
              final bounds = context.findRenderObject()! as RenderBox;
              final left =
                  bounds.globalToLocal(details.offset).dx <
                  bounds.size.width / 2;
              if (left != leading) onEdit(layout.copyWith(clockLeading: left));
            },
            feedback: FractionalTranslation(
              translation: const Offset(-.5, -.5),
              child: Material(color: Colors.transparent, child: clock),
            ),
            childWhenDragging: Opacity(opacity: .18, child: clock),
            child: InkWell(
              key: const ValueKey('drag-clock'),
              borderRadius: BorderRadius.circular(18),
              onTap: pick,
              child: clock,
            ),
          );
          return Row(
            children: [
              if (visible && leading) ...[handle, const SizedBox(width: 8)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FilledButton.tonalIcon(
                      key: const ValueKey('clock-picker'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        foregroundColor: c.onPrimaryContainer,
                        backgroundColor: c.surfaceContainerLowest,
                      ),
                      onPressed: pick,
                      icon: const Icon(Icons.watch_later_outlined, size: 18),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: ArchiveText(visible ? '更换表盘' : '显示时钟'),
                      ),
                    ),
                    if (visible)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          foregroundColor: c.onPrimaryContainer,
                        ),
                        onPressed: () =>
                            onEdit(layout.copyWith(clockLeading: !leading)),
                        icon: const Icon(Icons.swap_horiz_rounded, size: 21),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: ArchiveText(leading ? '移到右侧' : '移到左侧'),
                        ),
                      ),
                  ],
                ),
              ),
              if (visible && !leading) ...[const SizedBox(width: 8), handle],
            ],
          );
        },
      ),
    );
  }
}
