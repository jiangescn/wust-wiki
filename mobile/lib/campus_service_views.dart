import 'responsive_layout.dart';

import 'package:flutter/material.dart';

import 'wiki_motion.dart';

import 'academic.dart' show Json;
import 'archive_motion.dart';
import 'blog_surface.dart';
import 'expressive.dart';
import 'laundry_categories.dart';
import 'laundry_follow.dart';

String _label(Object? value) =>
    value is String || value is num ? '$value'.trim() : '';

class LibraryCirculation extends StatefulWidget {
  const LibraryCirculation({
    required this.current,
    required this.dueSoon,
    required this.onMore,
    super.key,
  });

  final Json current, dueSoon;
  final ValueChanged<bool> onMore;

  @override
  State<LibraryCirculation> createState() => _LibraryCirculationState();
}

class _LibraryCirculationState extends State<LibraryCirculation> {
  bool _dueOnly = false;

  @override
  Widget build(BuildContext context) {
    final page = _dueOnly ? widget.dueSoon : widget.current;
    final items = (page['items'] as List).whereType<Json>().toList();
    final more =
        page['currentPage'] is int &&
        page['totalPage'] is int &&
        (page['currentPage'] as int) < (page['totalPage'] as int);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(
              value: false,
              label: ArchiveText('借阅中 ${widget.current['total']}'),
            ),
            ButtonSegment(
              value: true,
              label: ArchiveText('即将到期 ${widget.dueSoon['total']}'),
            ),
          ],
          selected: {_dueOnly},
          onSelectionChanged: (selected) =>
              setState(() => _dueOnly = selected.single),
        ),
        const SizedBox(height: 12),
        LibraryLoanList(items, empty: _dueOnly ? '暂无即将到期的图书' : '暂无借阅'),
        if (more)
          TextButton(
            onPressed: () => widget.onMore(_dueOnly),
            child: const ArchiveText('查看全部'),
          ),
      ],
    );
  }
}

class LibraryLoanList extends StatelessWidget {
  const LibraryLoanList(this.items, {required this.empty, super.key});

  final List<Json> items;
  final String empty;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ContentReveal.sequence(
      items.isEmpty
          ? BlogPanel(
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: ArchiveText(
                    empty,
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                ),
              ),
              quiet: true,
              padding: EdgeInsets.zero,
            )
          : ExpressiveList(
              adaptive: true,
              children: [
                for (final (index, book) in items.indexed)
                  ArchivePart.staggered(
                    index,
                    child: ListTile(
                      leading: const BlogIcon(
                        Icons.menu_book_rounded,
                        hue: 178,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 5,
                      ),
                      title: ArchiveText(
                        _label(book['title']).isEmpty
                            ? '未命名图书'
                            : _label(book['title']),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_label(book['dueDate']).isNotEmpty)
                            ArchiveText(
                              '应还 ${_label(book['dueDate'])}',
                              style: TextStyle(
                                color: colors.onPrimaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          if (_label(book['author']).isNotEmpty ||
                              _label(book['location']).isNotEmpty)
                            ArchiveText(
                              [
                                if (_label(book['author']).isNotEmpty)
                                  _label(book['author']),
                                if (_label(book['location']).isNotEmpty)
                                  _label(book['location']),
                              ].join(' · '),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
      revision: (empty, items.length, items.firstOrNull?['title']),
    );
  }
}

class LibraryAccount extends StatelessWidget {
  const LibraryAccount(this.stats, {super.key});

  final Json stats;

  @override
  Widget build(BuildContext context) {
    const labels = {
      'loanCount': '当前借阅',
      'fineSum': '欠费',
      'requestCount': '我的请求',
      'booklistCount': '我的书单',
    };
    final entries = labels.entries
        .where((entry) => _label(stats[entry.key]).isNotEmpty)
        .toList();
    return entries.isEmpty
        ? const BlogPanel(ArchiveText('暂无账户概览'), quiet: true)
        : ExpressiveList(
            adaptive: true,
            children: [
              for (final entry in entries)
                ListTile(
                  title: ArchiveText(entry.value),
                  trailing: ArchiveText(
                    _label(stats[entry.key]),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
            ],
          );
  }
}

class LaundryShops extends StatelessWidget {
  const LaundryShops(this.shops, {required this.onOpen, super.key});

  final List<Json> shops;
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return shops.isEmpty
        ? const BlogPanel(ArchiveText('附近暂无洗衣点'), quiet: true)
        : ExpressiveList(
            adaptive: true,
            children: [
              for (final (index, shop) in shops.indexed)
                ListTile(
                  leading: const BlogIcon(
                    Icons.local_laundry_service_rounded,
                    hue: 266,
                  ),
                  title: ArchiveText(_label(shop['name'])),
                  subtitle: shop['freeMachine'] == null
                      ? null
                      : ArchiveText(
                          '空闲 ${shop['freeMachine']} 台',
                          style: TextStyle(color: colors.onPrimaryContainer),
                        ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => onOpen(index),
                ),
            ],
          );
  }
}

class LaundryOrderCard extends StatelessWidget {
  const LaundryOrderCard({
    required this.title,
    required this.fields,
    this.onOpen,
    this.detail = false,
    super.key,
  });

  final String title;
  final Map<String, String> fields;
  final VoidCallback? onOpen;
  final bool detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = fields['状态'];
    final tag = status == null
        ? null
        : ArchiveText(
            status,
            style: theme.textTheme.labelLarge?.copyWith(
              color: status == '进行中'
                  ? theme.colorScheme.onPrimaryContainer
                  : theme.colorScheme.onSurfaceVariant,
            ),
          );
    if (!detail) {
      final summary = [
        fields['门店'],
        fields['程序'],
        if (fields['剩余时间'] case final remaining?)
          '剩余 $remaining'
        else
          fields['下单时间'] ?? fields['完成时间'],
      ].nonNulls.join(' · ');
      return BlogPanel(
        ListTile(
          title: ArchiveText(title),
          subtitle: summary.isEmpty ? null : ArchiveText(summary),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ?tag,
              if (onOpen != null) const Icon(Icons.chevron_right_rounded),
            ],
          ),
          onTap: onOpen,
        ),
        padding: EdgeInsets.zero,
        quiet: true,
      );
    }
    return BlogPanel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: ArchiveText(title, style: theme.textTheme.titleLarge),
              ),
              ?tag,
            ],
          ),
          ...WikiResultRows.group(context, [
            for (final key in ['门店', '程序', '下单时间', '完成时间', '预计完成', '剩余时间'])
              if (fields[key] case final value?)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ArchiveText(
                        key,
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: ArchiveText(value, textAlign: TextAlign.end),
                      ),
                    ],
                  ),
                ),
          ]),
        ],
      ),
      quiet: true,
    );
  }
}

class LaundryMachines extends StatefulWidget {
  const LaundryMachines(
    this.devices, {
    required this.shopName,
    this.shopId = '',
    this.inventory = const [],
    this.filter = '',
    this.onFilterChanged,
    super.key,
  });

  final List<Json> devices;
  final String shopId, shopName, filter;
  final List<Json> inventory;
  final ValueChanged<String>? onFilterChanged;

  @override
  State<LaundryMachines> createState() => _LaundryMachinesState();
}

class _LaundryMachinesState extends State<LaundryMachines> {
  late final _filter = TextEditingController(text: widget.filter);
  int _selection = 0;

  static String _normalize(String value) => normalizeLaundryFilter(value);

  void _filterChanged(String value) {
    setState(() {});
    widget.onFilterChanged?.call(value.trim());
  }

  void _selectFilter(String value) {
    if (_filter.text != value) _selection++;
    _filter.text = value;
    FocusScope.of(context).unfocus();
    _filterChanged(value);
  }

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final input = _normalize(_filter.text);
    final devices = widget.devices
        .where((device) => matchesLaundryFilter(_label(device['name']), input))
        .toList();
    final areas = laundryAreas(widget.shopId, [
      ...widget.inventory,
      ...widget.devices,
    ]);
    final buildings = [
      for (final area in areas)
        for (final number in area.buildings) '${area.key}$number楼',
    ];
    final wings = [
      for (final wing in ['南', '北'])
        if (input.startsWith(wing) ||
            areas.any((area) => area.key == wing) ||
            widget.devices.any(
              (device) => _normalize(_label(device['name'])).startsWith(wing),
            ))
          '${wing}楼',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.shopName.isNotEmpty)
          ArchiveText(
            widget.shopName,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        const SizedBox(height: 12),
        Semantics(
          container: true,
          child: TextField(
            controller: _filter,
            onChanged: _filterChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: '搜索楼栋、楼层或机号',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: input.isEmpty
                  ? null
                  : IconButton(
                      tooltip: '清空筛选',
                      onPressed: () => _selectFilter(''),
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
          ),
        ),
        if (wings.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 8,
              children: [
                if (buildings.isNotEmpty)
                  PopupMenuButton<String>(
                    popUpAnimationStyle: WikiMotion.menuStyle(context),
                    tooltip: '选择楼栋',
                    onSelected: _selectFilter,
                    itemBuilder: (_) => [
                      for (final building in buildings)
                        CheckedPopupMenuItem(
                          value: building,
                          checked:
                              laundryFilterKey(_filter.text) ==
                              laundryFilterKey(building),
                          child: ArchiveText(building),
                        ),
                    ],
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ArchiveText(
                            '选楼栋',
                            style: TextStyle(
                              color: colors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Icon(
                            Icons.arrow_drop_down,
                            color: colors.primary,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
                for (final (label, value) in [
                  ('全部', ''),
                  for (final wing in wings) (wing, wing),
                ])
                  ChoiceChip(
                    label: ArchiveText(label),
                    selected: input == _normalize(value),
                    onSelected: (_) => _selectFilter(value),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 10),
        ArchiveBatch(
          revision: _selection,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ArchiveText(
                devices.isNotEmpty
                    ? '${devices.length} 台空闲'
                    : input.isEmpty
                    ? '暂无空闲洗衣机'
                    : '当前范围暂无空闲洗衣机',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: colors.onPrimaryContainer,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (devices.isNotEmpty) ...[
                const SizedBox(height: 14),
                LayoutBuilder(
                  builder: (context, bounds) {
                    const gap = 8.0;
                    final columns = WikiPageWidth.tablet(context)
                        ? (bounds.maxWidth /
                                  (MediaQuery.textScalerOf(context).scale(16) *
                                      12))
                              .floor()
                              .clamp(2, 6)
                        : MediaQuery.textScalerOf(context).scale(16) > 23
                        ? 1
                        : bounds.maxWidth >= 510
                        ? 3
                        : 2;
                    final width =
                        (bounds.maxWidth - (columns - 1) * gap) / columns - .01;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final device in devices)
                          SizedBox(
                            width: width,
                            child: BlogPanel(
                              ArchiveText(
                                _label(device['name']),
                                style: theme.textTheme.titleMedium,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 13,
                              ),
                              quiet: true,
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
