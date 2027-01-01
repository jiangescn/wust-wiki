import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../balanced_text.dart';
import '../blog_surface.dart';
import '../json_types.dart';
import '../navigation_directory.dart';
import '../responsive_layout.dart';
import '../wiki_motion.dart';
import 'controls.dart';

class StudyDirectory extends StatefulWidget {
  const StudyDirectory(this.data, this.path, {required this.open, super.key});
  final Json data;
  final String path;
  final void Function(String path, String title) open;
  @override
  State<StudyDirectory> createState() => _StudyDirectoryState();
}

class _StudyDirectoryState extends State<StudyDirectory> {
  String query = '', year = '2025', level = '';
  final searchText = TextEditingController();

  @override
  void dispose() {
    searchText.dispose();
    super.dispose();
  }

  Widget search(String hint) => directorySearch(
    hint,
    searchText,
    onChanged: (value) => setState(() => query = value),
  );
  bool matches(Object? value) => value.toString().toLowerCase().contains(query);

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final contests =
        widget.path == '/tools/contests' || widget.path == '/study/contest';
    final List<Json> records =
        (contests ? d['contests'][year] : d['curricula']['records'])
            .cast<Json>();
    final visible = records
        .where(
          (r) => matches(
            contests
                ? [r['name'], r['organizers'], r['host'], r['audience']]
                : [r['program'], r['college'], r['level']],
          ),
        )
        .where((r) => !contests || level.isEmpty || r['level'] == level)
        .toList();
    final resultRows = WikiResultRows(context, visible.length, maxColumns: 3);
    final field = search(contests ? '竞赛名称或主办单位' : '搜索专业或学院');
    return ContentReveal.sequence(
      WikiSearchView(
        filter: (query, year, level),
        header: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: !contests
                  ? field
                  : WikiSections(
                      searchFilters: true,
                      compactGap: 8,
                      first: field,
                      second: Row(
                        children: [
                          Expanded(
                            child: toolSelect(
                              context,
                              year,
                              {'2025': '2025 年目录', '2024': '2024 年目录'},
                              (v) => setState(() {
                                year = v;
                                level = '';
                              }),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: toolSelect(context, level, {
                              '': '全部类别',
                              for (final r in records)
                                r['level']: '${r['level']} 类',
                            }, (v) => setState(() => level = v)),
                          ),
                        ],
                      ),
                    ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                child: ContentReveal(
                  Text(
                    '共 ${visible.length} 项',
                    style: TextStyle(
                      color: blogTint(context, 220),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  axis: ArchiveRevealAxis.horizontal,
                  revision: (year, level),
                ),
              ),
            ),
          ],
        ),
        slivers: [
          if (visible.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: ArchivePart.staggered(
                  0,
                  child: const ArchiveText('没有符合条件的条目'),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
              sliver: SliverList.separated(
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemCount: resultRows.length,
                itemBuilder: (_, row) => resultRows.row(row, (i) {
                  final r = visible[i];
                  if (contests)
                    return ArchivePart.staggered(
                      i,
                      child: BlogPanel(
                        ListTile(
                          title: ArchiveText(
                            r['name'],
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: ArchiveText(
                            (r['organizers'] as List).join('、'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: ArchiveText(
                            '${r['level']} 类',
                            style: TextStyle(color: blogTint(context, 32)),
                          ),
                          onTap: () => showWikiSheet<void>(
                            context,
                            (sheetContext) => SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  ArchiveText(
                                    r['name'],
                                    style: Theme.of(sheetContext)
                                        .textTheme
                                        .titleLarge,
                                  ),
                                  for (final (label, value) in [
                                    ('类别', '${r['level']} 类'),
                                    (
                                      '主办单位',
                                      (r['organizers'] as List).join('、'),
                                    ),
                                    ('承办单位', r['host']),
                                    ('参赛对象', r['audience']),
                                  ])
                                    if (value is String &&
                                        value.trim().isNotEmpty)
                                      ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        title: ArchiveText(label),
                                        subtitle: SelectableText(value),
                                      ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        padding: EdgeInsets.zero,
                        hue: 32,
                        quiet: true,
                      ),
                    );
                  return ArchivePart.staggered(
                    i,
                    child: BlogPanel(
                      ExpansionTile(
                        key: PageStorageKey((
                          r['college'],
                          r['program'],
                          r['level'],
                        )),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        collapsedShape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        backgroundColor: blogTint(
                          context,
                          265,
                        ).withValues(alpha: .07),
                        textColor: blogTint(context, 265),
                        iconColor: blogTint(context, 265),
                        expansionAnimationStyle:
                            MediaQuery.disableAnimationsOf(context)
                            ? AnimationStyle.noAnimation
                            : const AnimationStyle(
                                duration: Duration(milliseconds: 420),
                                curve: Curves.easeOutCubic,
                                reverseCurve: Curves.easeInCubic,
                              ),
                        leading: const BlogIcon(
                          Icons.school_outlined,
                          hue: 265,
                        ),
                        title: BalancedText(r['program']),
                        subtitle: BalancedText(
                          '${r['college']} · ${r['level']}',
                        ),
                        children: [
                          ListTile(
                            title: ArchiveText(r['status'] ?? ''),
                            trailing: (r['note'] ?? '').isEmpty
                                ? null
                                : IconButton(
                                    tooltip: '来源说明',
                                    icon: const Icon(
                                      Icons.info_outline,
                                      size: 20,
                                    ),
                                    onPressed: () => showWikiDialog<void>(
                                      context,
                                      (ctx) => AlertDialog(
                                        title: const ArchiveText('来源说明'),
                                        content: SingleChildScrollView(
                                          child: SelectableText(r['note']),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.pop(ctx),
                                            child: const ArchiveText('关闭'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                          ),
                          for (final doc in r['documents'])
                            ListTile(
                              leading: const Icon(Icons.description_outlined),
                              title: BalancedText(doc['title']),
                              onTap: () =>
                                  widget.open(doc['url'], doc['title']),
                            ),
                          for (final s in r['sources'])
                            ListTile(
                              title: const ArchiveText('学院来源'),
                              subtitle: ArchiveText(Uri.tryParse(s)?.host ?? s),
                              trailing: const Icon(Icons.open_in_new, size: 18),
                              onTap: () => widget.open(s, '学院来源'),
                            ),
                        ],
                      ),
                      padding: EdgeInsets.zero,
                      quiet: true,
                      hue: 265,
                    ),
                  );
                }),
              ),
            ),
        ],
      ),
      revision: (year, level),
    );
  }
}
