import 'balanced_text.dart';

import 'package:flutter/material.dart';

import 'json_types.dart';
import 'native_data.dart';
import 'navigation_directory.dart';
import 'responsive_layout.dart';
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
    this.onNavigate,
    super.key,
  });

  final ScrollController controller;
  final double bottomSpace;
  final ValueChanged<Entry> onOpen;
  final void Function(String path, String title)? onNavigate;

  static Widget panes(Widget directory, Widget? navigation) => Row(
    children: [
      Expanded(flex: 3, child: directory),
      if (navigation != null) Expanded(flex: 2, child: navigation),
    ],
  );

  @override
  State<CampusDirectory> createState() => _CampusDirectoryState();
}

class _CampusDirectoryState extends State<CampusDirectory> {
  _Topic? selected;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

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
      final sideBySide =
          widget.onNavigate != null && WikiPageWidth.tablet(context);
      final classic = WikiStyle.classic(context);
      final gap = classic ? 10.0 : 6.0;
      final em = MediaQuery.textScalerOf(context).scale(16);
      final leading = context.design.showCampusLeading(classic);
      final int capacity;
      if (sideBySide) {
        final minPair = classic ? (leading ? 28 : 25) : 31;
        capacity = bounds.maxWidth >= minPair * em + gap ? 2 : 1;
      } else if (bounds.maxWidth >= 880) {
        final measure = classic ? (leading ? 16 : 14) : 18;
        capacity = ((bounds.maxWidth + gap) / (em.clamp(16, 36) * measure))
            .floor()
            .clamp(1, 4);
      } else if (classic) {
        capacity = bounds.maxWidth < (leading ? 430 : 290) || em > 22
            ? 1
            : bounds.maxWidth >= (leading ? 720 : 620)
            ? 3
            : 2;
      } else {
        capacity = bounds.maxWidth >= 680 && em <= 22 ? 2 : 1;
      }
      final columns = classic && !sideBySide
          ? capacity
          : capacity == 3 && items.length == 4
          ? 2
          : items.length.clamp(1, capacity);
      Widget item(int index) {
        final data = items[index];
        final destination = entry(data['to'], data['title']);
        return ArchivePart.staggered(
          index,
          child: CampusArticleCard(
            entry: destination,
            illustration: data['icon'] as String?,
            description: context.design.showCampusDescriptions
                ? description(data)
                : '',
            onTap: () => widget.onOpen(destination),
          ),
        );
      }

      if (!classic && columns == 1) {
        return ExpressiveList(
          zone: ColorZone.campusCards,
          children: List.generate(items.length, item),
        );
      }
      final c = Theme.of(context).colorScheme;
      final paper = context.design.resolve(
        ColorZone.campusCards,
        c,
        fill: c.panel,
      );
      Widget tile(int index) => classic
          ? item(index)
          : Material(
              color: paper.fill,
              borderRadius: BorderRadius.circular(context.design.corner(22)),
              clipBehavior: Clip.antiAlias,
              child: AreaContent(paper, child: item(index)),
            );

      if (sideBySide && columns == 2) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: gap,
          children: [
            for (var i = 0; i < items.length; i += 2)
              i + 1 == items.length
                  ? tile(i)
                  : WikiPanelPair(
                      first: tile(i),
                      second: tile(i + 1),
                      gap: gap,
                    ),
          ],
        );
      }
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (var index = 0; index < items.length; index++)
            SizedBox(
              width: (bounds.maxWidth - gap * (columns - 1)) / columns,
              child: tile(index),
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
    final navigate = widget.onNavigate;
    final directory = Column(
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
                                child: ArchiveText(
                                  topic?.label ?? '概览',
                                  maxLines: 1,
                                ),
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
                  if (WikiStyle.glass(context, GlassArea.filters) &&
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
                            child: ArchiveText(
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
                      ? const ArchiveText('校园目录暂时无法读取')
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
              return ArchiveBatch(
                playOnMount: true,
                revision: selected,
                child: ListView(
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
                              child: CampusArticleCard(
                                entry: entry(
                                  article.key,
                                  article.value['title'],
                                ),
                                description: '',
                                compact: true,
                                illustration: article.value['icon'] as String?,
                                onTap: () => widget.onOpen(
                                  entry(article.key, article.value['title']),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
    return CampusDirectory.panes(
      directory,
      navigate == null || !WikiPageWidth.tablet(context)
          ? null
          : FutureBuilder<Json>(
              future: nativeData,
              builder: (context, snapshot) => snapshot.hasData
                  ? ArchiveBatch(
                      playOnMount: true,
                      child: WikiNavigationDirectory(
                        key: const ValueKey('campus-navigation'),
                        data: snapshot.data!,
                        controller: _search,
                        onOpen: navigate,
                        embedded: true,
                        bottomSpace: widget.bottomSpace,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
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
              ? Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)
              : Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
        ),
      ),
    ),
  );
}

/// The live directory and both style previews use the same art and spacing.
class CampusArticleCard extends StatelessWidget {
  const CampusArticleCard({
    required this.entry,
    required this.description,
    this.illustration,
    this.onTap,
    this.compact = false,
    super.key,
  });

  final Entry entry;
  final String description;
  final String? illustration;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final design = context.design;
    final classic = WikiStyle.classic(context);
    final tile = classic && !compact;
    final leading = design.showCampusLeading(classic);
    final watermark = design.showCampusWatermark(classic);
    final tone = design.resolve(
      ColorZone.campusCards,
      colors,
      fill: tile ? colors.surface : colors.panel,
    );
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
    final tight =
        tile || compact || MediaQuery.textScalerOf(context).scale(16) > 22;
    final badge = SizedBox.square(
      key: ValueKey('campus-leading-${entry.path}'),
      dimension: tight ? 36 : 48,
      child: CustomPaint(
        painter: ExpressiveShape(
          tone.accentChanged ? tone.tint : colors.tone(hue),
          lobes: shape,
          depth: shape == 4 ? .09 : .06,
        ),
        child: Icon(
          entry.icon,
          size: tight ? 20 : 23,
          color: tone.accentChanged ? tone.onTint : colors.accent(hue),
        ),
      ),
    );
    // When both decorations are present only the leading badge owns a Hero.
    Widget mark(Widget face) => onTap == null
        ? face
        : WikiPageMark(entry.path, entry.icon, hue: hue, face: face);
    final artSize = tile
        ? 59.0
        : leading || tight
        ? 46.0
        : 52.0;
    final art = Opacity(
      key: ValueKey('campus-watermark-${entry.path}'),
      opacity: MediaQuery.highContrastOf(context)
          ? .055
          : theme.brightness == Brightness.dark
          ? .13
          : .18,
      child: illustration?.trim().isNotEmpty == true
          ? ArchiveText(
              illustration!,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: artSize,
                fontFamilyFallback: const ['Noto Color Emoji'],
              ),
            )
          : Icon(entry.icon, size: artSize, color: tone.emphasis),
    );
    final labels = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BalancedText(
          entry.label,
          style:
              (tile ? theme.textTheme.titleSmall : theme.textTheme.titleMedium)
                  ?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: tile && tone.accentChanged
                        ? tone.emphasis
                        : tone.ink,
                  ),
        ),
        if (description.trim().isNotEmpty) ...[
          if (tile) const SizedBox(height: 4),
          BalancedText(
            description,
            style:
                (tile ? theme.textTheme.bodySmall : theme.textTheme.bodyMedium)
                    ?.copyWith(color: tone.muted),
          ),
        ],
      ],
    );
    final content = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: tile
            ? 96
            : !compact && onTap != null && WikiPageWidth.tablet(context)
            ? 88
            : 56,
      ),
      child: Stack(
        alignment: AlignmentDirectional.centerStart,
        children: [
          if (watermark)
            PositionedDirectional(
              end: tile ? 5 : 24,
              bottom: tile ? -12 : -9,
              child: ExcludeSemantics(
                child: IgnorePointer(child: leading ? art : mark(art)),
              ),
            ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: tile ? 12 : 16,
              vertical: design.spacing(
                tile
                    ? 13
                    : compact
                    ? 10
                    : 14,
              ),
            ),
            child: Row(
              children: [
                if (leading) ...[
                  ExcludeSemantics(child: mark(badge)),
                  SizedBox(width: tight ? 10 : 14),
                ],
                Expanded(child: labels),
                if (!tile) ...[
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: tone.muted,
                    size: compact ? 18 : 24,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    final body = onTap == null
        ? content
        : WikiPress(onTap: onTap!, child: content);
    if (!tile) return body;
    return Material(
      color: tone.fill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(design.corner(14)),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: body,
    );
  }
}

/// The same topic boundaries and visibility rules as the campus directory.
/// Keep the reader in the first slot when the window changes size so a
/// platform view doesn't navigate away or lose its scroll position.
class CampusArticleLayout extends StatelessWidget {
  const CampusArticleLayout({
    required this.path,
    required this.articles,
    required this.onOpen,
    required this.reader,
    super.key,
  });
  final String path;
  final Json articles;
  final void Function(String, String) onOpen;
  final Widget reader;

  @override
  Widget build(BuildContext context) {
    final topic = _Topic.values.firstWhere((t) => t.includes(path));
    final links = [
      for (final entry in articles.entries)
        if (topic.includes(entry.key) &&
            entry.value['unlisted'] != true &&
            entry.key != '/navigation' &&
            entry.key != '/study/clubs')
          entry,
    ];
    final showLinks = WikiPageWidth.tablet(context) && links.length > 1;
    return Row(
      children: [
        Expanded(flex: 7, child: WikiPageWidth(child: reader)),
        if (showLinks)
          Expanded(
            flex: 3,
            child: ListView(
              key: const PageStorageKey('reader-topics'),
              primary: false,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                _Heading(topic.heading),
                ExpressiveList(
                  zone: ColorZone.campusCards,
                  children: [
                    for (final link in links)
                      ListTile(
                        selected: path == link.key,
                        selectedTileColor: Theme.of(context)
                            .colorScheme
                            .primaryContainer,
                        selectedColor: Theme.of(context)
                            .colorScheme
                            .onPrimaryContainer,
                        title: BalancedText(link.value['title'] as String),
                        trailing: path == link.key
                            ? const Icon(Icons.bookmark_rounded)
                            : const Icon(Icons.chevron_right_rounded),
                        onTap: path == link.key
                            ? null
                            : () => onOpen(
                                link.key,
                                link.value['title'] as String,
                              ),
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}
