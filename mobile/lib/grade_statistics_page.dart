import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'archive_motion.dart';
import 'balanced_text.dart';
import 'blog_surface.dart';
import 'distribution_ring.dart';
import 'expressive.dart';
import 'grade_course_summary.dart';
import 'grade_statistics.dart';
import 'responsive_layout.dart';
import 'wiki_motion.dart';
import 'wiki_style.dart';

String _credits(double value) =>
    value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
String _average(GradeAverage value) => value.value?.toStringAsFixed(3) ?? '—';

/// All terms from the same grade query. This route never starts a new query.
class GradeStatisticsPage extends StatelessWidget {
  GradeStatisticsPage(List<RecordData> courses, {super.key})
    : data = GradeStatistics(courses);

  final GradeStatistics data;

  void _explain(BuildContext context) {
    showWikiSheet<void>(
      context,
      (context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('统计说明', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              const BalancedText(
                '统计全部学期，按学分加权计算平均绩点和平均成绩。成绩只计入 0 到 100 的数字分数，绩点分布按课程门数计算。',
              ),
              const SizedBox(height: 12),
              const BalancedText(
                '同一课程编号采用绩点计算器默认选中的记录。补考和重修按补重学期归入图表。学分无效或为零的课程不参与统计。',
              ),
              if (data.firstYear case final year?) ...[
                const SizedBox(height: 12),
                BalancedText(
                  '年级从成绩记录中最早的 $year–${year + 1} 学年算起。点按色块或柱形可查看对应课程。',
                ),
              ],
              if (data.ambiguous > 0) ...[
                const SizedBox(height: 12),
                BalancedText(
                  '${data.ambiguous} 门课有多条记录，无法确定采用哪次成绩，已跳过。可在绩点计算中手动选择。',
                ),
              ],
              if (data.unknownTerm > 0) ...[
                const SizedBox(height: 12),
                BalancedText('${data.unknownTerm} 门课的学期无法识别，已计入总览和分布。'),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final classic = WikiStyle.classic(context);
    final tones = context.design.resolve(
      ColorZone.grades,
      colors,
      fill: classic ? colors.surface : colors.panel,
      fallbackAccent: classic ? colors.secondary : colors.primary,
    );
    final hero = context.design.resolve(
      ColorZone.grades,
      colors,
      fill: classic ? colors.surface : colors.primaryContainer,
      ink: classic ? colors.onSurface : colors.onPrimaryContainer,
      fallbackAccent: classic ? colors.secondary : colors.primary,
    );
    final panels = <Widget>[
      _Summary(data, hero),
      if (data.byPoint.isEmpty)
        BlogPanel(
          const BalancedText('暂无可统计的绩点。可在右上角查看统计说明。'),
          quiet: true,
          tones: tones,
        )
      else
        _Distribution(data, tones),
      if (data.semesters.isNotEmpty) ...[
        _PeriodChart(data, tones, yearly: false),
        _PeriodChart(data, tones, yearly: true),
      ],
    ];
    final split = WikiPageWidth.split(context) && panels.length == 4;
    return Scaffold(
      appBar: AppBar(
        title: const WikiPageTitle('图表统计'),
        actions: [
          IconButton(
            tooltip: '统计说明',
            icon: const Icon(Icons.info_outline_rounded),
            onPressed: () => _explain(context),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: WikiPageWidth(
          maxWidth: split ? WikiPageWidth.dashboard : WikiPageWidth.form,
          child: ContentReveal.sequence(
            split
                ? _TabletCharts(panels)
                : SingleChildScrollView(
                    padding: _chartInsets,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 14,
                      children: panels,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

const _chartInsets = EdgeInsets.fromLTRB(16, 8, 16, 24);

/// Measure each column first. WikiPanelPair then gives both the same height,
/// so either the legend or the plots can set the page's natural scroll extent.
class _TabletCharts extends StatelessWidget {
  const _TabletCharts(this.panels) : assert(panels.length == 4);
  final List<Widget> panels;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, viewport) {
      final minHeight =
          WikiPageWidth.tablet(context) && viewport.hasBoundedHeight
          ? math.max(0.0, viewport.maxHeight - _chartInsets.vertical)
          : 0.0;
      Widget column(Widget top, Widget bottom) => ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            top,
            Flexible(child: bottom),
          ],
        ),
      );
      return SingleChildScrollView(
        padding: _chartInsets,
        child: WikiPanelPair(
          gap: 20,
          first: column(panels[0], panels[1]),
          second: column(Flexible(child: panels[2]), panels[3]),
        ),
      );
    },
  );
}

class _Summary extends StatelessWidget {
  const _Summary(this.data, this.tones);
  final GradeStatistics data;
  final AreaColors tones;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget metric(String label, GradeAverage mean) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ArchiveText(
            label,
            style: text.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: tones.ink,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: ArchiveText(
              _average(mean),
              style: text.displaySmall?.copyWith(
                color: tones.emphasis,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
                letterSpacing: -.8,
              ),
            ),
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: ArchiveText(
              '${mean.count} 门 · ${_credits(mean.credits)} 学分',
              style: text.labelMedium?.copyWith(color: tones.ink),
            ),
          ),
        ],
      ),
    );
    return BlogPanel(
      tones: tones,
      padding: const EdgeInsets.all(20),
      LayoutBuilder(
        builder: (context, bounds) {
          // Scale as a pair so both baselines and number sizes remain identical.
          final em = MediaQuery.textScalerOf(context).scale(14);
          return FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: math.max(bounds.maxWidth, em * 20.2),
              child: Row(
                children: [
                  metric('平均学分绩点', data.gpa),
                  Container(
                    width: 1,
                    height: em * 4.5,
                    margin: EdgeInsets.symmetric(horizontal: em),
                    color: tones.ink.withValues(alpha: .16),
                  ),
                  metric('平均成绩', data.score),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

Future<void> _courses(
  BuildContext context,
  String header,
  List<RecordData> courses, {
  GradePeriod? period,
}) async {
  final average = gradeAverage(courses);
  await showWikiSheet<void>(context, (context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .72,
        ),
        child: ListView.separated(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          itemCount: courses.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: 20),
          itemBuilder: (context, i) {
            if (i == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      header,
                      style: text.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${courses.length} 门 · ${_credits(average.credits)} 学分',
                          style: text.bodyMedium,
                        ),
                      ),
                      if (period != null)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '平均绩点 ${_average(average)}',
                            style: text.bodyMedium,
                          ),
                        ),
                    ],
                  ),
                ],
              );
            }
            final row = courses[i - 1];
            return GradeCourseSummary(
              {...row, 'term': gradeAttemptTerm(row)},
              primary: GradeMetric.point,
              showTerm: period?.semester == null,
              showAttempt: true,
            );
          },
        ),
      ),
    );
  });
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.tones, this.child, {this.note});
  final String title;
  final AreaColors tones;
  final Widget child;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return BlogPanel(
      quiet: true,
      tones: tones,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: ArchiveText(
                    title,
                    style: text.titleMedium?.copyWith(
                      color: tones.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (note != null)
                ArchiveText(
                  note!,
                  style: text.labelMedium?.copyWith(color: tones.muted),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Flexible(child: child),
        ],
      ),
    );
  }
}

class _Distribution extends StatefulWidget {
  const _Distribution(this.data, this.tones);
  final GradeStatistics data;
  final AreaColors tones;

  @override
  State<_Distribution> createState() => _DistributionState();
}

class _DistributionState extends State<_Distribution> {
  int? _selected;

  Future<void> _select(int index) async {
    final group = widget.data.byPoint[index];
    setState(() => _selected = index);
    await _courses(context, '绩点 ${group.point}', group.courses);
    if (mounted) setState(() => _selected = null);
  }

  @override
  Widget build(BuildContext context) {
    final tones = widget.tones;
    final text = Theme.of(context).textTheme;
    final total = widget.data.gpa.count;
    final groups = widget.data.byPoint;
    final selected = _selected == null ? null : groups[_selected!];
    final slices = [
      for (final (i, group) in groups.indexed)
        (value: group.courses.length, color: distributionColor(tones, i)),
    ];
    Widget ring(double diameter) => DistributionRing(
      key: const ValueKey('grade-ring'),
      diameter: diameter,
      slices: slices,
      total: total,
      selection: _selected,
      onSelect: _select,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ArchiveText(
            '${selected?.courses.length ?? total} 门',
            style: text.headlineSmall?.copyWith(
              color: tones.ink,
              fontWeight: FontWeight.w800,
            ),
          ),
          ArchiveText(
            selected == null ? '计入绩点' : '绩点 ${selected.point}',
            style: text.labelMedium?.copyWith(color: tones.muted),
          ),
        ],
      ),
    );

    Widget legend(int i, double available) {
      final point = groups[i].point;
      final slice = slices[i];
      final percent = '${(100 * slice.value / total).toStringAsFixed(1)}%';
      return Semantics(
        button: true,
        label: '绩点 $point，${slice.value} 门，占 $percent',
        excludeSemantics: true,
        onTap: () => _select(i),
        child: InkWell(
          key: ValueKey('grade-point-$point'),
          borderRadius: BorderRadius.circular(context.design.corner(14)),
          onTap: () => _select(i),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Row(
                children: [
                  Icon(Icons.circle, size: 12, color: slice.color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '$point',
                        style: text.titleSmall?.copyWith(
                          color: tones.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  if (available >=
                      44 + MediaQuery.textScalerOf(context).scale(14) * 11.5)
                    Expanded(
                      child: Text(
                        '${slice.value} 门',
                        style: text.bodyMedium?.copyWith(color: tones.muted),
                      ),
                    ),
                  const SizedBox(width: 4),
                  Text(
                    percent,
                    style: text.bodyMedium?.copyWith(
                      color: tones.muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return _Section(
      '绩点分布',
      tones,
      note: '全部学期',
      LayoutBuilder(
        builder: (context, bounds) {
          final width = bounds.maxWidth;
          final em = MediaQuery.textScalerOf(context).scale(14);
          final minLegend = 38 + 6.1 * em;
          if (width >= 156 + minLegend && groups.length <= 7) {
            final diameter = math.min(
              bounds.hasBoundedHeight
                  ? math.min(284.0, bounds.maxHeight)
                  : 232.0,
              math.min(width * .52, width - minLegend - 12),
            );
            return Row(
              children: [
                ring(diameter),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (int i = 0; i < groups.length; i++)
                        legend(i, width - diameter - 12),
                    ],
                  ),
                ),
              ],
            );
          }
          final columns = (width / minLegend).floor().clamp(1, 3);
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ring(math.min(width, 192)),
              const SizedBox(height: 8),
              Wrap(
                children: [
                  for (int i = 0; i < groups.length; i++)
                    SizedBox(
                      width: width / columns,
                      child: legend(i, width / columns),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PeriodChart extends StatefulWidget {
  const _PeriodChart(this.data, this.tones, {required this.yearly});
  final GradeStatistics data;
  final AreaColors tones;
  final bool yearly;
  @override
  State<_PeriodChart> createState() => _PeriodChartState();
}

class _PeriodChartState extends State<_PeriodChart> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final tones = widget.tones;
    final periods = widget.yearly ? data.schoolYears : data.semesters;
    final values = data.semesters.map((p) => p.average.value!);
    // Keep both plots on one scale, including failed courses and a true zero.
    final high = math.max(4, values.reduce(math.max).ceil());
    final low = math.max(
      0,
      math.min(3, (values.reduce(math.min) - .1).floor()),
    );
    final text = Theme.of(context).textTheme;
    final em = MediaQuery.textScalerOf(context).scale(14);
    final head = em * 1.65;
    final space = em * 1.4;
    const labelGap = 9.0;
    final tick = text.labelSmall?.copyWith(color: tones.muted, height: 1);
    final radius = BorderRadius.vertical(
      top: Radius.circular(context.design.corner(8)),
    );

    Widget bar(int index, double width, double height) {
      final period = periods[index];
      final label = period.label(data.firstYear!);
      final number = _average(period.average);
      final color = distributionColor(tones, index);
      final fraction = (period.average.value! - low) / (high - low);
      void select() =>
          _courses(context, period.title, period.courses, period: period);
      return Semantics(
        label: '${period.title}，平均绩点 $number，${period.courses.length} 门',
        button: true,
        excludeSemantics: true,
        onTap: select,
        child: SizedBox(
          width: width,
          child: InkWell(
            key: ValueKey(
              'grade-period-${period.year}-${period.semester ?? 'year'}',
            ),
            onTap: select,
            borderRadius: BorderRadius.circular(context.design.corner(12)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: head + height,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      SizedBox(
                        height: head,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: ArchiveText(
                            number,
                            style: text.labelLarge?.copyWith(
                              color: tones.ink,
                              backgroundColor: tones.fill,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Container(
                        width: math.min(56, width * .54),
                        height: height * fraction,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: radius,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: labelGap),
                SizedBox(
                  height: space,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: ArchiveText(
                      label,
                      style: text.bodySmall?.copyWith(color: tones.muted),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final axisWidth = em * 1.9;
    return _Section(
      widget.yearly ? '学年绩点' : '学期绩点',
      tones,
      LayoutBuilder(
        builder: (context, bounds) {
          final width = bounds.maxWidth - axisWidth;
          final minColumn = math.max(62.0, 4.5 * em);
          final scrollable = periods.length * minColumn > width;
          final column = scrollable ? minColumn : width / periods.length;
          final scrollbarSpace = scrollable ? 12.0 : 0.0;
          final height = bounds.hasBoundedHeight
              ? math.max(
                  0.0,
                  bounds.maxHeight - head - space - labelGap - scrollbarSpace,
                )
              : 140.0;
          return Stack(
            children: [
              for (final ratio in [0.0, .5, 1.0])
                Positioned(
                  top: head + height * ratio - em / 2,
                  left: 0,
                  right: 0,
                  height: em,
                  child: Row(
                    children: [
                      SizedBox(
                        width: axisWidth,
                        child: Text(
                          _tick(high - (high - low) * ratio),
                          style: tick,
                        ),
                      ),
                      Expanded(
                        child: Container(
                          height: 1,
                          color: tones.ink.withValues(
                            alpha: ratio == 1 ? .22 : .09,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: EdgeInsets.only(left: axisWidth),
                child: Scrollbar(
                  controller: _scroll,
                  thumbVisibility: scrollable,
                  child: SingleChildScrollView(
                    controller: _scroll,
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.only(bottom: scrollbarSpace),
                    child: Row(
                      children: [
                        for (int i = 0; i < periods.length; i++)
                          bar(i, column, height),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _tick(double value) =>
      value.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
}
