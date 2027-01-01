import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../balanced_text.dart';
import '../blog_surface.dart';
import '../tool_grid.dart' show WikiToolGrid, WikiToolTile;
import '../wiki_style.dart';
import 'card_components.dart';
import 'detail_view.dart';
import 'models.dart';

Widget cardOverview(
  BuildContext context, {
  required bool inDetail,
  required bool busy,
  required bool hidden,
  required AreaColors tones,
  required EdgeInsets insets,
  required String stage,
  required CardProfile? profile,
  required String? error,
  required ValueChanged<CardSection> onOpen,
  required Future<void> Function() onRefresh,
  required Widget Function({required bool wide}) buildMeter,
  required Widget Function(AreaColors) visibility,
}) {
  Widget balance(AreaColors tones) {
    return BlogPanel(
      Builder(
        builder: (context) {
          final text = Theme.of(context).textTheme;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: ArchiveText(
                      '余额',
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  visibility(tones),
                  IconButton(
                    color: tones.emphasis,
                    onPressed: busy ? null : onRefresh,
                    icon: const Icon(Icons.refresh_rounded),
                    tooltip: '刷新',
                  ),
                ],
              ),
              LayoutBuilder(
                builder: (context, bounds) {
                  final value = hidden || profile?.balance != null
                      ? FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: ArchiveText(
                            hidden ? '•••• 元' : '${profile!.balance} 元',
                            style: text.displaySmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: tones.emphasis,
                            ),
                          ),
                        )
                      : !busy
                      ? const BalancedText('学校暂未返回余额。')
                      : const SizedBox.shrink();
                  final open = FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      backgroundColor: tones.tint,
                      foregroundColor: tones.onTint,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                    ),
                    icon: const Icon(Icons.insights_rounded, size: 18),
                    label: const Text('消费看板'),
                    onPressed: busy
                        ? null
                        : () => onOpen(CardSection.dashboard),
                  );
                  if (bounds.maxWidth <
                      76 + 14 * MediaQuery.textScalerOf(context).scale(14)) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [value, const SizedBox(height: 8), open],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: value),
                      const SizedBox(width: 8),
                      open,
                    ],
                  );
                },
              ),
              if (profile != null &&
                  (profile.details.isNotEmpty ||
                      profile.wallets.isNotEmpty)) ...[
                const SizedBox(height: 6),
                CardDisclosure(
                  title: '一卡通资料',
                  child: Column(
                    children: [
                      for (final field in profile.details.entries)
                        CardPair(field.key, field.value),
                      for (final wallet in profile.wallets)
                        CardPair(
                          wallet.name,
                          hidden
                              ? '•••• 元'
                              : wallet.balance == null
                              ? '余额未知'
                              : '${wallet.balance} 元',
                        ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
      quiet: true,
      tones: tones,
      padding: const EdgeInsets.fromLTRB(18, 8, 12, 10),
    );
  }

  Widget menu(AreaColors tone) {
    return IgnorePointer(
      ignoring: busy,
      child: WikiToolGrid<CardSection>(
        items: CardSection.values
            .where((s) => s != CardSection.dashboard)
            .toList(),
        requested: 3,
        builder: (index, item, corners, width, font) => WikiToolTile(
          source: AreaContent(tone, child: BlogIcon(item.icon)),
          caption: item.label,
          tone: tone,
          corners: corners,
          width: width,
          font: font,
          onTap: () => onOpen(item),
        ),
      ),
    );
  }

  return RefreshIndicator(
    onRefresh: onRefresh,
    child: ListView(
      key: const PageStorageKey('campus-card-home'),
      padding: insets,
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        if (error != null && !inDetail)
          CardWarning(error, onRetry: busy ? null : onRefresh),
        LayoutBuilder(
          builder: (context, bounds) {
            final em = MediaQuery.textScalerOf(context).scale(16);
            final gap = context.design.spacing(12);
            final wide =
                bounds.maxWidth >= 660 && bounds.maxWidth >= 30 * em + gap;
            final width = wide ? (bounds.maxWidth - gap) / 2 : bounds.maxWidth;
            // Keyed siblings keep the expanded details and room search when
            // rotating, resizing split screen or changing accessibility text.
            final tone = tones;
            final summary = SizedBox(
              key: const ValueKey('campus-card-balance'),
              width: width,
              child: balance(tone),
            );
            final meter = SizedBox(
              key: const ValueKey('campus-card-meter'),
              width: width,
              child: buildMeter(wide: wide),
            );
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                summary,
                if (wide) meter,
                if (busy && !inDetail)
                  SizedBox(width: bounds.maxWidth, child: CardStage(stage)),
                SizedBox(
                  key: const ValueKey('campus-card-tools'),
                  width: bounds.maxWidth,
                  child: menu(tone),
                ),
                if (!wide) meter,
              ],
            );
          },
        ),
      ],
    ),
  );
}
