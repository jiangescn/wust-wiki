import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../balanced_text.dart';
import '../blog_surface.dart';
import '../expressive.dart';
import '../responsive_layout.dart';
import '../wiki_motion.dart';
import '../wiki_style.dart';
import 'card_components.dart';
import 'meter.dart';
import 'meter_controller.dart';
import 'meter_values.dart';

Widget meterPanel(
  BuildContext context,
  MeterController meters, {
  required bool wide,
  required bool hidden,
  required bool busy,
  required bool showAddress,
  required bool preview,
  AreaColors? walletTones,
  required VoidCallback onRoot,
  required VoidCallback onRefresh,
  required VoidCallback onCancel,
  required VoidCallback onBack,
  required ValueChanged<MeterPlace> onChoose,
}) {
  final wallet = walletTones != null;
  final fieldTheme = Theme.of(context);
  final colors = fieldTheme.colorScheme;
  final tones =
      walletTones ??
      context.design.resolve(
        ColorZone.lists,
        colors,
        fill: WikiStyle.classic(context) ? colors.surface : colors.panel,
      );
  return BlogPanel(
    Builder(
      builder: (context) {
        final text = Theme.of(context).textTheme;
        final amount = text.displaySmall!;
        final address =
            meters.reading != null &&
                !meters.choosing &&
                (!wallet || showAddress)
            ? MeterAddress(meters.reading!, color: tones.muted)
            : null;
        final inline = wide && WikiPageWidth.tablet(context);
        final heading = <Widget>[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.bolt_rounded, color: tones.emphasis),
              const SizedBox(width: 6),
              ArchiveText(
                '宿舍电费',
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          if (inline && address != null) ...[
            const SizedBox(width: 14),
            Expanded(child: address),
          ],
          if (!meters.choosing)
            TextButton(
              style: TextButton.styleFrom(foregroundColor: tones.emphasis),
              onPressed: busy
                  ? null
                  : meters.error != null
                  ? onRefresh
                  : onRoot,
              child: ArchiveText(
                meters.error != null
                    ? '重试'
                    : meters.reading == null
                    ? '选择房间'
                    : '重新选房',
              ),
            ),
        ];
        // Match the two action rows and balance line on wide screens. Let
        // multi-meter rooms, long addresses and search results grow freely.
        final minHeight = wide
            ? 2 * kMinInteractiveDimension +
                  6 +
                  MediaQuery.textScalerOf(context).scale(amount.fontSize!) *
                      (amount.height ?? 1.0)
            : 0.0;
        final contents = ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (inline)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: heading,
                )
              else
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: heading,
                ),
              if (meters.error != null && !meters.choosing) ...[
                BalancedText(meters.error!),
                if (meters.room != null)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      onPressed: busy ? null : onRoot,
                      child: const Text('重新选房'),
                    ),
                  ),
              ],
              if (meters.reading case final reading? when !meters.choosing) ...[
                if (address != null && !inline)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 8),
                    child: address,
                  )
                else
                  const SizedBox(height: 6),
                ArchiveBatch(
                  playOnMount: wallet && !preview,
                  child: MeterValues(reading, tones: tones, hidden: hidden),
                ),
              ],
              if (meters.choosing) ...[
                if (meters.path.isNotEmpty)
                  BalancedText(meters.path.last.label, style: text.bodyMedium),
                Wrap(
                  alignment: WrapAlignment.end,
                  children: [
                    if (meters.path.isNotEmpty)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: tones.emphasis,
                        ),
                        onPressed: busy ? null : onBack,
                        icon: const Icon(Icons.arrow_back_rounded, size: 18),
                        label: const Text('上一级'),
                      ),
                    if (meters.reading != null || wallet)
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: tones.emphasis,
                        ),
                        onPressed: busy ? null : onCancel,
                        child: const Text('取消选房'),
                      ),
                  ],
                ),
                RoomChoices(
                  key: ObjectKey(meters.choices),
                  fieldTheme: fieldTheme,
                  actionColor: tones.emphasis,
                  choices: meters.choices,
                  enabled: !busy,
                  choose: onChoose,
                ),
              ],
            ],
          ),
        );
        if (!wallet ||
            preview ||
            WikiMotion.reduced(context) ||
            context.design.transitions.forScene(MotionScene.cards) ==
                PageEffect.none) {
          return contents;
        }
        // The first meter read can arrive after the wallet is on screen.
        // Grow this panel in place without moving the already visible balance.
        return AnimatedSize(
          alignment: Alignment.topCenter,
          duration: context.design.transitions.duration(
            const Duration(milliseconds: 220),
          ),
          curve: WikiMotion.ease,
          child: contents,
        );
      },
    ),
    quiet: true,
    tones: tones,
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
  );
}
