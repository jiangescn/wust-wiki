part of 'wiki_design.dart';

enum WalletPanel {
  balance('一卡通余额'),
  electricity('宿舍电费'),
  report('消费看板');

  const WalletPanel(this.title);
  final String title;
  String get area => 'wallet:$name';

  AreaColors colors(WikiDesign design, ColorScheme scheme, Color fill) {
    final parent = this == electricity
        ? design.style(ColorZone.lists)
        : design.style(
            WikiDesign.tool('/services/campus-card'),
            parent: ColorZone.life,
          );
    return design.style(area).inheriting(parent).resolve(scheme, fill: fill);
  }
}

enum WalletField {
  badge(WalletPanel.balance, '卡片图标'),
  accounts(WalletPanel.balance, '子账户余额'),
  address(WalletPanel.electricity, '宿舍地址'),
  trend(WalletPanel.report, '收支趋势'),
  composition(WalletPanel.report, '分类构成'),
  comparison(WalletPanel.report, '各期对比'),
  ranking(WalletPanel.report, '单笔排行');

  const WalletField(this.panel, this.label);
  final WalletPanel panel;
  final String label;
}

/// These preferences contain display choices only. Addresses, account details,
/// card sessions and report data must never become appearance settings.
class WalletLayout {
  const WalletLayout({
    this.order = WalletPanel.values,
    this.hidden = const {},
    this.excluded = const {WalletField.accounts},
  });

  final List<WalletPanel> order;
  final Set<WalletPanel> hidden;
  final Set<WalletField> excluded;
  bool shows(WalletPanel panel) => !hidden.contains(panel);
  bool includes(WalletField field) => !excluded.contains(field);
  List<WalletPanel> get visible => order.where(shows).toList();

  WalletLayout move(int from, int to) {
    final items = order.toList();
    items.insert(to, items.removeAt(from));
    return WalletLayout(
      order: List.unmodifiable(items),
      hidden: hidden,
      excluded: excluded,
    );
  }

  WalletLayout toggle(WalletPanel panel) {
    final next = hidden.toSet();
    if (!next.add(panel)) next.remove(panel);
    return WalletLayout(
      order: order,
      hidden: Set.unmodifiable(next),
      excluded: excluded,
    );
  }

  WalletLayout toggleField(WalletField field) {
    final next = excluded.toSet();
    if (!next.add(field)) next.remove(field);
    return WalletLayout(
      order: order,
      hidden: hidden,
      excluded: Set.unmodifiable(next),
    );
  }

  Map<String, Object> toJson() => {
    'order': [for (final panel in order) panel.name],
    'hidden': [for (final panel in hidden) panel.name],
    'fields': {
      for (final field in WalletField.values) field.name: includes(field),
    },
  };

  factory WalletLayout.restore(Object? raw) {
    const defaults = WalletLayout();
    if (raw is! Map) return defaults;
    final order = raw['order'], hidden = raw['hidden'], fields = raw['fields'];
    final panels = {for (final panel in WalletPanel.values) panel.name: panel};
    return WalletLayout(
      order: List.unmodifiable(<WalletPanel>{
        if (order is List)
          for (final key in order)
            if (panels[key] case final panel?) panel,
        ...WalletPanel.values,
      }),
      hidden: Set.unmodifiable(<WalletPanel>{
        if (hidden is List)
          for (final panel in WalletPanel.values)
            if (hidden.contains(panel.name)) panel,
      }),
      excluded: Set.unmodifiable(<WalletField>{
        for (final field in WalletField.values)
          if (fields is Map && fields[field.name] is bool
              ? fields[field.name] == false
              : !defaults.includes(field))
            field,
      }),
    );
  }
}
