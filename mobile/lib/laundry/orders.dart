import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../balanced_text.dart';
import '../blog_surface.dart';
import '../delayed_loading.dart';
import '../json_types.dart';
import '../services/laundry.dart';
import '../wiki_motion.dart';
import 'devices.dart';

class LaundryOrders extends StatelessWidget {
  const LaundryOrders({
    super.key,
    required this.ready,
    required this.busy,
    required this.childOpen,
    required this.needsLogin,
    required this.error,
    required this.orders,
    required this.refresh,
    required this.openAccount,
    required this.logout,
  });
  final bool ready, busy, childOpen, needsLogin;
  final String? error;
  final List<Json> orders;
  final VoidCallback refresh, logout;
  final void Function({bool login, String? orderId}) openAccount;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: ArchiveText('我的洗衣', style: theme.textTheme.titleLarge),
            ),
            IconButton(
              tooltip: '刷新我的洗衣',
              onPressed: !ready || busy || childOpen ? null : refresh,
              icon: busy && ready
                  ? const DelayedLoading(
                      placeholder: Icon(Icons.refresh_rounded),
                      child: SizedBox.square(
                        dimension: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : const Icon(Icons.refresh_rounded),
            ),
            if (ready && !needsLogin && error == null)
              PopupMenuButton<String>(
                enabled: !busy,
                popUpAnimationStyle: WikiMotion.menuStyle(context),
                tooltip: '洗衣订单与账号',
                onSelected: (value) {
                  if (value == 'orders') {
                    openAccount();
                  } else {
                    logout();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'orders', child: Text('全部订单')),
                  PopupMenuItem(value: 'logout', child: Text('退出胖乖账号')),
                ],
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (!ready)
          const BlogPanel(
            Center(
              child: Padding(
                padding: EdgeInsets.all(8),
                child: SizedBox.square(
                  dimension: 36,
                  child: DelayedLoading(child: CircularProgressIndicator()),
                ),
              ),
            ),
          )
        else if (needsLogin)
          BlogPanel(
            Row(
              children: [
                const Expanded(child: BalancedText('登录胖乖查看订单')),
                TextButton(
                  onPressed: childOpen ? null : () => openAccount(login: true),
                  child: const ArchiveText('登录'),
                ),
              ],
            ),
            quiet: true,
          )
        else if (error != null)
          BlogPanel(
            Row(
              children: [
                Expanded(child: ArchiveText(error!)),
                TextButton(onPressed: refresh, child: const ArchiveText('重试')),
              ],
            ),
          )
        else if (orders.isEmpty)
          const BlogPanel(ArchiveText('暂无进行中的订单'), quiet: true)
        else
          for (final order in orders)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: LaundryOrderCard(
                title: laundryText(order['title']),
                fields: {
                  for (final field in laundryRows(order['fields']))
                    laundryText(field['name']): laundryText(field['value']),
                },
                onOpen: busy || childOpen
                    ? null
                    : () {
                        final action = order['action'];
                        final options = action is Map
                            ? action['options']
                            : null;
                        final id = options is Map
                            ? laundryText(options['orderId'])
                            : '';
                        if (id.isNotEmpty) openAccount(orderId: id);
                      },
              ),
            ),
      ],
    );
  }
}
