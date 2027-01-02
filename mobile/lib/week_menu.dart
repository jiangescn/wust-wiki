import 'package:flutter/material.dart';

import 'wiki_popup_menu.dart';

class WeekMenu extends StatelessWidget {
  const WeekMenu({
    super.key,
    required this.campus,
    required this.canClear,
    required this.canExport,
    this.canCustomize = true,
    required this.onSelected,
    this.terms = const [],
  });
  final String campus;
  final bool canClear, canExport, canCustomize;
  final ValueChanged<String> onSelected;
  final List<WikiMenuAction<String>> terms;

  @override
  Widget build(BuildContext context) {
    final choices = terms.isEmpty
        ? const [WikiMenuAction('同步课表以获取学期', 'sync', icon: Icons.sync_rounded)]
        : terms;
    return WikiPopupMenu<String>(
      tooltip: '课表设置',
      identifier: 'week-menu-trigger',
      glass: false,
      actions: [
        WikiMenuAction.submenu(
          '切换学期',
          choices,
          icon: Icons.calendar_month_outlined,
        ),
        WikiMenuAction.submenu('作息表', [
          WikiMenuAction(
            '黄家湖校区作息',
            'huangjiahu',
            icon: Icons.account_balance_outlined,
            checked: campus == 'huangjiahu',
          ),
          WikiMenuAction(
            '青山校区作息',
            'qingshan',
            icon: Icons.account_balance_outlined,
            checked: campus == 'qingshan',
          ),
        ], icon: Icons.schedule_rounded),
        if (canCustomize)
          const WikiMenuAction('课表样式', 'style', icon: Icons.palette_outlined),
        if (canExport)
          const WikiMenuAction(
            '导出原始课表',
            'export',
            icon: Icons.file_upload_outlined,
          ),
        if (canClear)
          const WikiMenuAction(
            '清除教务缓存',
            'clear',
            icon: Icons.delete_outline_rounded,
            danger: true,
          ),
      ],
      onSelected: onSelected,
    );
  }
}
