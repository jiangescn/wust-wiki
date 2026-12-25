import 'balanced_text.dart';
import 'package:flutter/material.dart';

import 'academic.dart';
import 'delayed_loading.dart';
import 'archive_motion.dart';
import 'blog_surface.dart';
import 'expressive.dart';
import 'wiki_glass.dart';
import 'wiki_style.dart';
import 'wiki_page.dart';

enum _Topic {
  campus('校园', '校园指南', '/campus'),
  study('学习', '学业服务', '/study'),
  life('生活', '校园生活', '/life'),
  coder('Coder', '技术交流', '/coder'),
  about('关于', '站点资料', '');

  const _Topic(this.label, this.heading, this.path);
  final String label, heading, path;

  bool includes(String route) => this == about
      ? !_Topic.values.any((topic) => topic != about && topic.includes(route))
      : route == path || route.startsWith('$path/');
}

class CampusDirectory extends StatefulWidget {
  const CampusDirectory({
    required this.controller,
    this.bottomSpace = 0,
    required this.onOpen,
    super.key,
  });

  final ScrollController controller;
  final double bottomSpace;
  final ValueChanged<Entry> onOpen;

  @override
  State<CampusDirectory> createState() => _CampusDirectoryState();
}

class _CampusDirectoryState extends State<CampusDirectory> {
  _Topic? selected;

  Entry entry(String path, String title) => (
    path: path,
    label: title,
    icon: switch (path) {
      '/campus/accommodation' => Icons.apartment_rounded,
      '/campus/enrollment' => Icons.assignment_turned_in_rounded,
      '/campus/anti-fraud' => Icons.shield_rounded,
      '/campus/apps' => Icons.apps_rounded,
      '/campus/anecdote' => Icons.mood_rounded,
      '/campus/map' => Icons.map_rounded,
      '/life/delivery' => Icons.inventory_2_rounded,
      '/life/food' => Icons.restaurant_rounded,
      '/life/groups' => Icons.groups_rounded,
      '/coder' => Icons.code_rounded,
      '/coder/blog' => Icons.edit_note_rounded,
      '/study/curriculum' => Icons.calendar_month_outlined,
      '/study/grades' => Icons.bar_chart_outlined,
      '/study/course-grade-stats' => Icons.query_stats_outlined,
      '/study/contest' => Icons.emoji_events_outlined,
      '/life/nearby' => Icons.map_outlined,
      _ => Icons.article_outlined,
    },
  );

  void select(_Topic? topic) {
    if (topic == selected) return;
    if (widget.controller.hasClients) widget.controller.jumpTo(0);
    setState(() => selected = topic);
  }

  // The icon is already part of each card. Omit decorative emoji-only subtitles.
  String description(Json item) {
    final value = (item['description'] as String?)?.trim() ?? '';
    return RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(value) ? value : '';
  }

  Widget cards(List<Json> items) => LayoutBuilder(
    builder: (context, bounds) {
      if (WikiStyle.classic(context)) {
        const gap = 10.0;
        final columns =
            bounds.maxWidth < 290 ||
                MediaQuery.textScalerOf(context).scale(16) > 22
            ? 1
            : bounds.maxWidth >= 620
            ? 3
            : 2;
        final width = (bounds.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (index, item) in items.indexed)
              SizedBox(
                width: width,
                child: ArchivePart.staggered(
                  index,
                  child: _ClassicCampusCard(
                    entry: entry(item['to'], item['title']),
                    description: context.design.showCampusDescriptions
                        ? description(item)
                        : '',
                    illustration: item['icon'],
                    onTap: () =>
                        widget.onOpen(entry(item['to'], item['title'])),
                  ),
                ),
              ),
          ],
        );
      }
      final wide =
          bounds.maxWidth >= 680 &&
          MediaQuery.textScalerOf(context).scale(16) <= 22;
      Widget item(int index) {
        final data = items[index];
        final destination = entry(data['to'], data['title']);
        return ArchivePart.staggered(
          index,
          child: _CampusCard(
            entry: destination,
            description: context.design.showCampusDescriptions
                ? description(data)
                : '',
            onTap: () => widget.onOpen(destination),
          ),
        );
      }

      final c = Theme.of(context).colorScheme;
      final paper = context.design.resolve(
        ColorZone.campusCards,
        c,
        fill: c.panel,
      );
      if (!wide)
        return ExpressiveList(
          zone: ColorZone.campusCards,
          children: List.generate(items.length, item),
        );
      return Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (var index = 0; index < items.length; index++)
            SizedBox(
              width: (bounds.maxWidth - 6) / 2,
              child: Material(
                color: paper.fill,
                borderRadius: BorderRadius.circular(22),
                clipBehavior: Clip.antiAlias,
                child: AreaContent(paper, child: item(index)),
              ),
            ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final classic = WikiStyle.classic(context);
    final filter = context.design.resolve(
      ColorZone.filters,
      colors,
      fill: classic ? colors.surface : colors.surfaceContainerHigh,
    );
    final selectedFill = classic && !filter.accentChanged
        ? colors.primaryContainer
        : filter.accentChanged &&
              contrastRatio(filter.accent, filter.fill) < 1.5
        ? filter.ink
        : filter.accent;
    final topics = selected == null
        ? _Topic.values.where(
            (topic) => topic != _Topic.about && topic != _Topic.study,
          )
        : [selected!];
    return Column(
      children: [
        if (classic)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
            child: LayoutBuilder(
              builder: (context, box) {
                // Keep a single scrollable row at accessibility scales. Allocate
                // slightly more room for the longer Latin label.
                const topics = <_Topic?>[null, ..._Topic.values];
                final em = MediaQuery.textScalerOf(context).scale(14);
                final extra = em * .9;
                final cell =
                    ((box.maxWidth - (topics.length - 1) * 4 - extra) /
                            topics.length)
                        .clamp(2 * em + 14, 2 * em + 46)
                        .floorToDouble();
                return SingleChildScrollView(
                  key: const PageStorageKey('classic-campus-topics'),
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (i, topic) in topics.indexed) ...[
                        if (i > 0) const SizedBox(width: 4),
                        SizedBox(
                          width: cell + (topic == _Topic.coder ? extra : 0),
                          child: ChoiceChip(
                            label: SizedBox(
                              width: double.infinity,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(topic?.label ?? '概览', maxLines: 1),
                              ),
                            ),
                            selected: selected == topic,
                            showCheckmark: false,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            labelPadding: EdgeInsets.zero,
                            selectedColor: selectedFill,
                            labelStyle: filter.changed
                                ? TextStyle(
                                    color: selected == topic
                                        ? readableInk(
                                            selectedFill,
                                            filter.accentChanged
                                                ? colors.onPrimary
                                                : colors.onPrimaryContainer,
                                          )
                                        : filter.ink,
                                  )
                                : null,
                            backgroundColor: filter.fill,
                            onSelected: (_) => select(topic),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // Keep six topics in one row or two even rows of three.
                  // Leave room for the longest label when Android scales text.
                  final font = MediaQuery.textScalerOf(context).scale(14);
                  if (WikiStyle.glass(context) &&
                      constraints.maxWidth >= 6 * (font * 3 + 5)) {
                    const all = <_Topic?>[null, ..._Topic.values];
                    return WikiGlassSegments(
                      labels: [for (final topic in all) topic?.label ?? '概览'],
                      selected: all.indexOf(selected),
                      onSelected: (index) => select(all[index]),
                    );
                  }
                  final columns =
                      constraints.maxWidth >= 6 * (font * 3 + 10) + 20 ? 6 : 3;
                  final width =
                      ((constraints.maxWidth - 4 * (columns - 1)) / columns)
                          .clamp(12.0, 100.0)
                          .floorToDouble();
                  return Wrap(
                    spacing: 4,
                    runSpacing: 2,
                    children: [
                      for (final topic in [null, ..._Topic.values])
                        ChoiceChip(
                          label: SizedBox(
                            width: width - 8,
                            child: Text(
                              topic?.label ?? '概览',
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: selected == topic
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: selected == topic
                                    ? readableInk(
                                        selectedFill,
                                        colors.onPrimary,
                                      )
                                    : filter.muted,
                              ),
                            ),
                          ),
                          selected: selected == topic,
                          showCheckmark: false,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 7,
                          ),
                          labelPadding: EdgeInsets.zero,
                          selectedColor: selectedFill,
                          backgroundColor: filter.fill,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              selected == topic ? 24 : 10,
                            ),
                          ),
                          side: BorderSide.none,
                          onSelected: (_) => select(topic),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        Expanded(
          child: FutureBuilder<Json>(
            future: nativeData,
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return Center(
                  child: snapshot.hasError
                      ? const Text('校园目录暂时无法读取')
                      : const DelayedLoading(child: ExpressiveLoader()),
                );
              }
              final data = snapshot.data!;
              final articles = data['articles'] as Json;
              final featured = [
                ...(data['homeEntries'] as List).cast<Json>(),
                if (articles['/study/course-grade-stats'] is Json)
                  {
                    'to': '/study/course-grade-stats',
                    'title': '平均分',
                    'description': '按教师和课程查平均分、及格率等',
                    'icon': '📊',
                  },
              ];
              final featuredPaths = featured.map((item) => item['to']).toSet();
              final extra = selected == null
                  ? const <MapEntry<String, dynamic>>[]
                  : articles.entries.where((article) {
                      return article.value['unlisted'] != true &&
                          selected!.includes(article.key) &&
                          !featuredPaths.contains(article.key) &&
                          article.key != '/navigation' &&
                          article.key != '/study/clubs';
                    });
              return ContentReveal.sequence(
                ListView(
                  controller: widget.controller,
                  padding: EdgeInsets.fromLTRB(
                    16,
                    classic ? 8 : 0,
                    16,
                    22 + widget.bottomSpace,
                  ),
                  children: [
                    for (final topic in topics)
                      if (topic != _Topic.about) ...[
                        _Heading(topic.heading),
                        cards(
                          featured
                              .where(
                                (item) =>
                                    item['pending'] != true &&
                                    topic.includes(item['to']),
                              )
                              .toList(),
                        ),
                      ],
                    if (extra.isNotEmpty) ...[
                      _Heading(
                        selected == _Topic.about ? selected!.heading : '更多文章',
                      ),
                      ExpressiveList(
                        children: [
                          for (final (index, article) in extra.indexed)
                            ArchivePart.staggered(
                              index,
                              child: WikiPress(
                                onTap: () => widget.onOpen(
                                  entry(article.key, article.value['title']),
                                ),
                                child: ListTile(
                                  leading: WikiPageMark(
                                    article.key,
                                    Icons.article_outlined,
                                  ),
                                  title: Text(article.value['title']),
                                  trailing: const Icon(
                                    Icons.chevron_right,
                                    size: 18,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
                revision: selected,
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4, top: 14, bottom: 10),
    child: Semantics(
      header: true,
      child: ArchivePart(
        travel: const Offset(-8, 0),
        child: Text(
          title,
          style: WikiStyle.classic(context)
              ? Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)
              : Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
      ),
    ),
  );
}

class _CampusCard extends StatelessWidget {
  const _CampusCard({
    required this.entry,
    required this.description,
    required this.onTap,
  });

  final Entry entry;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hue =
        !context.design.coloredIcons ||
            context.design.style(ColorZone.campusCards).accent != null
        ? 220.0
        : switch (entry.path) {
            '/campus/accommodation' ||
            '/life/nearby' ||
            '/study/grades' => 178.0,
            '/campus/anti-fraud' || '/study/contest' || '/life/food' => 32.0,
            '/campus/apps' || '/coder/blog' || '/life/groups' => 266.0,
            _ => 220.0,
          };
    final shape = switch (hue) {
      178 => 6,
      32 => 10,
      266 => 4,
      _ => 8,
    };
    return WikiPress(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: context.design.spacing(14),
        ),
        child: Row(
          children: [
            ExcludeSemantics(
              child: WikiPageMark(
                entry.path,
                entry.icon,
                hue: hue,
                face: SizedBox.square(
                  dimension: 48,
                  child: CustomPaint(
                    painter: ExpressiveShape(
                      colors.tone(hue),
                      lobes: shape,
                      depth: shape == 4 ? .09 : .06,
                    ),
                    child: Icon(
                      entry.icon,
                      size: 23,
                      color: colors.accent(hue),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BalancedText(
                    entry.label,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (description.trim().isNotEmpty)
                    BalancedText(
                      description,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right_rounded, color: colors.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _ClassicCampusCard extends StatelessWidget {
  const _ClassicCampusCard({
    required this.entry,
    required this.description,
    required this.illustration,
    required this.onTap,
  });

  final Entry entry;
  final String description, illustration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tone = context.design.resolve(
      ColorZone.campusCards,
      colors,
      fill: colors.surface,
    );
    return Material(
      color: tone.fill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(context.design.corner(14)),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: WikiPress(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 96),
          child: Stack(
            alignment: AlignmentDirectional.centerStart,
            children: [
              PositionedDirectional(
                end: 5,
                bottom: -12,
                child: ExcludeSemantics(
                  child: WikiPageMark(
                    entry.path,
                    entry.icon,
                    face: Opacity(
                      opacity: theme.brightness == Brightness.dark ? .13 : .18,
                      child: Text(
                        illustration,
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(
                          fontSize: 59,
                          fontFamilyFallback: ['Noto Color Emoji'],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 13, 12, 13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BalancedText(
                      entry.label,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: tone.accentChanged ? tone.emphasis : tone.ink,
                      ),
                    ),
                    if (description.isNotEmpty) const SizedBox(height: 4),
                    if (description.isNotEmpty)
                      BalancedText(
                        description,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: tone.muted,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
