import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../balanced_text.dart';
import '../blog_surface.dart';
import '../delayed_loading.dart';
import '../expressive.dart';
import '../responsive_layout.dart';
import '../wiki_glass.dart';
import '../wiki_motion.dart';
import '../wiki_style.dart';
import 'details.dart';
import 'meter.dart';
import 'transactions.dart';

class CardPageWidth extends StatelessWidget {
  const CardPageWidth({required this.width, required this.child});
  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: child,
    ),
  );
}

class MeterAddress extends StatelessWidget {
  const MeterAddress(this.reading, {required this.color});
  final MeterSnapshot reading;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: color);
    final label = reading.shortAddress;
    return Tooltip(
      message: reading.address,
      excludeFromSemantics: true,
      child: LayoutBuilder(
        builder: (context, bounds) {
          final width = TextPainter.computeWidth(
            text: TextSpan(text: label, style: style),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          );
          // Keep the room readable when a very long building name would
          // otherwise shrink the entire line at large accessibility scales.
          final compact = width > bounds.maxWidth * 1.15
              ? label.split(' · ').last.split(' / ').last
              : label;
          return FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: ArchiveLabel(
              child: Text(
                compact,
                key: const ValueKey('meter-address'),
                semanticsLabel: reading.address,
                maxLines: 1,
                softWrap: false,
                style: style,
              ),
            ),
          );
        },
      ),
    );
  }
}

class CardStage extends StatelessWidget {
  const CardStage(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => DelayedLoading(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: BalancedText(
              message,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    ),
  );
}

class CardWarning extends StatelessWidget {
  const CardWarning(this.message, {this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: BalancedText(
                message,
                style: TextStyle(color: colors.error),
              ),
            ),
            if (onRetry != null)
              TextButton(onPressed: onRetry, child: const Text('重试')),
          ],
        ),
      ),
    );
  }
}

class CardPair extends StatelessWidget {
  const CardPair(this.label, this.value, {this.subtitle, this.inGroup = false});
  final String label, value;
  final String? subtitle;
  final bool inGroup;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BalancedText(label, style: text.bodyLarge),
        if (subtitle?.isNotEmpty == true) ...[
          const SizedBox(height: 4),
          BalancedText(
            subtitle!,
            style: text.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
    final valueStyle = text.titleMedium?.copyWith(fontWeight: FontWeight.w700);
    final amount = BalancedText(
      value,
      style: valueStyle,
      textAlign: TextAlign.end,
    );
    final scale = MediaQuery.textScalerOf(context);
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: context.design.spacing(inGroup ? 14 : 9),
        horizontal: inGroup ? 16 : 0,
      ),
      child: LayoutBuilder(
        builder: (context, bounds) {
          // Numeric amounts, Chinese names and unit suffixes have different
          // advances. Only use a side column when the full value fits.
          final width = TextPainter.computeWidth(
            text: TextSpan(
              text: value,
              style: DefaultTextStyle.of(context).style.merge(valueStyle),
            ),
            textDirection: Directionality.of(context),
            locale: Localizations.maybeLocaleOf(context),
            textScaler: scale,
            maxLines: 1,
          );
          if (width > bounds.maxWidth * .5 ||
              bounds.maxWidth - width - 12 < scale.scale(16) * 6) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [heading, const SizedBox(height: 5), amount],
            );
          }
          return Row(
            crossAxisAlignment: subtitle?.isNotEmpty == true
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              Expanded(child: heading),
              const SizedBox(width: 12),
              amount,
            ],
          );
        },
      ),
    );
  }
}

class CardDisclosure extends StatefulWidget {
  const CardDisclosure({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  State<CardDisclosure> createState() => _DisclosureState();
}

class _DisclosureState extends State<CardDisclosure> {
  bool expanded = false;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Semantics(
        button: true,
        expanded: expanded,
        child: WikiPress(
          onTap: () => setState(() => expanded = !expanded),

          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                Expanded(
                  child: BalancedText(
                    widget.title,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                Icon(
                  expanded
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
      WikiSwap(
        showSecond: expanded,
        first: const SizedBox.shrink(),
        second: widget.child,
      ),
    ],
  );
}

String monthLabel(DateTimeRange range) {
  String month(DateTime d) => '${d.year}年${d.month}月';
  final first = month(range.start), last = month(range.end);
  return first == last ? '$first · 全部消费' : '$first 至 $last · 全部消费';
}

// Keep full dates as compact as the range shown on the statement. Leave
// month names, day numbers, date entry and validation to Material.
class CardCalendar extends GregorianCalendarDelegate {
  const CardCalendar();

  @override
  String formatShortDate(DateTime date, MaterialLocalizations localizations) =>
      cardDate(date);
}

// Flutter's range dialog reserves a start inset and an edit action, then
// truncates only the end date. Size the header for two *full* dates, including
// the year when crossing January. The calendar and input fonts stay untouched.
Widget datePickerHeader(BuildContext context, Widget? dialog) {
  final media = MediaQuery.of(context);
  final width = media.size.width;
  final side = width < 360 ? 42.0 : 72.0;
  final available =
      width - side - (media.orientation == Orientation.portrait ? 64 : 0) - 8;
  final picker = DatePickerTheme.of(context);
  final title =
      picker.rangePickerHeaderHeadlineStyle ??
      Theme.of(context).textTheme.titleLarge!;
  // Numeric year, month and day including the range divider.
  final needed = TextPainter.computeWidth(
    text: TextSpan(text: '2000-12-28 – 2001-12-28', style: title),
    textDirection: Directionality.of(context),
    locale: Localizations.localeOf(context),
    textScaler: media.textScaler.clamp(maxScaleFactor: 1.3),
  );
  if (needed <= available) return dialog!;
  final size = (title.fontSize! * available / needed).floorToDouble().clamp(
    10.0,
    title.fontSize!,
  );
  return DatePickerTheme(
    data: picker.copyWith(
      rangePickerHeaderHeadlineStyle: title.copyWith(fontSize: size),
    ),
    child: dialog!,
  );
}

class CardDateFilter extends StatelessWidget {
  const CardDateFilter(this.range, {required this.onPressed});
  final DateTimeRange range;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final start = range.start, end = range.end;
    final first = cardDate(start), second = cardDate(end);
    final sameYear = start.year == end.year;
    final last = sameYear ? second.substring(5) : second;
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.date_range_rounded),
      style: OutlinedButton.styleFrom(
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
      label: Wrap(
        alignment: WrapAlignment.center,
        spacing: 6,
        children: [Text(first), if (first != second) Text('至 $last')],
      ),
    );
  }
}

class CardFilterFields extends StatelessWidget {
  const CardFilterFields({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final em = MediaQuery.textScalerOf(context).scale(16);
      if (children.length == 2 && box.maxWidth >= 20 * em + 20) {
        return Row(
          children: [
            Expanded(child: children.first),
            const SizedBox(width: 10),
            Expanded(child: children.last),
          ],
        );
      }
      return Column(children: children);
    },
  );
}

class CardSegments extends StatelessWidget {
  const CardSegments({
    required this.labels,
    required this.selected,
    required this.onChanged,
  });
  final List<String> labels;
  final int selected;
  final ValueChanged<int>? onChanged;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final longest = labels.map((label) => label.length).reduce(math.max);
      final em = MediaQuery.textScalerOf(context).scale(14);
      if (WikiStyle.glass(context, GlassArea.filters) &&
          em <= 21 &&
          bounds.maxWidth / labels.length >=
              (longest * em + 14).clamp(48, double.infinity)) {
        return IgnorePointer(
          ignoring: onChanged == null,
          child: WikiGlassSegments(
            labels: labels,
            selected: selected,
            onSelected: (index) => onChanged?.call(index),
          ),
        );
      }
      final c = Theme.of(context).colorScheme;
      final tones = context.design.resolve(
        ColorZone.filters,
        c,
        fill: c.surface,
      );
      final pairs = labels.length == 4 && bounds.maxWidth < em * 9 + 114;
      return Wrap(
        spacing: 6,
        runSpacing: 4,
        alignment: WrapAlignment.center,
        children: [
          for (int i = 0; i < labels.length; i++)
            SizedBox(
              width: pairs ? (bounds.maxWidth - 6) / 2 : null,
              child: ChoiceChip(
                label: Text(labels[i]),
                showCheckmark: false,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                selected: selected == i,
                backgroundColor: tones.fill,
                selectedColor: tones.accentChanged
                    ? tones.accent
                    : c.secondaryContainer,
                labelStyle: TextStyle(
                  color: selected == i
                      ? (tones.accentChanged
                            ? tones.onAccent
                            : c.onSecondaryContainer)
                      : tones.ink,
                ),
                onSelected: onChanged == null
                    ? null
                    : (chosen) {
                        if (chosen) onChanged!(i);
                      },
              ),
            ),
        ],
      );
    },
  );
}

class CardBillFilters extends StatelessWidget {
  const CardBillFilters({required this.selected, required this.onChanged});
  final CardBillType selected;
  final ValueChanged<CardBillType>? onChanged;
  Widget build(BuildContext context) => CardSegments(
    labels: [for (final type in CardBillType.values) type.label],
    selected: selected.index,
    onChanged: onChanged == null
        ? null
        : (i) => onChanged!(CardBillType.values[i]),
  );
}

class CardSelect<T> extends StatelessWidget {
  const CardSelect({
    required this.label,
    required this.items,
    required this.name,
    required this.selected,
    required this.onChanged,
    this.all,
    this.selectedName,
  });
  final String label;
  final String? all;
  final T? selected;
  final List<T> items;
  final String Function(T) name;
  final String Function(T)? selectedName;
  final ValueChanged<T?>? onChanged;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: context.design.spacing(12)),
    child: InputDecorator(
      decoration: const InputDecoration(
        contentPadding: EdgeInsets.fromLTRB(14, 10, 12, 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              icon: const Icon(Icons.expand_more_rounded),
              isExpanded: true,
              value: selected,
              itemHeight: null,
              // Keep balances in the open menu. A long, unselected wallet
              // must not increase the height of its collapsed neighbour.
              selectedItemBuilder: selectedName == null
                  ? null
                  : (context) => [
                      if (all != null) DropdownMenuItem<T>(child: Text(all!)),
                      for (final item in items)
                        DropdownMenuItem<T>(
                          value: item,
                          child: BalancedText(selectedName!(item)),
                        ),
                    ],
              menuMaxHeight: MediaQuery.sizeOf(context).height * .52,
              borderRadius: BorderRadius.circular(context.design.corner(18)),
              hint: all == null
                  ? null
                  : BalancedText(
                      all!,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
              items: [
                if (all != null) DropdownMenuItem<T>(child: Text(all!)),
                for (final item in items)
                  DropdownMenuItem<T>(
                    value: item,
                    child: BalancedText(
                      name(item),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    ),
  );
}

class EmptyCardRecords extends StatelessWidget {
  const EmptyCardRecords(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Center(child: BalancedText(label, textAlign: TextAlign.center)),
  );
}

class CardTransactionList extends StatelessWidget {
  const CardTransactionList(this.items);
  final List<CardTransaction> items;
  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const EmptyCardRecords('所选范围暂无交易记录。');
    return ExpressiveList(
      adaptive: true,
      children: [
        for (final row in items)
          CardPair(
            row.subject,
            row.amount == null ? '金额未知' : '${row.amount} 元',
            inGroup: true,
            subtitle: [
              if (row.summary != null && row.summary != row.subject)
                row.summary,
              if (row.date.isNotEmpty) row.date,
              if (row.direction != null) row.direction,
              if (row.balance != null) '余额 ${row.balance} 元',
              if (row.reference != null) '流水号 ${row.reference}',
            ].join(' · '),
          ),
      ],
    );
  }
}

class CardPager extends StatelessWidget {
  const CardPager({
    required this.current,
    required this.hasNext,
    required this.caption,
    required this.onPage,
  });
  final int current;
  final bool hasNext;
  final String caption;
  final ValueChanged<int>? onPage;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      children: [
        BalancedText(
          current == 0 && !hasNext ? caption : '$caption · 第 ${current + 1} 页',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (current != 0 || hasNext)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            children: [
              TextButton(
                onPressed: current > 0 && onPage != null
                    ? () => onPage!(current - 1)
                    : null,
                child: const ArchiveText('上一页'),
              ),
              TextButton(
                onPressed: hasNext && onPage != null
                    ? () => onPage!(current + 1)
                    : null,
                child: const Text('下一页'),
              ),
            ],
          ),
      ],
    ),
  );
}

class RoomChoices extends StatefulWidget {
  const RoomChoices({
    required this.choices,
    required this.enabled,
    required this.choose,
    required this.fieldTheme,
    required this.actionColor,
    super.key,
  });
  final List<MeterPlace> choices;
  final bool enabled;
  final ValueChanged<MeterPlace> choose;
  final ThemeData fieldTheme;
  final Color actionColor;
  @override
  State<RoomChoices> createState() => _RoomChoicesState();
}

class _RoomChoicesState extends State<RoomChoices> {
  String filter = '';
  int count = 12;
  @override
  Widget build(BuildContext context) {
    String name(MeterPlace room) => room.name;
    final shown = widget.choices
        .where((item) => name(item).toLowerCase().contains(filter))
        .toList();
    return Column(
      children: [
        if (widget.choices.length > 12) ...[
          SizedBox(height: context.design.spacing(12)),
          // The input keeps its own surface, so it also needs the app's
          // original ink when this list has an inverse custom background.
          Theme(
            data: widget.fieldTheme,
            child: TextField(
              enabled: widget.enabled,
              onChanged: (value) => setState(() {
                filter = value.trim().toLowerCase();
                count = 12;
              }),
              decoration: const InputDecoration(
                labelText: '搜索位置',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
        ],
        if (shown.isEmpty) const EmptyCardRecords('没有可选位置。'),
        LayoutBuilder(
          builder: (context, bounds) {
            final options = [
              for (final item in shown.take(count))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  enabled: widget.enabled,
                  title: BalancedText(name(item)),
                  trailing: Icon(
                    item.end ? Icons.bolt_rounded : Icons.chevron_right_rounded,
                  ),
                  onTap: () => widget.choose(item),
                ),
            ];
            final roomy =
                bounds.maxWidth >=
                MediaQuery.textScalerOf(context).scale(16) * 26;
            return Column(
              children: roomy
                  ? WikiResultRows.group(
                      context,
                      options,
                      maxColumns: bounds.maxWidth >= 860 ? 3 : 2,
                    )
                  : options,
            );
          },
        ),
        if (shown.length > count)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: widget.actionColor),
            onPressed: () => setState(() => count += 20),
            child: const Text('显示更多位置'),
          ),
      ],
    );
  }
}
