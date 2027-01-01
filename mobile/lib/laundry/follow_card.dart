import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../blog_surface.dart';
import '../delayed_loading.dart';
import '../laundry_follow.dart';
import '../laundry_inventory.dart';
import '../wiki_motion.dart';
import 'devices.dart';

class LaundryFollowCard extends StatelessWidget {
  const LaundryFollowCard({
    super.key,
    required this.follow,
    required this.devices,
    required this.saving,
    required this.reload,
    required this.remove,
  });
  final LaundryFollow follow;
  final LaundryDevices? devices;
  final bool saving;
  final VoidCallback reload, remove;
  @override
  Widget build(BuildContext context) {
    final state = devices;
    final available = laundryRows(state?.result?['availableDevices'])
        .where(
          (device) =>
              matchesLaundryFilter(laundryText(device['name']), follow.filter),
        )
        .toList();
    final all = state?.result?['allDevices'];
    final confirmedCount = confirmedLaundryBuildingCount(
      follow.shopId,
      follow.filter,
    );
    final display = laundryRows(state?.result?['displayDevices'])
        .where(
          (device) =>
              matchesLaundryFilter(laundryText(device['name']), follow.filter),
        )
        .toList();
    // A complete device list takes precedence over the counts saved at
    // follow time. The displayed inventory also retains later removals.
    final total = all is List
        ? laundryRows(all)
              .where(
                (device) => matchesLaundryFilter(
                  laundryText(device['name']),
                  follow.filter,
                ),
              )
              .length
        : follow.filter.isEmpty
        ? follow.machineCount
        : confirmedCount != null
        ? display.length
        : null;
    return Padding(
      key: ValueKey('laundry-follow-${follow.id}'),
      padding: const EdgeInsets.only(bottom: 16),
      child: ArchiveBatch(
        revision: state?.result != null,
        child: BlogPanel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: ArchiveText(
                      follow.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  PopupMenuButton<String>(
                    popUpAnimationStyle: WikiMotion.menuStyle(context),
                    tooltip: '管理关注',
                    enabled: !saving,
                    onSelected: (value) {
                      if (value == 'remove') {
                        remove();
                      } else {
                        showDialog<void>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const ArchiveText('洗衣点信息'),
                            content: ArchiveText(
                              '${follow.shopName}\n${laundryFilterLabel(follow.filter)}',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const ArchiveText('关闭'),
                              ),
                            ],
                          ),
                        );
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'info', child: ArchiveText('洗衣点信息')),
                      PopupMenuItem(
                        value: 'remove',
                        child: ArchiveText('取消关注'),
                      ),
                    ],
                  ),
                  TextButton(
                    onPressed: state?.busy == true ? null : () => reload(),
                    child: const ArchiveText('刷新'),
                  ),
                ],
              ),
              if (state == null || (state.busy && state.result == null))
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(
                    child: SizedBox.square(
                      dimension: 36,
                      child: DelayedLoading(child: CircularProgressIndicator()),
                    ),
                  ),
                )
              else if (state.error != null)
                ArchiveText(state.error!)
              else ...[
                ArchiveText(
                  '${available.length} 台空闲${total == null ? '' : ' · 共 $total 台'}',
                ),
                if (all is! List &&
                    confirmedCount == null &&
                    (follow.machineCount == null ||
                        laundryRows(state.result?['displayDevices']).length <
                            follow.machineCount!))
                  ArchiveText(
                    '设备名单补充中',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                const Divider(height: 24),
                if (display.isEmpty)
                  const ArchiveText('暂无设备记录')
                else
                  LayoutBuilder(
                    builder: (context, bounds) {
                      final columns =
                          MediaQuery.textScalerOf(context).scale(16) > 23
                          ? 1
                          : 2;
                      final width =
                          (bounds.maxWidth - (columns - 1) * 8) / columns - .01;
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final device in display)
                            SizedBox(
                              width: width,
                              child: BlogPanel(
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: 40,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.circle,
                                        size: 8,
                                        color: device['available'] == true
                                            ? blogTint(context, 180)
                                            : Theme.of(context)
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: ArchiveText(
                                          laundryText(device['name']),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      ArchiveText(
                                        laundryText(device['statusLabel']),
                                      ),
                                    ],
                                  ),
                                ),
                                hue: device['available'] == true ? 180 : 220,
                                quiet: device['available'] != true,
                                padding: const EdgeInsets.all(12),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
              ],
            ],
          ),
          quiet: true,
        ),
      ),
    );
  }
}
