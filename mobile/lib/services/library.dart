import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../blog_surface.dart';
import '../expressive.dart';
import '../json_types.dart';
import '../school_service_result.dart' as service;
import 'field_label.dart';

List<Widget>? librarySections(
  String resource,
  Json result, {
  required Json options,
  required ValueChanged<Json> onAction,
  Widget? pagination,
}) {
  final page = service.record(result['page']);
  if (resource == 'library') {
    final circulation = service.record(result['circulation']);
    if (circulation.isEmpty) return null;
    return [
      LibraryCirculation(
        current: service.record(circulation['current']),
        dueSoon: service.record(circulation['dueSoon']),
        onMore: (dueOnly) => onAction({
          'label': dueOnly ? '即将到期' : '当前借阅',
          'resource': 'library-loans',
          'options': {'kind': dueOnly ? 'overdue' : 'current'},
        }),
      ),
    ];
  }
  if (resource == 'library-profile' && result['statistics'] is Map) {
    return [LibraryAccount(service.record(result['statistics']))];
  }
  if (resource == 'library-loans' && page['items'] is List) {
    return [
      LibraryLoanList(
        service.records(page['items']),
        empty: options['kind'] == 'overdue' ? '暂无即将到期的图书' : '暂无借阅',
      ),
      if (pagination != null) pagination,
    ];
  }

  return null;
}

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
                        fieldLabel(book['title']).isEmpty
                            ? '未命名图书'
                            : fieldLabel(book['title']),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (fieldLabel(book['dueDate']).isNotEmpty)
                            ArchiveText(
                              '应还 ${fieldLabel(book['dueDate'])}',
                              style: TextStyle(
                                color: colors.onPrimaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          if (fieldLabel(book['author']).isNotEmpty ||
                              fieldLabel(book['location']).isNotEmpty)
                            ArchiveText(
                              [
                                if (fieldLabel(book['author']).isNotEmpty)
                                  fieldLabel(book['author']),
                                if (fieldLabel(book['location']).isNotEmpty)
                                  fieldLabel(book['location']),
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
        .where((entry) => fieldLabel(stats[entry.key]).isNotEmpty)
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
                    fieldLabel(stats[entry.key]),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
            ],
          );
  }
}
