import 'wiki_glass.dart';
import 'color_picker.dart';
import 'daily_timeline.dart';
import 'balanced_text.dart';
import 'clock_picker.dart';
import 'exam_schedule.dart';
import 'home_exam_picker.dart';

import 'package:flutter/material.dart';

import 'home_clock.dart';
import 'home_layout.dart';
import 'home_tools.dart';
import 'third_party/flclash_dashboard_edit.dart';
import 'wiki_motion.dart';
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
  final ScrollController controller;
  final Widget appBar, status;
  final Map<HomePanel, Widget> panels;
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

class _HomeEditorState extends State<HomeEditor>
    with SingleTickerProviderStateMixin {
  late HomeLayout draft = widget.layout;
  bool saving = false;
  final _outgoing = <HomePanel, Widget>{};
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

  Future<void> paintArea(Object id, String title) async {
    final next = await pickAreaStyle(
      context,
      title,
      style.style(id),
      scheme: Theme.of(context).colorScheme,
      area: id,
      design: style,
      layout: draft,
    );
    if (next != null) setDesign(style.paint(id, next));
  }

  // Only two oscillations at entry. Idle editing needs no running ticker.
  late final sway = AnimationController(
    vsync: this,
    duration: DashboardEditSway.loop * .1,
  );
  late final phase = Tween<double>(begin: 0, end: .1).animate(sway);

  @override
  void didUpdateWidget(HomeEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.editing && !oldWidget.editing) {
      draft = widget.layout;
      style = widget.design;
      saving = false;
      if (!WikiMotion.reduced(context) && style.motion == MotionChoice.full) {
        sway.forward(from: 0);
      }
    } else if (!widget.editing && oldWidget.editing) {
      saving = false;
      sway.value = 1;
    }
  }

  @override
  void dispose() {
    sway.dispose();
    super.dispose();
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

  Widget section(BuildContext context, int index) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final panel = draft.panels[index];
    final hidden = draft.hiddenPanels.contains(panel);
    final tools = panel == HomePanel.study || panel == HomePanel.life;
    final columns = draft.columns[panel];
    final compact =
        MediaQuery.sizeOf(context).width - 244 <
        MediaQuery.textScalerOf(context).scale(16) * 3;
    final zone = switch (panel) {
      HomePanel.schedule => ColorZone.schedule,
      HomePanel.exams => ColorZone.exams,
      HomePanel.study => ColorZone.study,
      HomePanel.life => ColorZone.life,
    };
    final tones = style.resolve(
      zone,
      c,
      fill: panel == HomePanel.schedule
          ? c.primaryContainer
          : c.surfaceContainer,
    );
    final reduced =
        WikiMotion.reduced(context) || style.motion != MotionChoice.full;
    final card = Material(
      color: tones.fill,
      borderRadius: BorderRadius.circular(WikiStyle.classic(context) ? 14 : 24),
      clipBehavior: Clip.antiAlias,
      child: AreaContent(
        tones,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                children: [
                  ReorderableDragStartListener(
                    index: index,
                    key: ValueKey('drag-${panel.name}'),
                    child: Semantics(
                      label: '拖动${panel.title}',
                      child: SizedBox.square(
                        dimension: 40,
                        child: Icon(
                          Icons.drag_handle_rounded,
                          color: tones.muted,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: BalancedText(
                      panel.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        decoration: hidden ? TextDecoration.lineThrough : null,
                        color: hidden ? tones.muted : tones.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (!hidden && tools)
                    PopupMenuButton<int>(
                      popUpAnimationStyle: WikiMotion.menuStyle(context),
                      tooltip: '${panel.title}工具列数',
                      initialValue: columns ?? 0,
                      onSelected: (n) =>
                          edit(draft.withColumns(panel, n == 0 ? null : n)),
                      itemBuilder: (context) => [
                        for (int n = 0; n <= 4; n++)
                          CheckedPopupMenuItem(
                            value: n,
                            checked: (columns ?? 0) == n,
                            child: Text(n == 0 ? '自动列数' : '$n 列'),
                          ),
                      ],
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 4,
                        ),
                        child: compact
                            ? const Icon(Icons.view_column_outlined, size: 22)
                            : Row(
                                children: [
                                  Text(
                                    columns == null ? '自动' : '$columns 列',
                                    style: theme.textTheme.labelMedium,
                                  ),
                                  const Icon(
                                    Icons.arrow_drop_down_rounded,
                                    size: 18,
                                  ),
                                ],
                              ),
                      ),
                    ),
                  if (!hidden)
                    IconButton(
                      key: ValueKey('paint-${panel.name}'),
                      tooltip: '${panel.title}配色',
                      icon: const Icon(Icons.palette_outlined, size: 20),
                      onPressed: () => paintArea(zone, panel.title),
                    ),
                  IconButton(
                    key: ValueKey('toggle-${panel.name}'),
                    tooltip: '${hidden ? '显示' : '隐藏'}${panel.title}',
                    onPressed: () => edit(draft.togglePanel(panel)),
                    icon: Icon(
                      hidden
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),
            WikiSwap(
              showSecond: !hidden,
              first: const SizedBox.shrink(),
              second: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (panel == HomePanel.schedule) ...[
                    _ClockEditor(
                      layout: draft,
                      now: widget.now,
                      onEdit: edit,
                      week: widget.week,
                      segments: widget.segments,
                      onStyle: setDesign,
                    ),
                    wikiSwitchTile(
                      context,
                      title: const BalancedText('课程时间轴'),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                      ),
                      value: draft.timeline,
                      onChanged: (show) => edit(draft.copyWith(timeline: show)),
                    ),
                  ],
                  if (panel == HomePanel.exams)
                    ListTile(
                      key: const ValueKey('edit-exams'),
                      leading: const Icon(Icons.event_available_rounded),
                      title: BalancedText(draft.exams.label),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () async {
                        final value = await pickHomeExams(
                          context,
                          draft.exams,
                          widget.exams,
                        );
                        if (value != null) edit(draft.copyWith(exams: value));
                      },
                    ),
                  if (tools)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                      child: HomeToolGroup.edit(
                        group: panel,
                        onColor: (entry) =>
                            paintArea(WikiDesign.tool(entry.path), entry.label),
                        layout: draft,
                        onEdit: edit,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: reduced
          ? card
          : AnimatedBuilder(
              animation: sway,
              child: RepaintBoundary(child: card),
              builder: (context, child) => DashboardEditSway(
                sway: phase,
                seed: panel.index,
                strength: 1 - sway.value,
                child: child!,
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final editing = widget.editing;
    final classic = WikiStyle.classic(context);
    final reduced =
        WikiMotion.reduced(context) || style.motion != MotionChoice.full;
    final panels = editing ? draft.panels : widget.layout.panels;
    if (editing) _outgoing.clear();
    final editorBar = AppBar(
      leading: IconButton(
        tooltip: '取消',
        onPressed: widget.onClose,
        icon: const Icon(Icons.close_rounded),
      ),
      titleSpacing: 0,
      title: const FittedBox(fit: BoxFit.scaleDown, child: Text('编辑首页')),
      actions: [
        IconButton(
          tooltip: '恢复默认',
          onPressed: reset,
          icon: const Icon(Icons.restart_alt_rounded),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: FilledButton(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            onPressed: done,
            child: saving
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('完成'),
          ),
        ),
      ],
    );
    return PopScope(
      canPop: !editing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && editing && !saving) widget.onClose();
      },
      child: AbsorbPointer(
        absorbing: saving,
        child: Column(
          children: [
            WikiSwap(
              key: const ValueKey('home-edit-toolbar'),
              showSecond: editing,
              first: widget.appBar,
              second: editorBar,
            ),
            Expanded(
              child: SafeArea(
                top: false,
                bottom: false,
                child: ReorderableListView.builder(
                  key: const ValueKey('home-scroll'),
                  scrollController: widget.controller,
                  padding: EdgeInsets.fromLTRB(
                    16,
                    classic ? 12 : 4,
                    16,
                    24 +
                        (editing
                            ? MediaQuery.viewPaddingOf(context).bottom
                            : widget.bottomSpace),
                  ),
                  buildDefaultDragHandles: false,
                  header: WikiSwap(
                    showSecond: editing,
                    first: Column(
                      children: [
                        widget.status,
                        if (widget.panels.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 48),
                            child: Center(child: Text('点右上角的编辑图标添加板块')),
                          ),
                      ],
                    ),
                    second: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
                      child: BalancedText(
                        '拖动排序，点工具名隐藏或显示，长按调色',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  itemCount: panels.length,
                  itemBuilder: (context, index) {
                    final panel = panels[index];
                    return WikiSwap(
                      key: ValueKey(panel),
                      showSecond: editing,
                      first: widget.panels[panel] ?? const SizedBox.shrink(),
                      second: editing
                          ? _outgoing.putIfAbsent(
                              panel,
                              () => WikiStyle(
                                look: WikiStyle.of(context),
                                design: style,
                                child: Builder(
                                  builder: (context) => section(context, index),
                                ),
                              ),
                            )
                          : _outgoing[panel] ?? const SizedBox.shrink(),
                    );
                  },
                  onReorderItem: (from, to) {
                    if (editing) edit(draft.movePanel(from, to));
                  },
                  proxyDecorator: (child, index, animation) => reduced
                      ? child
                      : AnimatedBuilder(
                          animation: animation,
                          child: child,
                          builder: (context, child) => DashboardEditLift(
                            lift:
                                Curves.easeOut.transform(animation.value) * .46,
                            child: child!,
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
      final next = await pickClockFace(context, now, layout, week, onStyle);
      if (context.mounted && next != null) onEdit(next);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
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
                        child: Text(visible ? '更换表盘' : '显示时钟'),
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
                          child: Text(leading ? '移到右侧' : '移到左侧'),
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
