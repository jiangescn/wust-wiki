import 'package:flutter/material.dart';

import '../balanced_text.dart';
import '../blog_surface.dart';
import '../expressive.dart';
import '../responsive_layout.dart';
import '../wiki_motion.dart';
import '../wiki_style.dart';
import 'card_components.dart';
import 'detail_controller.dart';
import 'details.dart';
import 'transactions.dart';

enum CardSection {
  dashboard('消费看板', Icons.insights_rounded),
  trades('交易记录', Icons.receipt_long_outlined),
  bills('分类账单', Icons.pie_chart_outline_rounded),
  notices('通知公告', Icons.notifications_none_rounded),
  lost('丢卡招领', Icons.find_in_page_outlined, CardInfo.lost),
  limits('消费限额', Icons.shield_outlined, CardInfo.limits),
  water('用水服务', Icons.water_drop_outlined, CardInfo.water);

  const CardSection(this.label, this.icon, [this.info]);
  final String label;
  final IconData icon;
  final CardInfo? info;
}

Widget buildCardDetails(
  BuildContext context,
  CardDetailController data, {
  required CardSection section,
  required DateTimeRange dates,
  required EdgeInsets insets,
  required bool busy,
  required bool visible,
  required bool hidden,
  required String stage,
  required String? error,
  required ValueChanged<int> onPage,
  required ValueChanged<String> onNotice,
  required VoidCallback onDates,
  required VoidCallback onSpending,
}) {
  Widget getSpace() => SizedBox(height: context.design.spacing(12));
  final trade = section == CardSection.trades;
  final bill = section == CardSection.bills;
  final config = data.tradeConfig;
  final page = data.transactions,
      statement = data.bills,
      notices = data.notices;
  final options = data.noticeTypes;
  final details = data.info;
  final notice = data.notice;
  Widget pager(int current, bool next, String title) => CardPager(
    current: current,
    hasNext: next,
    caption: title,
    onPage: busy ? null : onPage,
  );
  final list = ListView(
    key: ValueKey(section),
    padding: insets,
    children: [
      if (error != null && visible)
        CardWarning(error, onRetry: busy ? null : () => onPage(0)),
      if (trade || bill)
        Padding(
          padding: EdgeInsets.only(bottom: context.design.spacing(12)),
          child: WikiSections(
            firstFlex: 2,
            secondFlex: 3,
            compactGap: context.design.spacing(12),
            first: CardDateFilter(dates, onPressed: busy ? null : onDates),
            second: trade
                ? CardFilterFields(
                    children: [
                      if (config != null && config.wallets.isNotEmpty)
                        CardSelect<CardWallet>(
                          label: '账户',
                          all: '一卡通交易',
                          selected: data.wallet,
                          items: config.wallets,
                          selectedName: (item) => item.name,
                          name: (item) => hidden || item.balance == null
                              ? item.name
                              : '${item.name} · ${item.balance} 元',
                          onChanged: busy
                              ? null
                              : (value) {
                                  data.selectWallet(value);
                                  onPage(0);
                                },
                        ),
                      if (data.availableTypes.isNotEmpty)
                        CardSelect<CardTradeType>(
                          label: '交易类型',
                          selected: data.tradeType,
                          items: data.availableTypes,
                          name: (item) => item.name,
                          onChanged: busy
                              ? null
                              : (value) {
                                  data.selectTradeType(value);
                                  onPage(0);
                                },
                        ),
                    ],
                  )
                : CardBillFilters(
                    selected: data.billType,
                    onChanged: busy
                        ? null
                        : (type) {
                            if (data.billType == type) return;
                            data.selectBillType(type);
                            onPage(0);
                          },
                  ),
          ),
        ),
      if (trade) ...[
        if (page != null) ...[
          CardTransactionList(page.items),
          pager(page.pageNo, page.hasNext, '共 ${page.total} 笔'),
          getSpace(),
          FilledButton.tonalIcon(
            onPressed: busy ? null : onSpending,
            icon: const Icon(Icons.donut_large_rounded),
            label: const BalancedText('月度消费统计'),
          ),
          if (data.spending case final groups?) ...[
            getSpace(),
            if (groups.isEmpty)
              const EmptyCardRecords('所选月份暂无消费记录。')
            else
              ExpressiveList(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Builder(
                      builder: (context) => BalancedText(
                        monthLabel(dates),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  ),
                  ...WikiResultRows.group(context, [
                    for (final group in groups)
                      CardPair(
                        group.name,
                        group.amount == null ? '金额未知' : '${group.amount} 元',
                        inGroup: true,
                        subtitle: group.count == null
                            ? null
                            : '${group.count} 笔',
                      ),
                  ]),
                ],
              ),
          ],
        ],
      ],
      if (bill) ...[
        if (statement != null) ...[
          CardTransactionList(statement.items),
          if (statement.pages > 1)
            pager(statement.page, statement.hasNext, '共 ${statement.pages} 页'),
        ],
      ],
      if (section == CardSection.notices) ...[
        if (options != null && options.isNotEmpty)
          CardSelect<CardTradeType>(
            label: '通知分类',
            all: '全部通知',
            selected: data.noticeType,
            items: options,
            name: (item) => item.name,
            onChanged: busy
                ? null
                : (value) {
                    data.selectNoticeType(value);
                    onPage(0);
                  },
          ),
        if (notices != null) ...[
          if (notices.items.isEmpty)
            const EmptyCardRecords('当前分类暂无通知。')
          else
            ExpressiveList(
              adaptive: true,
              children: [
                for (final item in notices.items)
                  ListTile(
                    title: BalancedText(item.title),
                    subtitle: item.caption.isEmpty
                        ? null
                        : BalancedText(item.caption),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: busy ? null : () => onNotice(item.id),
                  ),
              ],
            ),
          if (notices.total > 0)
            pager(notices.page, notices.hasNext, '共 ${notices.total} 条'),
        ],
      ],
      if (section.info != null && details != null)
        if (details.isEmpty)
          const EmptyCardRecords('暂无一卡通招领记录。')
        else
          ExpressiveList(
            adaptive: true,
            children: [
              for (final entry in details.entries)
                CardPair(entry.key, entry.value, inGroup: true),
            ],
          ),
      if (busy && visible) CardStage(stage),
    ],
  );
  if (section != CardSection.notices) return list;
  return WikiSlidingPanes(
    showSecond: data.readingNotice,
    keepSecond: false,
    first: list,
    second: notice == null
        ? const SizedBox.shrink()
        : ListView(
            key: ValueKey(notice.id),
            padding: insets,
            children: [
              BlogPanel(
                Builder(
                  builder: (context) {
                    final text = Theme.of(context).textTheme;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        BalancedText(
                          notice.title,
                          style: text.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (notice.caption.isNotEmpty) ...[
                          getSpace(),
                          BalancedText(notice.caption, style: text.bodySmall),
                        ],
                        getSpace(),
                        SelectableText(
                          notice.content?.isNotEmpty == true
                              ? notice.content!
                              : '暂无正文。',
                          style: text.bodyLarge?.copyWith(height: 1.65),
                        ),
                      ],
                    );
                  },
                ),
                quiet: true,
                zone: ColorZone.lists,
              ),
            ],
          ),
  );
}
