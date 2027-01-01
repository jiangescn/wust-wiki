import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:prism_ui/line_chart.dart' as prism;

import '../archive_motion.dart';
import '../balanced_text.dart';
import '../blog_surface.dart';
import '../distribution_ring.dart';
import '../wiki_motion.dart';
import '../wiki_style.dart';
import 'card_components.dart';
import 'report.dart';
import 'transactions.dart';

Duration _chartDuration(BuildContext context) => WikiMotion.reduced(context)
    ? Duration.zero
    : context.design.transitions.duration(const Duration(milliseconds: 280));

class ReportTrendChart extends StatefulWidget {
  const ReportTrendChart({
    required this.side,
    required this.range,
    required this.tones,
    required this.hidden,
  });
  final ReportSide side;
  final ReportRange range;
  final AreaColors tones;
  final bool hidden;
  @override
  State<ReportTrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<ReportTrendChart> {
  late List<ReportPoint> _points;
  late int _current;
  late int _top;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  @override
  void didUpdateWidget(ReportTrendChart old) {
    super.didUpdateWidget(old);
    if (old.side != widget.side || old.range != widget.range) _reset();
  }

  void _reset() {
    _points = widget.side.trend(widget.range);
    _current = _points.length - 1;
    final peak = _points.map((e) => e.fen).reduce(math.max);
    final unit = peak < 100
        ? 1
        : peak < 1000
        ? 25
        : 100;
    _top = (peak / (unit * 4)).ceil() * unit * 4;
  }

  void _move(int i) {
    if (i != _current && i >= 0 && i < _points.length)
      setState(() => _current = i);
  }

  String _tick(int index) {
    final amount = _top * index ~/ 4;
    if (amount >= 1000000) return '${(amount / 1000000).toStringAsFixed(1)}万';
    return amount % 100 == 0 ? '${amount ~/ 100}' : reportAmount(amount);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final tones = widget.tones;
    final color = tones.emphasis;
    final em = MediaQuery.textScalerOf(context).scale(11);
    final point = _points[_current], last = _points.length - 1;
    final fraction = last == 0 ? .5 : _current / last;
    final amount = widget.hidden ? '••••' : reportAmount(point.fen);
    final tickStyle = text.labelSmall?.copyWith(color: tones.muted);
    String describe(int index) {
      final item = _points[index];
      return widget.hidden
          ? '${item.label} 金额已隐藏'
          : '${item.label} ${reportAmount(item.fen)} 元';
    }

    return Semantics(
      label: '收支趋势',
      value: describe(_current),
      excludeSemantics: true,
      increasedValue: _current < last ? describe(_current + 1) : null,
      decreasedValue: _current > 0 ? describe(_current - 1) : null,
      onIncrease: _current < last ? () => _move(_current + 1) : null,
      onDecrease: _current > 0 ? () => _move(_current - 1) : null,
      child: LayoutBuilder(
        builder: (context, bounds) {
          final height = math.max(136.0, em * 6.5);
          final axis = widget.hidden
              ? 0.0
              : math.min(bounds.maxWidth * .24, em * 3.4);
          final width = bounds.maxWidth - axis - 8;
          final bubble = math.min(
            bounds.maxWidth,
            math.max(96.0, em * (point.label.length > 6 ? 7 : 5.8)),
          );
          final left = (axis + width * fraction - bubble / 2).clamp(
            0.0,
            bounds.maxWidth - bubble,
          );
          void select(double x) =>
              _move((x.clamp(0.0, width) / width * last).round());
          final wideTicks = _points.first.label.contains(RegExp(r'^\d{4}/'));
          final labels = (width / (em * (wideTicks ? 5.2 : 3.8))).floor().clamp(
            2,
            6,
          );
          final indices = {
            for (int i = 0; i < labels; i++) (last * i / (labels - 1)).round(),
          };
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.only(left: left),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: bubble,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(
                        context.design.corner(16),
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${point.label}  ¥$amount',
                        key: const ValueKey('report-point'),
                        maxLines: 1,
                        style: text.labelLarge?.copyWith(
                          color: readableInk(color, tones.fill),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: height,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!widget.hidden)
                      SizedBox(
                        width: axis,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              for (int i = 4; i >= 0; i -= em >= 17 ? 2 : 1)
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(_tick(i), style: tickStyle),
                                ),
                            ],
                          ),
                        ),
                      ),
                    GestureDetector(
                      key: const ValueKey('report-trend'),
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (e) => select(e.localPosition.dx),
                      onHorizontalDragStart: (e) => select(e.localPosition.dx),
                      onHorizontalDragUpdate: (e) => select(e.localPosition.dx),
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: em * .65),
                        child: RepaintBoundary(
                          child: CustomPaint(
                            size: Size(width, height),
                            painter: _LinePainter(
                              _points,
                              _top,
                              _current,
                              color,
                              tones.muted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: EdgeInsets.only(left: axis),
                child: Row(
                  mainAxisAlignment: last == 0
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.spaceBetween,
                  children: [
                    for (final index in indices)
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _points[index].label.split('–').first,
                            style: tickStyle,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter(
    this.points,
    this.top,
    this.current,
    this.color,
    this.muted,
  );
  final List<ReportPoint> points;
  final int top, current;
  final Color color, muted;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final grid = Paint()..color = muted.withValues(alpha: .16);
    for (int i = 0; i <= 4; i++) {
      canvas.drawLine(Offset(0, h * i / 4), Offset(w, h * i / 4), grid);
    }
    final samples = [
      for (int i = 0; i < points.length; i++)
        Offset(
          points.length == 1 ? w / 2 : w * i / (points.length - 1),
          h * (1 - points[i].fen / top),
        ),
    ];
    if (samples.length > 1) {
      // Use Prism's interpolator directly. The streaming chart smooths incoming
      // samples, but bill amounts must pass through their exact daily totals.
      final stroke = prism.monotonePath(samples);
      final area = Path.from(stroke)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(area, Paint()..color = color.withValues(alpha: .09));
      canvas.drawPath(stroke, prism.chartStroke(color, 2.5));
    }
    final dot = samples[current];
    final guide = prism.chartStroke(color.withValues(alpha: .72), 1.4);
    for (double y = -6; y < h; y += 6) {
      canvas.drawLine(Offset(dot.dx, y), Offset(dot.dx, y + 2.5), guide);
    }
    canvas.drawCircle(dot, 9, Paint()..color = color.withValues(alpha: .2));
    canvas.drawCircle(dot, 4.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      points != old.points ||
      current != old.current ||
      color != old.color ||
      muted != old.muted;
}

class ReportSlice {
  const ReportSlice(this.name, this.fen, this.color, [this.members]);
  final String name;
  final int fen;
  final Color color;
  final Set<String>? members;
  bool contains(String group) => members?.contains(group) ?? (name == group);
}

List<ReportSlice> reportSlices(List<ReportGroup> groups, AreaColors tones) {
  Color color(int i) => distributionColor(tones, i);

  final grouped = groups.length > 6;
  final rest = groups.skip(5);
  return [
    for (int i = 0; i < (grouped ? 5 : groups.length); i++)
      ReportSlice(groups[i].name, groups[i].fen, color(i)),
    if (grouped)
      ReportSlice(
        '其余 ${rest.length} 项',
        rest.fold<int>(0, (sum, e) => sum + e.fen),
        color(5),
        rest.map((e) => e.name).toSet(),
      ),
  ];
}

class ReportBreakdown extends StatelessWidget {
  const ReportBreakdown({
    required this.slices,
    required this.total,
    required this.tones,
    required this.hidden,
    required this.selection,
    required this.onSelect,
  });
  final List<ReportSlice> slices;
  final int total;
  final AreaColors tones;
  final bool hidden;
  final int? selection;
  final ValueChanged<int> onSelect;

  Widget _ring(BuildContext context, double diameter) {
    final selected = selection == null ? null : slices[selection!];
    final text = Theme.of(context).textTheme;
    return DistributionRing(
      key: const ValueKey('report-ring'),
      diameter: diameter,
      slices: [for (final s in slices) (value: s.fen, color: s.color)],
      total: total,
      selection: selection,
      onSelect: onSelect,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: ArchiveLabel(
              child: Text(
                hidden ? '••••' : reportAmount(selected?.fen ?? total),
                key: const ValueKey('report-ring-amount'),
                style: text.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: tones.ink,
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: ArchiveText(
              selected == null
                  ? '合计'
                  : '${(selected.fen / total * 100).toStringAsFixed(1)}%',
              style: text.labelMedium?.copyWith(color: tones.muted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _legend(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        for (int i = 0; i < slices.length; i++)
          Semantics(
            button: true,
            selected: selection == i,
            child: Material(
              color: selection == i ? tones.tint : Colors.transparent,
              animationDuration: _chartDuration(context),
              borderRadius: BorderRadius.circular(context.design.corner(14)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onSelect(i),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          selection == i
                              ? Icons.check_circle_rounded
                              : Icons.circle,
                          size: selection == i ? 16 : 12,
                          color: slices[i].color,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: BalancedText(
                            slices[i].name,
                            style: text.bodyMedium?.copyWith(
                              color: selection == i ? tones.onTint : tones.ink,
                              fontWeight: selection == i
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ArchiveText(
                          '${(slices[i].fen / total * 100).toStringAsFixed(1)}%',
                          style: text.labelLarge?.copyWith(
                            color: selection == i ? tones.onTint : tones.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final em = MediaQuery.textScalerOf(context).scale(14);
      final inline = bounds.maxWidth >= 160 + em * 12;
      final diameter = inline
          ? math.min(196.0, bounds.maxWidth * .44)
          : math.min(204.0, bounds.maxWidth);
      if (inline) {
        return Row(
          children: [
            _ring(context, diameter),
            const SizedBox(width: 12),
            Expanded(child: _legend(context)),
          ],
        );
      }
      return Column(
        children: [
          _ring(context, diameter),
          const SizedBox(height: 8),
          _legend(context),
        ],
      );
    },
  );
}

class ReportComparison extends StatefulWidget {
  const ReportComparison({
    super.key,
    required this.range,
    required this.book,
    required this.tones,
    required this.income,
    required this.hidden,
    required this.auto,
    required this.busy,
    required this.error,
    required this.onLoad,
    required this.onRange,
  });
  final ReportRange range;
  final ReportBook book;
  final AreaColors tones;
  final bool income, hidden, auto, busy;
  final String? error;
  final VoidCallback onLoad;
  final ValueChanged<ReportRange> onRange;

  @override
  State<ReportComparison> createState() => _ComparisonState();
}

class _ComparisonState extends State<ReportComparison> {
  bool _scheduled = false;

  @override
  Widget build(BuildContext context) {
    final range = widget.range;
    final text = Theme.of(context).textTheme;
    final tones = widget.tones;
    final suffix = widget.income ? '收入' : '支出';
    final period = switch (range.period) {
      ReportPeriod.month => '月',
      ReportPeriod.week => '周',
      ReportPeriod.year => '年',
      ReportPeriod.custom => '分期',
    };
    final today = DateTime.now();
    final periods = [
      for (int i = -4; i < 0; i++)
        if (range.shifted(i, today) case final previous?) previous,
      range,
    ];
    final amounts = [
      for (final p in periods) widget.book[p]?.side(widget.income).total,
    ];
    final missing = amounts.contains(null);
    final maximum = amounts.whereType<int>().fold<int>(1, math.max);
    // This is a lazy list child. Avoid prefetching several years of history or
    // touching the transport when the user never scrolls near the comparison.
    if (missing &&
        widget.auto &&
        !_scheduled &&
        !widget.busy &&
        widget.error == null) {
      _scheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.busy && widget.error == null) widget.onLoad();
      });
    }
    return BlogPanel(
      quiet: true,
      tones: tones,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BalancedText(
            '${period}${suffix}对比',
            style: text.titleMedium?.copyWith(
              color: tones.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 20),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 164),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (int i = 0; i < periods.length; i++)
                  Expanded(
                    child: _bar(
                      context,
                      periods[i],
                      amounts[i],
                      maximum,
                      i == periods.length - 1,
                    ),
                  ),
              ],
            ),
          ),
          if (widget.error case final error?)
            CardWarning(error, onRetry: widget.busy ? null : widget.onLoad)
          // Auto comparisons fill the existing dashes in place. Never add a
          // transient button or loader between the chart and the ranking.
          else if (missing && !widget.auto)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: TextButton.icon(
                onPressed: widget.busy ? null : widget.onLoad,
                icon: const Icon(Icons.bar_chart_rounded),
                label: const Text('加载对比'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _bar(
    BuildContext context,
    ReportRange range,
    int? fen,
    int maximum,
    bool current,
  ) {
    final tones = widget.tones;
    final text = Theme.of(context).textTheme;
    final color = current ? tones.emphasis : tones.muted;
    final label = fen == null
        ? '—'
        : widget.hidden
        ? '••••'
        : reportAmount(fen);
    final fill = current
        ? tones.emphasis
        : Color.alphaBlend(tones.emphasis.withValues(alpha: .40), tones.fill);
    final short = range.shortLabel;
    final tap = current ? null : () => widget.onRange(range);
    return Semantics(
      button: !current,
      selected: current,
      onTap: tap,
      excludeSemantics: true,
      label: range.label,
      value: fen == null
          ? '未加载'
          : widget.hidden
          ? '金额已隐藏'
          : '$label 元',
      child: Tooltip(
        message: range.label,
        child: InkWell(
          key: ValueKey('report-bar-${cardDate(range.start)}'),
          onTap: tap,
          borderRadius: BorderRadius.circular(10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: ArchiveText(
                    label,
                    style: text.labelMedium?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              AnimatedContainer(
                height: fen == null || fen == 0
                    ? 0
                    : math.max(3, 110 * fen / maximum),
                width: 26,
                duration: _chartDuration(context),
                curve: WikiMotion.ease,
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(context.design.corner(7)),
                  ),
                ),
              ),
              Container(height: 1, color: tones.muted.withValues(alpha: .35)),
              const SizedBox(height: 7),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: ArchiveText(
                  short,
                  style: text.labelMedium?.copyWith(
                    fontWeight: current ? FontWeight.w700 : FontWeight.w500,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(height: 6),
            ],
          ),
        ),
      ),
    );
  }
}
