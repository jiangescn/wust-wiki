import 'responsive_layout.dart';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'json_types.dart';
import 'archive_motion.dart';
import 'balanced_text.dart';
import 'blog_surface.dart';
import 'expressive.dart';
import 'wiki_style.dart';

Widget directorySearch(
  String hint,
  TextEditingController searchText, {
  ValueChanged<String>? onChanged,
  bool embedded = false,
}) => TextField(
  controller: searchText,
  decoration: InputDecoration(
    prefixIcon: const Icon(Icons.search),
    labelText: hint,
    isDense: embedded ? true : null,
    suffixIcon: searchText.text.isEmpty
        ? null
        : IconButton(
            tooltip: '清空搜索',
            icon: const Icon(Icons.close),
            onPressed: () {
              searchText.clear();
              onChanged?.call('');
            },
          ),
  ),
  onChanged: (value) => onChanged?.call(value.trim().toLowerCase()),
);

/// Share ranking, icons and destinations with the standalone navigation page.
/// The caller owns the text so the query survives a change in window size.
class WikiNavigationDirectory extends StatelessWidget {
  const WikiNavigationDirectory({
    required this.data,
    required this.controller,
    required this.onOpen,
    this.embedded = false,
    this.bottomSpace = 0,
    super.key,
  });

  final Json data;
  final TextEditingController controller;
  final void Function(String, String) onOpen;
  final bool embedded;
  final double bottomSpace;

  @override
  Widget build(
    BuildContext context,
  ) => ValueListenableBuilder<TextEditingValue>(
    valueListenable: controller,
    builder: (context, value, _) {
      final query = value.text.trim().toLowerCase();
      bool matches(Object? candidate) =>
          candidate.toString().toLowerCase().contains(query);
      final catalog = data['navigationIcons'] as Json;
      final categoryIcons = catalog['categoryIcons'] as Json;
      final icons = catalog['assets'] as Json;
      final groups = <(Json, List<Json>)>[];
      final shortcuts = (data['shortcuts'] as List? ?? const [])
          .cast<Json>()
          .where(
            (link) =>
                query.length >= 2 && matches([link['title'], link['keywords']]),
          )
          .toList();
      if (shortcuts.isNotEmpty) {
        groups.add(({'title': '常用查询', 'icon': 'search'}, shortcuts));
      }
      final promoted = shortcuts
          .map((link) => (link['url'] as String).split('#').first)
          .toSet();
      for (final group in (data['navigation'] as List).cast<Json>()) {
        final matching = (group['links'] as List)
            .cast<Json>()
            .where(
              (link) =>
                  !promoted.contains(link['url']) &&
                  matches([
                    link['title'],
                    link['description'],
                    group['title'],
                    link['keywords'],
                  ]),
            )
            .toList();
        if (matching.isNotEmpty) groups.add((group, matching));
      }

      Widget icon(String? name, {bool tile = false}) {
        final tint = blogTint(context, 220);
        final key = (name ?? 'compass').replaceFirst('lucide:', '');
        final svg = icons[key] as String?;
        final glyph = svg == null
            ? Icon(Icons.explore_outlined, size: 20, color: tint)
            : SvgPicture.string(
                svg,
                width: 20,
                height: 20,
                colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
                excludeFromSemantics: true,
              );
        if (!tile) return glyph;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: WikiStyle.classic(context)
                ? Theme.of(context).colorScheme.primary.withValues(alpha: .1)
                : Theme.of(context).colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(
              WikiStyle.classic(context) ? 12 : 18,
            ),
          ),
          child: Padding(padding: const EdgeInsets.all(8), child: glyph),
        );
      }

      return WikiSearchView(
        filter: query,
        header: Padding(
          padding: embedded
              ? const EdgeInsets.fromLTRB(4, 0, 16, 14)
              : const EdgeInsets.all(12),
          child: directorySearch('搜索导航', controller, embedded: embedded),
        ),
        slivers: [
          if (groups.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: ArchiveText('没有符合条件的条目')),
            )
          else
            SliverPadding(
              padding: embedded
                  ? EdgeInsets.fromLTRB(4, 0, 16, 22 + bottomSpace)
                  : const EdgeInsets.fromLTRB(12, 0, 12, 16),
              sliver: SliverList.builder(
                itemCount: groups.length,
                itemBuilder: (context, index) {
                  final (group, links) = groups[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
                          child: Row(
                            children: [
                              icon(
                                (categoryIcons[group['id']] ?? group['icon'])
                                    as String?,
                              ),
                              const SizedBox(width: 8),
                              ArchiveText(
                                group['title'] as String,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ],
                          ),
                        ),
                        ExpressiveList(
                          adaptive: !embedded,
                          children: [
                            for (final link in links)
                              ListTile(
                                leading: icon(
                                  link['icon'] as String?,
                                  tile: true,
                                ),
                                title: BalancedText(link['title'] as String),
                                subtitle:
                                    (link['description'] as String? ?? '')
                                        .isEmpty
                                    ? null
                                    : ArchiveText(
                                        link['description'] as String,
                                      ),
                                trailing: Icon(
                                  Uri.parse(link['url'] as String).hasScheme
                                      ? Icons.north_east_rounded
                                      : Icons.chevron_right_rounded,
                                  size: 17,
                                ),
                                onTap: () {
                                  FocusScope.of(context).unfocus();
                                  onOpen(link['url'], link['title']);
                                },
                              ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      );
    },
  );
}
