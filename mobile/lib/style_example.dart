import 'exam_schedule.dart';
import 'countdown.dart';

import 'package:flutter/material.dart';

import 'academic.dart' show Lesson;
import 'balanced_text.dart';
import 'blog_surface.dart';
import 'campus_directory.dart';
import 'dock_editor.dart';
import 'expressive.dart';
import 'home_agenda.dart';
import 'home_layout.dart';
import 'home_tools.dart';
import 'navigation_catalog.dart';
import 'wiki_glass.dart';
import 'wiki_background.dart';
import 'wiki_style.dart';

/// Draft colors, brightness, motion and the example data stay inside this
/// subtree. Nothing here reads the academic store or opens a real route.
class StyleExample extends StatelessWidget {
  const StyleExample({
    super.key,
    required this.design,
    required this.theme,
    required this.layout,
    this.area,
    this.title,
    this.showLayout = false,
    this.overview = false,
  });
  final WikiDesign design;
  final ThemeData theme;
  final HomeLayout layout;
  final Object? area;
  final String? title;
  final bool showLayout, overview;

  Widget course(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final key = area ?? ColorZone.agenda;
    final single = key is String && key.startsWith('course:');
    final colors = design.resolve(
      key,
      c,
      parent: single ? ColorZone.lessons : null,
      fill: c.panel,
    );
    return Material(
      color: colors.fill,
      borderRadius: BorderRadius.circular(design.corner(22)),
      child: AreaContent(
        colors,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 8,
            vertical: design.spacing(3),
          ),
          child: TodayPeriodRow(
            lesson: Lesson({
              'name': single ? title : '数据结构',
              'teacher': '陈老师',
              'location': '教一楼 302',
            }),
            sections: '第 9–10 节',
            start: '18:40',
            end: '20:20',
            now: 18 * 60,
            accent: colors.accentChanged ? colors.emphasis : colors.accent,
            next: false,
          ),
        ),
      ),
    );
  }

  Widget campusSample(BuildContext context) {
    final card = CampusArticleCard(
      entry: (
        path: '/campus/accommodation',
        label: '住宿生活',
        icon: Icons.apartment_rounded,
      ),
      illustration: '🏠',
      description: design.showCampusDescriptions ? '宿舍信息、环境配置、缴费' : '',
    );
    return WikiStyle.classic(context)
        ? card
        : ExpressiveList(zone: ColorZone.campusCards, children: [card]);
  }

  Widget examSample({bool countdown = false}) {
    final sample = ScheduledExam.fromRow({
      'title': '大学英语',
      'fields': [
        {'name': '时间', 'value': '2026-12-27 09:00'},
        {'name': '场地', 'value': '教三楼 206'},
      ],
    });
    final now = DateTime.utc(2026, 12, 24, 1);
    if (countdown) return SchoolExamRow(sample, now: now);
    return BlogPanel(
      HomeExamRow(exam: sample, now: now),
      quiet: true,
      zone: ColorZone.exams,
    );
  }

  Widget content(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final key = area;
    final clock = layout.clock(classic: WikiStyle.classic(context));
    final visibleLayout = key == ColorZone.clock && clock == ClockFace.hidden
        ? layout.copyWith(face: ClockFace.flower)
        : layout;
    if (showLayout && !overview) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (design.showDate)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
              child: Text(
                '12月24日  星期四',
                style: text.labelLarge?.copyWith(color: c.primary),
              ),
            ),
          course(context),
          SizedBox(height: design.spacing(5)),
          campusSample(context),
        ],
      );
    }
    if (key == null || key == ColorZone.schedule || key == ColorZone.clock) {
      final card = IgnorePointer(
        child: ExcludeSemantics(
          child: ScheduleHeader(
            now: DateTime.utc(2026, 12, 24, 19, 53),
            week: 17,
            layout: visibleLayout,
            segments: [
              (start: 18 * 60 + 40, end: 20 * 60 + 20, color: c.primary),
            ],
            preview: true,
            onOpen: () {},
          ),
        ),
      );
      if (key != null) return card;
      final glass = WikiStyle.glass(context, GlassArea.dock);
      return LayoutBuilder(
        builder: (context, box) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (overview && design.showDate && !WikiStyle.classic(context))
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Text(
                  '12月24日  星期四',
                  style: text.labelLarge?.copyWith(color: c.primary),
                ),
              ),
            if (glass && box.hasBoundedHeight && !overview)
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(width: box.maxWidth, child: card),
                ),
              )
            else
              card,
            // Leave enough of the photo exposed to judge opacity next to
            // the cards. A live dock still needs its full touch target.
            if (design.background != null &&
                !MediaQuery.highContrastOf(context))
              SizedBox(
                height: box.hasBoundedHeight
                    ? (box.maxHeight - 176).clamp(0.0, 56.0)
                    : 56,
              ),
            if (overview) ...[
              SizedBox(height: design.spacing(6)),
              course(context),
              SizedBox(height: design.spacing(10)),
              examSample(),
              SizedBox(height: design.spacing(10)),
              campusSample(context),
            ],
            if (glass)
              const DockSample()
            else ...[
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(design.corner(22)),
                child: const DockSample(),
              ),
            ],
          ],
        ),
      );
    }
    if (key == ColorZone.dock ||
        design.dock.slots.any((s) => WikiDesign.dockZone(s) == key)) {
      return DockSample(focus: key);
    }
    if (key == ColorZone.agenda ||
        key == ColorZone.lessons ||
        key is String && key.startsWith('course:')) {
      return course(context);
    }
    if (key == ColorZone.exams || key == ColorZone.countdown) {
      return examSample(countdown: key == ColorZone.countdown);
    }
    for (final panel in WalletPanel.values) {
      if (panel.area != key) continue;
      final tones = panel.colors(
        design,
        c,
        WikiStyle.classic(context) ? c.surface : c.panel,
      );
      final (icon, sample) = switch (panel) {
        WalletPanel.balance => (
          Icons.account_balance_wallet_rounded,
          '86.50 元',
        ),
        WalletPanel.electricity => (Icons.bolt_rounded, '插座  25.99 元'),
        WalletPanel.report => (Icons.insights_rounded, '支出  ¥128.00'),
      };
      return BlogPanel(
        quiet: true,
        tones: tones,
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BalancedText(
                    panel.title,
                    style: text.titleMedium?.copyWith(color: tones.ink),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      sample,
                      style: text.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: tones.emphasis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(icon, color: tones.emphasis, size: 36),
          ],
        ),
      );
    }
    if (key == ColorZone.filters) return const _SampleFilters();
    if (key == ColorZone.campusCards) return campusSample(context);
    for (final group in homeTools.entries) {
      final panel = group.key == HomePanel.study
          ? ColorZone.study
          : ColorZone.life;
      final shown = panel == key
          ? group.value.take(2)
          : group.value.where((e) => WikiDesign.tool(e.path) == key);
      if (shown.isEmpty) continue;
      return IgnorePointer(
        child: HomeToolGroup(
          group: group.key,
          open: (_, _) {},
          mark: (entry) => WikiPageMark(entry.path, entry.icon),
          layout: layout.copyWith(
            hiddenTools: {
              for (final e in group.value)
                if (!shown.contains(e)) e.path,
            },
            columns: {group.key: shown.length},
          ),
        ),
      );
    }
    const headings = {
      ColorZone.appBar: '武科大 Wiki',
      ColorZone.homeBar: '首页',
      ColorZone.weekBar: '课表',
      ColorZone.campusBar: '校园',
      ColorZone.profileBar: '个人',
    };
    final bar = headings[key];
    final colors = design.resolve(
      key,
      c,
      parent: bar == null ? null : ColorZone.appBar,
      fill: bar == null ? c.panel : theme.scaffoldBackgroundColor,
    );
    if (bar != null) {
      return Material(
        color: colors.fill,
        child: ListTile(
          leading: const Icon(Icons.arrow_back_rounded),
          title: Text(bar, style: text.titleLarge?.copyWith(color: colors.ink)),
          iconColor: colors.accentChanged ? colors.emphasis : colors.ink,
          trailing: const Icon(Icons.more_vert_rounded),
        ),
      );
    }
    final (icon, label, detail) = switch (key) {
      ColorZone.account => (Icons.person_outline_rounded, '校园账号', '教务已连接'),
      ColorZone.grades => (Icons.bar_chart_rounded, '高等数学', '4 学分 · 90 分'),
      ColorZone.gpa => (Icons.calculate_outlined, '平均绩点', '3.80'),
      _ => (Icons.tune_rounded, title ?? '设置', ''),
    };
    return Material(
      color: colors.fill,
      borderRadius: BorderRadius.circular(design.corner(22)),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: colors.tint,
          foregroundColor: colors.onTint,
          child: Icon(icon),
        ),
        title: Text(label),
        subtitle: detail.isEmpty ? null : BalancedText(detail),
        trailing: const Icon(Icons.chevron_right_rounded),
        iconColor: colors.muted,
        textColor: colors.ink,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final liveDock =
        (!showLayout || overview) &&
        WikiStyle.glass(context) &&
        !design.transitions.disabledGlass.contains(GlassArea.dock) &&
        (area == null ||
            area == ColorZone.dock ||
            design.dock.slots.any((slot) => WikiDesign.dockZone(slot) == area));
    return WikiStyle(
      look: WikiStyle.of(context),
      design: design,
      child: Theme(
        data: theme,
        child: MediaQuery(
          data: media.copyWith(
            padding: EdgeInsets.zero,
            textScaler: TextScaler.noScaling,
            disableAnimations:
                media.disableAnimations || design.motion == MotionChoice.off,
          ),
          child: HeroMode(
            enabled: false,
            child: Material(
              color: theme.scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(24),
              clipBehavior: liveDock ? Clip.none : Clip.antiAlias,
              child: WikiBackgroundSurface(
                radius: BorderRadius.circular(24),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: LayoutBuilder(
                    builder: (context, bounds) {
                      // Keep a phone-width canvas even inside narrow pickers.
                      // A live lens must use the same logical dimensions as its
                      // hit region and its backdrop. Scale the clock only.
                      if (liveDock || bounds.maxWidth >= 348)
                        return content(context);
                      return FittedBox(
                        fit: BoxFit.scaleDown,
                        child: SizedBox(width: 348, child: content(context)),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SampleFilters extends StatefulWidget {
  const _SampleFilters();
  @override
  State<_SampleFilters> createState() => _SampleFiltersState();
}

class _SampleFiltersState extends State<_SampleFilters> {
  int selected = 0;
  @override
  Widget build(BuildContext context) {
    const labels = ['指南', '学习', '生活', '关于'];
    void choose(int i) => setState(() => selected = i);
    if (WikiStyle.glass(context, GlassArea.filters))
      return WikiGlassSegments(
        labels: labels,
        selected: selected,
        onSelected: choose,
      );
    final c = Theme.of(context).colorScheme;
    final colors = context.design.resolve(
      ColorZone.filters,
      c,
      fill: c.surfaceContainerHigh,
    );
    return Material(
      color: colors.fill,
      borderRadius: BorderRadius.circular(22),
      child: Row(
        children: [
          for (final (i, label) in labels.indexed)
            Expanded(
              child: TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: selected == i ? colors.accent : null,
                  foregroundColor: selected == i ? colors.onAccent : colors.ink,
                ),
                onPressed: () => choose(i),
                child: Text(label),
              ),
            ),
        ],
      ),
    );
  }
}
