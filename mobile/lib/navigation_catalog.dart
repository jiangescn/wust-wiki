import 'package:flutter/material.dart';

import 'home_layout.dart';

typedef Entry = ({String label, String path, IconData icon});

enum WikiTab {
  home('首页', Icons.home_outlined),
  schedule('课表', Icons.calendar_month_outlined),
  campus('校园', Icons.explore_outlined),
  profile('个人', Icons.person_outline),
  wallet('钱包', Icons.account_balance_wallet_outlined);

  const WikiTab(this.title, this.icon);

  IconData get activeIcon => switch (this) {
    home => Icons.home_rounded,
    schedule => Icons.calendar_month_rounded,
    campus => Icons.explore_rounded,
    profile => Icons.person_rounded,
    wallet => Icons.account_balance_wallet_rounded,
  };
  final String title;
  final IconData icon;
}

const homeTools = <HomePanel, List<Entry>>{
  HomePanel.study: [
    (label: '绩点计算', path: '/tools/gpa', icon: Icons.calculate_outlined),
    (label: '成绩查询', path: '/study/grades', icon: Icons.bar_chart_outlined),
    (
      label: '平均分',
      path: '/study/course-grade-stats',
      icon: Icons.query_stats_outlined,
    ),
    (label: '主修进度', path: '/study/credits', icon: Icons.fact_check_outlined),
    (label: '培养方案', path: '/study/status', icon: Icons.school_outlined),
    (label: '竞赛查询', path: '/tools/contests', icon: Icons.emoji_events_outlined),
    (label: '上课时间', path: '/tools/times', icon: Icons.schedule_outlined),
    (
      label: '第二课堂',
      path: '/services/second-class',
      icon: Icons.volunteer_activism_outlined,
    ),
    (
      label: '图书馆',
      path: '/services/library',
      icon: Icons.local_library_outlined,
    ),
  ],
  HomePanel.life: [
    (
      label: '一卡通',
      path: '/services/campus-card',
      icon: Icons.credit_card_rounded,
    ),
    (label: '查宿舍', path: '/tools/dorm', icon: Icons.apartment_outlined),
    (
      label: '洗衣机',
      path: '/services/laundry',
      icon: Icons.local_laundry_service_outlined,
    ),
    (
      label: '学校通知',
      path: '/services/notices',
      icon: Icons.notifications_outlined,
    ),
    (
      label: '校车',
      path: '/services/shuttle',
      icon: Icons.directions_bus_outlined,
    ),
  ],
};

const countdownEntry = (
  label: '考试倒计时',
  path: '/tools/countdown',
  icon: Icons.timer_outlined,
);
const settingsEntry = (
  label: '设置',
  path: '/settings',
  icon: Icons.settings_outlined,
);
const extraTools = <Entry>[
  countdownEntry,
  (label: '武科大导航', path: '/navigation', icon: Icons.explore_outlined),
  settingsEntry,
];

/// Routes never share an identity with their display position. Moving a tab
/// must not move its page state, accent override or accessibility identifier.
class DockItem {
  const DockItem.page(WikiTab page) : tab = page, tool = null;
  const DockItem.shortcut(Entry entry) : tool = entry, tab = null;
  const DockItem.switcher() : tab = null, tool = null;
  final WikiTab? tab;
  final Entry? tool;
  bool get switcher => tab == null && tool == null;
  String get id => tab?.name ?? tool?.path ?? 'pages';
  String get label => tab?.title ?? tool?.label ?? '切换页面';
  String get shortLabel =>
      tab?.title ??
      switch (tool?.path) {
        '/tools/gpa' => '绩点',
        '/study/grades' => '成绩',
        '/study/credits' => '进度',
        '/study/status' => '方案',
        '/tools/contests' => '竞赛',
        '/tools/times' => '作息',
        '/services/second-class' => '二课',
        '/tools/dorm' => '宿舍',
        '/services/laundry' => '洗衣',
        '/services/notices' => '通知',
        '/tools/countdown' => '倒计时',
        '/navigation' => '导航',
        null => '切换',
        _ => label,
      };
  String get identifier =>
      tab == null ? 'wiki-entry-$id' : 'wiki-tab-${tab!.index}';
  IconData get icon => tab?.icon ?? tool?.icon ?? Icons.apps_rounded;
  IconData get selectedIcon => tab?.activeIcon ?? icon;
}

class DockOrder {
  const DockOrder()
    : ids = const ['home', 'wallet', 'schedule', 'campus', 'profile'];
  static const _oldDefault = ['home', 'schedule', 'campus', 'profile'];
  DockOrder._(Iterable<String> ordered) : ids = List.unmodifiable(ordered);
  final List<String> ids;
  static const limit = 5;
  static final Map<String, DockItem> catalog = Map.unmodifiable({
    for (final tab in WikiTab.values) tab.name: DockItem.page(tab),
    for (final tool in [...homeTools.values.expand((a) => a), ...extraTools])
      tool.path: DockItem.shortcut(tool),
  });

  factory DockOrder.restore(Object? value, {bool legacy = false}) {
    if (value is! List) return const DockOrder();
    // Upgrade only an untouched four-tab layout. A saved removal in the new
    // editor is intentional and must survive restarting the app.
    if (legacy &&
        value.length == _oldDefault.length &&
        _oldDefault.indexed.every((e) => value[e.$1] == e.$2))
      return const DockOrder();
    final first = value
        .whereType<String>()
        .map(currentToolPath)
        .where(catalog.containsKey)
        .toSet()
        .take(limit);
    return first.isEmpty ? const DockOrder() : DockOrder._(first);
  }
  // The four core pages need a fallback. Wallet can be removed completely.
  List<WikiTab> get hidden => [
    for (final t in WikiTab.values)
      if (t != WikiTab.wallet && !ids.contains(t.name)) t,
  ];
  List<DockItem> get slots => [
    for (final id in ids) catalog[id]!,
    if (hidden.isNotEmpty) const DockItem.switcher(),
  ];

  int indexOf(WikiTab tab) {
    final i = ids.indexOf(tab.name);
    return i < 0 ? ids.length : i;
  }

  DockOrder add(String id) {
    if (ids.length >= limit || ids.contains(id) || !catalog.containsKey(id))
      return this;
    final next = ids.toList()
      ..insert(id == WikiTab.wallet.name ? 1 : ids.length, id);
    return DockOrder._(next);
  }

  DockOrder remove(String id) =>
      ids.length <= 1 ? this : DockOrder._(ids.where((s) => s != id));
  DockOrder move(int from, int to) {
    final next = ids.toList();
    next.insert(to, next.removeAt(from));
    return DockOrder._(next);
  }

  DockOrder replace(int index, String id) {
    if (!catalog.containsKey(id) || ids.contains(id)) return this;
    final next = ids.toList()..[index] = id;
    return DockOrder._(next);
  }
}
