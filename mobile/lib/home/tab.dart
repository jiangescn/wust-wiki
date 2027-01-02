import 'package:flutter/material.dart';

import '../academic/dashboard_source.dart';
import '../academic/schedule_sync.dart';
import '../blog_surface.dart';
import '../dashboard/section.dart';
import '../delayed_loading.dart';
import '../exam_schedule.dart';
import '../expressive.dart';
import '../home_editor.dart';
import '../home_layout.dart';
import '../home_tools.dart';
import '../responsive_layout.dart';
import '../school_operation_status.dart';
import '../wiki_motion.dart';
import '../wiki_page.dart';
import '../wiki_style.dart';
import 'exam_card.dart';
import 'schedule.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({
    super.key,
    required this.store,
    required this.controller,
    required this.now,
    required this.personalExams,
    required this.examMark,
    required this.onReminders,
    required this.mark,
    required this.open,
    required this.fullSchedule,
    required this.active,
    required this.editing,
    required this.bottomSpace,
    this.onDesign,
  });
  final HomeSource store;
  final ScrollController controller;
  final DateTime Function() now;
  final List<ScheduledExam> personalExams;
  final WikiPageMark examMark;
  final void Function({required bool signIn}) onReminders;
  final WikiPageMark Function(Entry) mark;
  final void Function(Entry, WikiPageMark) open;
  final VoidCallback fullSchedule;
  final bool Function() active;
  final ValueNotifier<bool> editing;
  final double bottomSpace;
  final ValueChanged<WikiDesign>? onDesign;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  HomeSource get store => widget.store;
  bool refreshingToday = false;
  AgendaSelection? _agendaSelection;
  List<ScheduledExam> get homeExams =>
      mergeHomeExams(store.examSchedule ?? const [], widget.personalExams);
  DateTime get beijingNow => widget.now().toUtc().add(const Duration(hours: 8));

  Widget homeTitle(AreaColors bar) {
    final now = beijingNow;
    final type = Theme.of(context).textTheme;
    return Row(
      children: [
        const ExpressiveBadge(Icons.auto_stories_rounded, size: 40, lobes: 10),
        const SizedBox(width: 10),
        Expanded(
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '武科大 Wiki',
                  style: type.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: bar.ink,
                  ),
                ),
              ),
              if (context.design.showDate)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${now.month}月${now.day}日  星期${'一二三四五六日'[now.weekday - 1]}',
                    style: type.labelLarge?.copyWith(color: bar.muted),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> syncToday() async {
    if (refreshingToday) return;
    setState(() => refreshingToday = true);
    try {
      await syncAcademicSchedule(context, store);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is FormatException ? error.message : '课表同步失败，请稍后重试。',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => refreshingToday = false);
    }
  }

  Widget homeContent(AppBar appBar) {
    final design = context.design;
    final now = beijingNow;
    return HomeSchedule(
      store: store,
      now: now,
      selection: _agendaSelection,
      refreshingToday: refreshingToday,
      onSelect: (value) => setState(() => _agendaSelection = value),
      syncToday: syncToday,
      fullSchedule: widget.fullSchedule,
      builder: (week, todaySegments, timetable) {
        Map<HomePanel, Widget> buildPanels(
          HomeLayout layout,
          WikiDesign style, {
          bool inlineHeadings = false,
        }) {
          final order = layout.panels.where(
            (panel) =>
                !layout.hiddenPanels.contains(panel) &&
                HomeToolGroup.visible(panel, layout),
          );
          final sharedHeadings =
              inlineHeadings &&
              (!WikiPageWidth.split(context) || order.length < 2);
          final panels = <HomePanel, Widget>{};
          for (final (index, panel) in order.indexed) {
            panels[panel] = Padding(
              padding: EdgeInsets.only(
                top: index > 0 && panel == HomePanel.schedule ? 14 : 0,
              ),
              child: homePanel(
                panel,
                layout,
                style,
                () => timetable(layout, style),
                sharedHeadings,
              ),
            );
          }
          return panels;
        }

        final layout = store.homeLayout;
        final panels = buildPanels(layout, design, inlineHeadings: true);
        final inset = widget.bottomSpace;
        return ValueListenableBuilder<bool>(
          valueListenable: widget.editing,
          child: SchoolOperationStatus(store.foundation),
          builder: (context, editing, status) => HomeEditor(
            editing: editing && widget.active(),
            controller: widget.controller,
            appBar: appBar,
            status: status!,
            panels: panels,
            mark: widget.mark,
            buildPreview: buildPanels,
            bottomSpace: inset,
            layout: layout,
            now: now,
            week: week,
            exams: editing ? homeExams : const [],
            design: design,
            segments: todaySegments,
            onSave: (layout, style) async {
              await store.saveHomeLayout(
                layout,
                design: identical(design, style) ? null : style.encode(),
              );
              if (mounted) widget.onDesign?.call(style);
            },
            onClose: () => widget.editing.value = false,
          ),
        );
      },
    );
  }

  Widget homePanel(
    HomePanel panel,
    HomeLayout layout,
    WikiDesign style,
    Widget Function() timetable,
    bool inlineHeadings,
  ) => switch (panel) {
    HomePanel.schedule => ContentReveal.grouped(
      timetable(),
      revision: (store.initialized, store.schedule),
    ),
    HomePanel.exams => ContentReveal.sequence(
      HomeExamCard(
        store: store,
        layout: layout,
        style: style,
        now: widget.now(),
        personalExams: widget.personalExams,
        mark: widget.examMark,
        onOpen: widget.onReminders,
      ),
      revision: store.examSchedule,
    ),
    HomePanel.study || HomePanel.life => HomeToolGroup(
      group: panel,
      layout: layout,
      open: widget.open,
      showHeading: !inlineHeadings,
      mark: widget.mark,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final classic = WikiStyle.classic(context);
    final appBar = dashboardBar(
      context,
      zone: ColorZone.homeBar,
      title: WikiTab.home.title,
      customTitle: classic ? null : homeTitle,
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: IconButton(
            tooltip: '编辑首页',
            onPressed: store.initialized
                ? () => widget.editing.value = true
                : null,
            icon: const Icon(Icons.edit_outlined),
          ),
        ),
      ],
    );
    if (store.initialized) return homeContent(appBar);
    return DashboardSection(
      appBar: appBar,
      status: SchoolOperationStatus(store.foundation),
      child: ListView(
        controller: widget.controller,
        padding: classic
            ? const EdgeInsets.fromLTRB(16, 12, 16, 22)
            : EdgeInsets.fromLTRB(16, 4, 16, 24 + widget.bottomSpace),
        children: const [
          SizedBox(height: 380, child: DelayedLoading(child: WikiSkeleton())),
        ],
      ),
    );
  }
}
