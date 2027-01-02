import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../balanced_text.dart';
import '../blog_surface.dart';
import '../delayed_loading.dart';
import '../dashboard_edit.dart';
import '../responsive_layout.dart';
import '../wiki_style.dart';
import 'card_components.dart';
import 'report.dart';
import 'report_charts.dart';

/// Keep the trend header the same height. Fast reads never replace its count
/// with a spinner. A long query names the target without relabelling old data.
class _ReportStatus extends StatelessWidget {
  const _ReportStatus({
    required this.pending,
    required this.range,
    required this.idle,
    required this.style,
  });
  final bool pending;
  final ReportRange range;
  final String idle;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final count = ArchiveText(idle, style: style);
    if (!pending) return count;
    return DelayedLoading(
      key: ValueKey((range.period, range.dates)),
      delay: const Duration(milliseconds: 900),
      placeholder: count,
      child: Semantics(
        liveRegion: true,
        child: Text('正在读取${range.label}', style: style),
      ),
    );
  }
}

class ReportBoard extends StatefulWidget {
  const ReportBoard({
    this.preview = false,
    this.inlineReport = false,
    this.focus,
    this.initialView = (false, false),
    this.onViewChanged,
    this.layout,
    this.balance,
    this.meter,
    required this.range,
    required this.reports,
    required this.tones,
    required this.hidden,
    required this.busy,
    required this.stage,
    required this.error,
    required this.compareError,
    required this.onRange,
    required this.onPick,
    required this.onRefresh,
    required this.onCompare,
  });

  final bool preview, inlineReport;
  final WalletField? focus;
  final (bool, bool) initialView;
  final ValueChanged<(bool, bool)>? onViewChanged;
  final WalletLayout? layout;
  final Widget? balance;
  final Widget Function({required bool wide})? meter;
  final ReportRange range;
  final ReportBook reports;
  final AreaColors tones;
  final bool hidden, busy;
  final String stage;
  final String? error, compareError;
  final ValueChanged<ReportRange> onRange;
  final VoidCallback onPick, onRefresh, onCompare;

  @override
  State<ReportBoard> createState() => _ReportBoardState();
}

class _ReportBoardState extends State<ReportBoard> {
  late bool _income = widget.initialView.$1, _merchants = widget.initialView.$2;
  int? _selection;
  int _limit = 5;
  final _scroll = ScrollController(keepScrollOffset: false);
  // The requested period can still be in flight. The date above the figures
  // always belongs to the displayed snapshot, including while paging.
  late ReportRange _range = widget.range;
  late SpendingReport? _snapshot = widget.reports[_range];
  String get _direction => _income ? '收入' : '支出';
  bool get _waiting =>
      (_range.period, _range.dates) !=
      (widget.range.period, widget.range.dates);
  String _money(int fen) => widget.hidden ? '••••' : reportAmount(fen);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(ReportBoard old) {
    super.didUpdateWidget(old);
    final next = widget.reports[widget.range];
    final keep =
        next == null &&
        widget.busy &&
        widget.error == null &&
        _snapshot != null &&
        identical(widget.reports[_range], _snapshot);
    if (old.layout?.includes(WalletField.composition) == true &&
        widget.layout?.includes(WalletField.composition) == false) {
      _resetSelection();
    }
    if (keep) return;
    if (_waiting || _snapshot != next) {
      _resetSelection();
      _range = widget.range;
      _snapshot = next;
    }
  }

  void _resetSelection() {
    _selection = null;
    _limit = 5;
  }

  void _period(int index) {
    final period = ReportPeriod.values[index];
    if (period == ReportPeriod.custom) return widget.onPick();
    final now = DateTime.now();
    final at = widget.range.period == period ? now : widget.range.end;
    widget.onRange(ReportRange.at(period, at, now));
  }

  Widget _filters(BuildContext context, double width) {
    final now = DateTime.now();
    // Repeated arrows advance from the last tap, not from the last response.
    final prev = widget.range.shifted(-1, now),
        next = widget.range.shifted(1, now);
    final em = MediaQuery.textScalerOf(context).scale(14);
    final stepper = Row(
      children: [
        IconButton(
          tooltip: '上一期',
          onPressed: prev == null ? null : () => widget.onRange(prev),
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Expanded(
          child: TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 2),
            ),
            onPressed: widget.onPick,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _range.label,
                maxLines: 1,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: '下一期',
          onPressed: next == null ? null : () => widget.onRange(next),
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
    final direction = CardSegments(
      labels: const ['支出', '收入'],
      selected: _income ? 1 : 0,
      onChanged: (i) {
        if (_income == (i == 1)) return;
        setState(() {
          _income = i == 1;
          widget.onViewChanged?.call((_income, _merchants));
          _resetSelection();
        });
      },
    );
    final periods = CardSegments(
      labels: [for (final p in ReportPeriod.values) p.label],
      selected: widget.range.period.index,
      onChanged: _period,
    );
    final switchWidth = math.max(136.0, em * 5 + 58);
    // Reserve the same date width for every period so switching between a
    // month and a longer week label cannot push the charts down by one row.
    final inline = width >= switchWidth + 96 + em * 10;
    final selector = inline
        ? Row(
            children: [
              Expanded(child: stepper),
              const SizedBox(width: 6),
              SizedBox(width: switchWidth, child: direction),
            ],
          )
        : Column(children: [stepper, direction]);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: width >= 800 && inline && em <= 18
          ? Row(
              children: [
                Expanded(child: periods),
                const SizedBox(width: 20),
                SizedBox(width: width * .52, child: selector),
              ],
            )
          : Column(children: [periods, const SizedBox(height: 4), selector]),
    );
  }

  Widget _heading(BuildContext context, String title) => BalancedText(
    title,
    style: Theme.of(context).textTheme.titleMedium
        ?.copyWith(fontWeight: FontWeight.w700),
  );

  bool _shows(WalletField field) => widget.layout?.includes(field) ?? true;

  Widget _trend(ReportSide side) {
    final tones = widget.tones;
    final count = side.entries.length;
    return BlogPanel(
      tones: tones,
      quiet: true,
      Builder(
        builder: (context) {
          final text = Theme.of(context).textTheme;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Flexible(
                    child: _heading(
                      context,
                      _shows(WalletField.trend)
                          ? '${_direction}趋势'
                          : '${_direction}合计',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: _ReportStatus(
                        pending: _waiting,
                        range: widget.range,
                        idle: '$count 笔',
                        style: text.labelLarge?.copyWith(color: tones.muted),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: ArchiveLabel(
                  child: Text(
                    '¥${_money(side.total)}',
                    key: const ValueKey('report-total'),
                    style: text.displaySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: tones.emphasis,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Wrap(
                spacing: 14,
                runSpacing: 2,
                children: [
                  ArchiveText(
                    '日均 ¥${_money((side.total + _range.days ~/ 2) ~/ _range.days)}',
                    style: text.bodySmall?.copyWith(color: tones.muted),
                  ),
                  ArchiveText(
                    '共 ${_range.days} 天',
                    style: text.bodySmall?.copyWith(color: tones.muted),
                  ),
                ],
              ),
              if (count == 0 || _shows(WalletField.trend)) ...[
                const SizedBox(height: 10),
                if (count == 0)
                  EmptyCardRecords('这段时间暂无${_direction}记录。')
                else
                  ReportTrendChart(
                    side: side,
                    range: _range,
                    tones: tones,
                    hidden: widget.hidden,
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _composition(ReportSide side, List<ReportSlice> slices) {
    final tabs = CardSegments(
      labels: const ['类型', '商户'],
      selected: _merchants ? 1 : 0,
      onChanged: (i) => setState(() {
        _merchants = i == 1;
        widget.onViewChanged?.call((_income, _merchants));
        _resetSelection();
      }),
    );
    return BlogPanel(
      tones: widget.tones,
      quiet: true,
      Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, bounds) {
                final title = _heading(context, '${_direction}构成');
                final em = MediaQuery.textScalerOf(context).scale(14);
                final width = math.max(136.0, em * 5 + 58);
                return bounds.maxWidth >= width + em * 6
                    ? Row(
                        children: [
                          Expanded(child: title),
                          SizedBox(width: width, child: tabs),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [title, const SizedBox(height: 6), tabs],
                      );
              },
            ),
            const SizedBox(height: 12),
            ReportBreakdown(
              slices: slices,
              total: side.total,
              tones: widget.tones,
              hidden: widget.hidden,
              selection: _selection,
              onSelect: (i) => setState(() {
                _selection = i == _selection ? null : i;
                _limit = 5;
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ranking(ReportSide side, List<ReportSlice> slices) {
    final selected = _selection == null ? null : slices[_selection!];
    final entries = selected == null
        ? side.entries
        : side.entries
              .where((e) => selected.contains(e.group(_merchants)))
              .toList();
    return BlogPanel(
      quiet: true,
      zone: widget.layout == null ? ColorZone.lists : null,
      tones: widget.layout == null ? null : widget.tones,
      Builder(
        builder: (context) {
          final colors = Theme.of(context).colorScheme;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _heading(context, '单笔${_direction}排行'),
              if (selected != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: InputChip(
                    label: ArchiveText(
                      selected.name,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                    deleteButtonTooltipMessage: '清除筛选',
                    onDeleted: () => setState(_resetSelection),
                  ),
                ),
              const SizedBox(height: 6),
              for (int i = 0; i < math.min(entries.length, _limit); i++)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(
                        top: context.design.spacing(9),
                        right: 10,
                      ),
                      child: ArchiveText(
                        '${i + 1}'.padLeft(2, '0'),
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: i < 3
                              ? colors.primary
                              : colors.onSurfaceVariant,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Expanded(
                      child: CardPair(
                        entries[i].title,
                        "${_income ? '+' : '−'}¥${_money(entries[i].fen)}",
                        subtitle: [
                          if (entries[i].title != entries[i].type)
                            entries[i].type,
                          entries[i].timestamp,
                        ].join(' · '),
                      ),
                    ),
                  ],
                ),
              if (entries.length > 5)
                TextButton.icon(
                  icon: Icon(
                    _limit < entries.length
                        ? Icons.expand_more_rounded
                        : Icons.expand_less_rounded,
                  ),
                  onPressed: () => setState(
                    () => _limit = _limit < entries.length ? _limit + 10 : 5,
                  ),
                  label: Text(_limit < entries.length ? '查看更多' : '收起排行'),
                ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gap = context.design.spacing(12);
    final em = MediaQuery.textScalerOf(context).scale(14);
    final layout = widget.layout;
    final report = layout?.shows(WalletPanel.report) ?? true;
    final outer = ArchiveMotionScope.maybeOf(context);
    final side = report ? _snapshot?.side(_income) : null;
    final slices = side == null || !_shows(WalletField.composition)
        ? <ReportSlice>[]
        : reportSlices(_merchants ? side.merchants : side.types, widget.tones);
    return LayoutBuilder(
      builder: (context, bounds) {
        final width = bounds.maxWidth - (widget.inlineReport ? 0 : 32);
        final fixed = layout == null && bounds.maxHeight >= 520 && em <= 21;
        final wide = width >= math.max(730, 46 * em);
        final tablet = WikiPageWidth.tablet(context);
        final labelWidth = 8 * em + 24;
        final inlineFilters =
            !widget.inlineReport &&
            tablet &&
            layout != null &&
            em <= 18 &&
            width >= labelWidth + 800;
        final filters = report
            ? _filters(context, inlineFilters ? width - labelWidth : width)
            : const SizedBox.shrink();
        final blocks = <Widget>[];
        void pair(Widget first, Widget? second) {
          if (second == null || !wide) {
            blocks.add(first);
            if (second != null) blocks.add(second);
          } else {
            blocks.add(
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: first),
                  SizedBox(width: gap),
                  Expanded(child: second),
                ],
              ),
            );
          }
        }

        var firstData = 0, endData = 0;
        void addReport() {
          if (layout != null && !widget.inlineReport) {
            final label = Padding(
              padding: EdgeInsetsDirectional.only(
                start: 4,
                top: inlineFilters || blocks.isEmpty
                    ? 0
                    : context.design.spacing(8),
              ),
              child: BalancedText(
                WalletPanel.report.title,
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            );
            blocks.add(
              inlineFilters
                  ? Row(
                      key: const ValueKey('wallet-report-toolbar'),
                      children: [
                        SizedBox(width: labelWidth, child: label),
                        Expanded(child: filters),
                      ],
                    )
                  : label,
            );
          }
          if (widget.inlineReport) {
            final closing = ReverseAnimation(
              DashboardMorph.progressOf(context),
            );
            blocks.add(
              SizeTransition(
                sizeFactor: closing,
                child: FadeTransition(opacity: closing, child: filters),
              ),
            );
          } else if (!fixed && !inlineFilters) {
            blocks.add(filters);
          }
          firstData = blocks.length;
          if (widget.error case final error?) {
            blocks.add(
              CardWarning(
                side == null ? error : '刷新失败，保留上次结果。$error',
                onRetry: widget.busy ? null : widget.onRefresh,
              ),
            );
          }
          if (side == null && widget.busy) {
            // Keep room below the selector while an uncached period loads.
            // A collapsed list would clamp the wallet's scroll offset to zero.
            blocks.add(
              ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: layout == null || widget.inlineReport
                      ? 0
                      : bounds.maxHeight,
                ),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: DelayedLoading(
                    key: ValueKey((widget.range.period, widget.range.dates)),
                    delay: const Duration(milliseconds: 900),
                    child: Text(widget.stage, textAlign: TextAlign.center),
                  ),
                ),
              ),
            );
          }
          if (side != null) {
            final chartsByField = <WalletField, Widget>{
              WalletField.trend: _trend(side),
              if (side.total != 0 && _shows(WalletField.composition))
                WalletField.composition: _composition(side, slices),
              if (_shows(WalletField.comparison))
                WalletField.comparison: ReportComparison(
                  key: ValueKey((_range.period, _range.dates)),
                  range: _range,
                  book: widget.reports,
                  tones: widget.tones,
                  income: _income,
                  hidden: widget.hidden,
                  busy: widget.busy,
                  error: widget.compareError,
                  auto:
                      !widget.preview &&
                      widget.error == null &&
                      _range.days <= 31 &&
                      _range.period != ReportPeriod.year,
                  onLoad: widget.onCompare,
                  onRange: widget.onRange,
                ),
              if (side.total != 0 && _shows(WalletField.ranking))
                WalletField.ranking: _ranking(side, slices),
            };
            // Use the actual chart the user just enabled. Keeping one chart
            // in the drag target also makes the whole report movable.
            if (widget.inlineReport) {
              blocks.add(
                chartsByField[widget.focus] ?? chartsByField.values.first,
              );
              return;
            }
            final charts = chartsByField.values.toList();
            for (var i = 0; i < charts.length; i += 2) {
              pair(charts[i], i + 1 < charts.length ? charts[i + 1] : null);
            }
          }
          endData = blocks.length;
        }

        if (widget.inlineReport) {
          addReport();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, block) in blocks.indexed) ...[
                if (index > 0) SizedBox(height: gap),
                block,
              ],
            ],
          );
        }
        // Keep one lazy scroll view. Only adjacent balance and electricity
        // panels share a row, in the same order as the editor.
        final panels = layout?.visible ?? const [WalletPanel.report];
        Widget summary(WalletPanel panel, bool paired) =>
            panel == WalletPanel.balance
            ? widget.balance!
            : widget.meter!(wide: paired);
        for (var i = 0; i < panels.length; i++) {
          final current = panels[i];
          if (current == WalletPanel.report) {
            addReport();
          } else if (wide &&
              i + 1 < panels.length &&
              panels[i + 1] != WalletPanel.report) {
            final next = panels[++i];
            blocks.add(
              tablet
                  ? WikiPanelPair(
                      key: const ValueKey('wallet-summaries'),
                      gap: gap,
                      leadingFlex: current == WalletPanel.balance ? 4 : 6,
                      trailingFlex: next == WalletPanel.balance ? 4 : 6,
                      first: summary(current, true),
                      second: summary(next, true),
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: current == WalletPanel.balance ? 4 : 6,
                          child: summary(current, true),
                        ),
                        SizedBox(width: gap),
                        Expanded(
                          flex: next == WalletPanel.balance ? 4 : 6,
                          child: summary(next, true),
                        ),
                      ],
                    ),
            );
          } else {
            blocks.add(summary(current, false));
          }
        }

        return Column(
          children: [
            if (fixed)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: filters,
              ),
            Expanded(
              child: ArchiveBatch(
                revision: (
                  _range.period,
                  _range.dates,
                  _snapshot,
                  _income,
                  _merchants,
                ),
                child: ListView.separated(
                  // A period is a filter, not a new scrollable. Only a change
                  // to the actual wallet panel order replaces this list.
                  key: ValueKey(panels.map((p) => p.name).join('/')),
                  controller: _scroll,
                  padding: EdgeInsets.fromLTRB(
                    16,
                    4,
                    16,
                    28 + MediaQuery.paddingOf(context).bottom,
                  ),
                  itemCount: blocks.length,
                  separatorBuilder: (context, i) => SizedBox(height: gap),
                  itemBuilder: (context, i) {
                    // Let the editor preview scroll, but keep all actions and
                    // report prefetching on the active wallet only.
                    if (widget.preview) {
                      return IgnorePointer(
                        child: ExcludeFocus(
                          child: ExcludeSemantics(child: blocks[i]),
                        ),
                      );
                    }
                    // Switching report filters must leave the balance, meter
                    // and their controls alone, even when they share a row.
                    if (i >= firstData && i < endData) return blocks[i];
                    return ArchiveMotionScope(
                      animation: outer?.animation ?? kAlwaysCompleteAnimation,
                      enabled: outer?.enabled ?? false,
                      labels: outer?.labels ?? false,
                      child: blocks[i],
                    );
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
