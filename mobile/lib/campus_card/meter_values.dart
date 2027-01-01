import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../balanced_text.dart';
import '../wiki_style.dart';
import 'card_components.dart';
import 'meter.dart';

class MeterValues extends StatelessWidget {
  const MeterValues(this.reading, {required this.tones, required this.hidden});
  final MeterSnapshot reading;
  final AreaColors tones;
  final bool hidden;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final groups = reading.accounts;
      final gap = context.design.spacing(8);
      final pair =
          groups.length > 1 &&
          bounds.maxWidth >=
              2 * MediaQuery.textScalerOf(context).scale(14) * 9.3 + gap;
      final width = pair ? (bounds.maxWidth - gap) / 2 : bounds.maxWidth;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final meter in groups)
            SizedBox(width: width, child: _tile(context, meter, width)),
          if (reading.missing.isNotEmpty)
            BalancedText('${reading.missing.join('、')}暂时没有读数。'),
        ],
      );
    },
  );

  Widget _tile(BuildContext context, MeterAccount meter, double width) {
    final text = Theme.of(context).textTheme;
    final air = meter.name == '空调';
    final scheme = Theme.of(context).colorScheme;
    final accent = air && !tones.accentChanged
        ? scheme.tertiary
        : tones.emphasis;
    final fill = Color.alphaBlend(accent.withValues(alpha: .075), tones.fill);
    final ink = readableInk(fill, tones.ink),
        muted = readableInk(fill, tones.muted);
    final primary = readableAccent(fill, accent);
    final value = meter.balance?.value ?? meter.estimate;
    final quantity = meter.quantity;
    final unitPrice = meter.price;
    final em = MediaQuery.textScalerOf(context).scale(14);
    final horizontal = width >= em * 16 + 26;

    final small = text.labelMedium?.copyWith(
      color: muted,
      fontWeight: FontWeight.w500,
    );
    Widget metric(String title, String value, {bool featured = false}) =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BalancedText(title, style: small),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: ArchiveText(
                value,
                style: (featured ? text.headlineSmall : text.titleMedium)
                    ?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: featured ? primary : ink,
                    ),
              ),
            ),
          ],
        );
    final metrics = [
      if (value != null)
        metric(
          meter.balance == null ? '估算余额' : '电费余额',
          hidden ? '•••• 元' : '$value 元',
          featured: true,
        ),
      if (quantity != null)
        metric(
          '剩余电量',
          '${quantity.value} ${quantity.unit}',
          featured: value == null,
        ),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(context.design.corner(18)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (meter.name.isNotEmpty) ...[
              Row(
                children: [
                  Icon(
                    air ? Icons.ac_unit_rounded : Icons.power_rounded,
                    size: 19,
                    color: primary,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: BalancedText(
                      meter.name,
                      style: text.titleSmall?.copyWith(
                        color: ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
            if (meter.ambiguous) ...[
              for (final item in meter.values)
                CardPair(
                  item.name,
                  hidden && item.unit == '元'
                      ? '•••• 元'
                      : '${item.value} ${item.unit}',
                ),
            ] else ...[
              if (horizontal)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final metric in metrics) Expanded(child: metric),
                  ],
                )
              else
                for (final (index, metric) in metrics.indexed) ...[
                  if (index > 0) const SizedBox(height: 7),
                  metric,
                ],
              if (unitPrice != null) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ArchiveText('电价', style: small),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ArchiveText(
                        '${unitPrice.value} ${unitPrice.unit}',
                        style: small,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
