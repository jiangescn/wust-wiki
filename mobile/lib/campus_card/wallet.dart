part of 'page.dart';

/// Shared by the two entry points in a single dashboard. No PIN, balance,
/// statement, or authentication token is copied between card clients.
class CardViewMemory {
  int revision = 0;
  MeterPlace? room;
  bool hidden = false;
  (String, String)? _owner;

  void openedCard() => revision++;

  void bind(AcademicStore store) {
    final next = (store.token, store.courseOwner);
    if (_owner != next || next.$1 == 'local' && !store.hasLocalAccess) clear();
    _owner = next;
  }

  void clear() {
    _owner = null;
    room = null;
    hidden = false;
  }
}

extension _WalletView on _CampusCardQueryPageState {
  Widget _walletBody() {
    if (_profile == null || _choosing) {
      return ListView(
        padding: _insets,
        children: [
          if (_error case final error?)
            _CardWarning(error, onRetry: _busy ? null : () => _run(_refresh)),
          if (_busy) _Stage(_stage),
          if (_choosing) _meter(wide: false),
        ],
      );
    }
    if (_layout.visible.isEmpty) {
      return const Center(child: BalancedText('点右上角的编辑图标添加板块'));
    }
    return _board();
  }

  AreaColors _walletTones(WalletPanel panel, [WikiDesign? draft]) {
    final c = Theme.of(context).colorScheme;
    return panel.colors(
      draft ?? _walletDesign,
      c,
      WikiStyle.classic(context) ? c.surface : c.panel,
    );
  }

  Widget _walletBalance([WikiDesign? draft]) {
    final layout = draft?.wallet ?? _layout;
    final tones = _walletTones(WalletPanel.balance, draft);
    final amount = _profile?.balance;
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
                        if (_hidden || amount != null)
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: ArchiveText(
                              _hidden ? '•••• 元' : '$amount 元',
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
                for (final account in _profile!.wallets)
                  _Pair(
                    account.name,
                    _hidden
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
}

class _MeterValues extends StatelessWidget {
  const _MeterValues(this.reading, {required this.tones, required this.hidden});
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
                _Pair(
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
