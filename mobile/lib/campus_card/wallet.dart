import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../balanced_text.dart';
import '../blog_surface.dart';
import '../expressive.dart';
import '../responsive_layout.dart';
import '../wiki_style.dart';
import 'card_components.dart';
import 'models.dart';

Widget walletBalance(
  BuildContext context, {
  required CardProfile? profile,
  required bool hidden,
  required WalletLayout layout,
  required AreaColors tones,
}) {
  final amount = profile?.balance;
  final tablet = WikiPageWidth.tablet(context);
  return BlogPanel(
    tones: tones,
    quiet: true,
    padding: tablet
        ? const EdgeInsets.fromLTRB(20, 8, 20, 16)
        : const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
    Builder(
      builder: (context) {
        final text = Theme.of(context).textTheme;
        final heading = BalancedText(
          '一卡通余额',
          style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (tablet) ...[
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: kMinInteractiveDimension,
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: heading,
                ),
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!tablet) ...[heading, const SizedBox(height: 6)],
                      if (hidden || amount != null)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: ArchiveText(
                            hidden ? '•••• 元' : '$amount 元',
                            style: text.displaySmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: tones.emphasis,
                            ),
                          ),
                        )
                      else
                        const BalancedText('学校暂未返回余额。'),
                    ],
                  ),
                ),
                if (layout.includes(WalletField.badge)) ...[
                  const SizedBox(width: 10),
                  if (WikiStyle.classic(context))
                    Icon(
                      Icons.account_balance_wallet_outlined,
                      size: 40,
                      color: tones.emphasis,
                    )
                  else
                    const ExpressiveBadge(
                      Icons.account_balance_wallet_rounded,
                      size: 58,
                      lobes: 10,
                    ),
                ],
              ],
            ),
            if (layout.includes(WalletField.accounts))
              for (final account in profile!.wallets)
                CardPair(
                  account.name,
                  hidden
                      ? '•••• 元'
                      : account.balance == null
                      ? '暂无余额'
                      : '${account.balance} 元',
                ),
          ],
        );
      },
    ),
  );
}
