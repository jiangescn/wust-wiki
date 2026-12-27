import 'package:flutter/material.dart';

import 'archive_motion.dart';
import 'balanced_text.dart';
import 'navigation_catalog.dart';
import 'wiki_dock.dart';
import 'wiki_motion.dart';
import 'wiki_style.dart';
import 'wiki_glass.dart';

/// Uses the live dock, with isolated selection so trying a shortcut neither
/// opens a route nor leaves this page.
class DockSample extends StatefulWidget {
  const DockSample({super.key, this.focus});
  final Object? focus;
  @override
  State<DockSample> createState() => _DockSampleState();
}

class _DockSampleState extends State<DockSample> {
  String? selected;
  @override
  Widget build(BuildContext context) {
    final slots = context.design.dock.slots;
    final index = slots.indexWhere(
      (s) => selected == null
          ? WikiDesign.dockZone(s) == widget.focus
          : s.id == selected,
    );
    return MediaQuery.removePadding(
      context: context,
      removeBottom: true,
      child: WikiDock(
        index: index < 0 ? 0 : index,
        preview: true,
        onSelected: (i) => setState(() => selected = slots[i].id),
      ),
    );
  }
}

class DockEditor extends StatelessWidget {
  const DockEditor({
    super.key,
    required this.design,
    required this.theme,
    required this.onChanged,
    this.showSample = true,
  });
  final WikiDesign design;
  final ThemeData theme;
  final ValueChanged<WikiDesign> onChanged;
  final bool showSample;
  DockOrder get order => design.dock;

  void setOrder(DockOrder next) => onChanged(design.copyWith(dock: next));

  Future<void> choose(BuildContext context, [int? index]) async {
    final old = index == null ? null : DockOrder.catalog[order.ids[index]]!;
    final id = await showWikiSheet<String>(context, (context) {
      final text = Theme.of(context).textTheme;
      final c = Theme.of(context).colorScheme;
      final groups = <String, Iterable<String>>{
        '主页面': WikiTab.values.map((t) => t.name),
        for (final group in homeTools.entries)
          group.key.title: group.value.map((e) => e.path),
        '其他': extraTools.map((e) => e.path),
      };
      return SafeArea(
        top: false,
        child: FractionallySizedBox(
          heightFactor: .78,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 0, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: BalancedText(
                        old == null ? '添加到底栏' : '替换“${old.label}”',
                        style: text.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: '关闭',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                  children: [
                    for (final g in groups.entries)
                      if (g.value.any((id) => !order.ids.contains(id))) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                          child: ArchiveText(
                            g.key,
                            style: text.labelLarge?.copyWith(color: c.primary),
                          ),
                        ),
                        for (final id in g.value)
                          if (!order.ids.contains(id))
                            ListTile(
                              key: ValueKey('dock-option-$id'),
                              leading: Icon(DockOrder.catalog[id]!.icon),
                              title: BalancedText(DockOrder.catalog[id]!.label),
                              subtitle: id == WikiTab.wallet.name
                                  ? const BalancedText('余额、宿舍电费和消费看板')
                                  : null,
                              trailing: Icon(
                                old == null
                                    ? Icons.add_rounded
                                    : Icons.swap_horiz_rounded,
                                color: c.primary,
                              ),
                              onTap: () => Navigator.pop(context, id),
                            ),
                      ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
    if (!context.mounted || id == null) return;
    setOrder(index == null ? order.add(id) : order.replace(index, id));
  }

  Widget row(BuildContext context, int i) {
    final id = order.ids[i];
    final item = DockOrder.catalog[id]!;
    final c = Theme.of(context).colorScheme;
    return Material(
      key: ValueKey('dock-item-$id'),
      color: c.surfaceContainerLow,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          IconButton(
            key: ValueKey('dock-remove-$id'),
            tooltip: '移除${item.label}',
            icon: const Icon(Icons.remove_circle_outline_rounded),
            onPressed: order.ids.length > 1
                ? () => setOrder(order.remove(id))
                : null,
          ),
          Expanded(
            child: InkWell(
              key: ValueKey('dock-replace-$id'),
              onTap: () => choose(context, i),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Row(
                  children: [
                    Icon(item.icon, color: c.primary, size: 22),
                    const SizedBox(width: 10),
                    Expanded(child: BalancedText(item.label)),
                  ],
                ),
              ),
            ),
          ),
          ReorderableDragStartListener(
            index: i,
            key: ValueKey('dock-drag-$id'),
            child: Semantics(
              label: '调整${item.label}顺序',
              onDecrease: i > 0 ? () => setOrder(order.move(i, i - 1)) : null,
              onIncrease: i < order.ids.length - 1
                  ? () => setOrder(order.move(i, i + 1))
                  : null,
              child: const SizedBox.square(
                dimension: 52,
                child: Icon(Icons.drag_handle_rounded),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final size = order.ids.length;
    return Column(
      children: [
        if (showSample)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Material(
              color: theme.scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(22),
              clipBehavior: WikiStyle.glass(context, GlassArea.dock)
                  ? Clip.none
                  : Clip.antiAlias,
              child: Theme(
                data: theme,
                child: WikiStyle(
                  look: WikiStyle.of(context),
                  design: design,
                  child: const DockSample(),
                ),
              ),
            ),
          ),
        Expanded(
          child: ReorderableListView.builder(
            key: const PageStorageKey('design-dock'),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            buildDefaultDragHandles: false,
            header: Row(
              children: [
                Expanded(
                  child: BalancedText(
                    '点按替换，拖动排序',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                Text(
                  '$size / ${DockOrder.limit}',
                  style: TextStyle(color: c.primary),
                ),
                IconButton(
                  tooltip: '恢复默认底栏',
                  key: const ValueKey('dock-reset'),
                  onPressed: () => setOrder(const DockOrder()),
                  icon: const Icon(Icons.undo_rounded),
                ),
              ],
            ),
            onReorderItem: (from, to) => setOrder(order.move(from, to)),
            itemCount: size,
            itemBuilder: (context, i) => Padding(
              key: ValueKey(order.ids[i]),
              padding: const EdgeInsets.only(bottom: 5),
              child: row(context, i),
            ),
            footer: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (size < DockOrder.limit)
                  FilledButton.tonalIcon(
                    key: const ValueKey('dock-add'),
                    onPressed: () => choose(context),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('添加功能'),
                  ),
                const SizedBox(height: 8),
                wikiSwitchTile(
                  context,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  title: const BalancedText('底栏显示文字'),
                  value: design.navLabels,
                  onChanged: (v) => onChanged(design.copyWith(navLabels: v)),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: BalancedText(
                    order.hidden.isEmpty
                        ? '移出的首页、课表、校园和个人可从“切换”打开。'
                        : '“切换”里有${order.hidden.map((t) => t.title).join('、')}。',
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: c.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
