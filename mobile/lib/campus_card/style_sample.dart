import 'package:flutter/material.dart';

import '../balanced_text.dart';
import '../blog_surface.dart';
import '../expressive.dart';
import '../wiki_style.dart';

Widget walletStyleSample(
  BuildContext context,
  WikiDesign design,
  WalletPanel panel,
) {
  final c = Theme.of(context).colorScheme;
  final text = Theme.of(context).textTheme;
  final tones = panel.colors(
    design,
    c,
    WikiStyle.classic(context) ? c.surface : c.panel,
  );
  final (icon, sample) = switch (panel) {
    WalletPanel.balance => (Icons.account_balance_wallet_rounded, '86.50 元'),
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
