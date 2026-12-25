import 'wiki_style.dart';
import 'package:flutter/material.dart';

import 'academic.dart';
import 'archive_motion.dart';
import 'blog_surface.dart';
import 'expressive.dart';
import 'grade_course_summary.dart';

class GradeResults extends StatefulWidget {
  const GradeResults(this.courses, {super.key, required this.currentTerm});

  final List<Json> courses;
  final String currentTerm;

  @override
  State<GradeResults> createState() => _GradeResultsState();
}

class _GradeResultsState extends State<GradeResults> {
  final _search = TextEditingController();
  String? _selectedTerm;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final query = _search.text.trim().toLowerCase();
    final selectedTerm = _selectedTerm ?? widget.currentTerm;
    final terms = <String>{widget.currentTerm, selectedTerm}..remove('');
    final groups = <String, List<Json>>{};
    var count = 0, otherMatches = 0;
    for (final course in widget.courses) {
      final term = _value(course, 'term');
      if (term.isNotEmpty) terms.add(term);
      final nameAndCode = '${_value(course, 'name')} ${_value(course, 'code')}';
      if (!nameAndCode.toLowerCase().contains(query)) continue;
      if (selectedTerm.isNotEmpty && term != selectedTerm) {
        otherMatches++;
        continue;
      }
      (groups[term] ??= []).add(course);
      count++;
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Column(
            children: [
              TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  labelText: '搜索课程或编号',
                  prefixIcon:
                      MediaQuery.sizeOf(context).width - 102 <
                          MediaQuery.textScalerOf(context).scale(16) * 7
                      ? null
                      : const Icon(Icons.search_rounded),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: '清空搜索',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => setState(_search.clear),
                        ),
                ),
                onChanged: (_) => setState(() {}),
              ),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: selectedTerm,
                        isExpanded: true,
                        borderRadius: BorderRadius.circular(14),
                        icon: const Icon(Icons.expand_more_rounded),
                        items: [
                          for (final term in ['', ...terms])
                            DropdownMenuItem(
                              value: term,
                              child: FittedBox(
                                alignment: Alignment.centerLeft,
                                fit: BoxFit.scaleDown,
                                child: Text(term.isEmpty ? '全部学期' : term),
                              ),
                            ),
                        ],
                        onChanged: (value) =>
                            setState(() => _selectedTerm = value ?? ''),
                      ),
                    ),
                  ),
                  const SizedBox(width: 24),
                  Text(
                    '$count 门课程',
                    style: WikiStyle.classic(context)
                        ? TextStyle(color: colors.onSurfaceVariant)
                        : theme.textTheme.labelLarge?.copyWith(
                            color: colors.primary,
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: ContentReveal.sequence(
            groups.isEmpty
                ? Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            query.isNotEmpty
                                ? otherMatches > 0
                                      ? '当前学期筛选下没有匹配课程'
                                      : '没有符合条件的成绩'
                                : selectedTerm == widget.currentTerm
                                ? '本学期暂无成绩'
                                : '暂无成绩',
                          ),
                          if (otherMatches > 0)
                            TextButton(
                              onPressed: () {
                                FocusScope.of(context).unfocus();
                                setState(() => _selectedTerm = '');
                              },
                              child: Text('在全部学期查看（$otherMatches 门）'),
                            ),
                        ],
                      ),
                    ),
                  )
                : CustomScrollView(
                    key: ValueKey(selectedTerm),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      for (final group in groups.entries) ...[
                        if (selectedTerm.isEmpty && group.key.isNotEmpty)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                              child: Semantics(
                                header: true,
                                child: Text(
                                  group.key,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                          sliver: SliverList.builder(
                            itemCount: group.value.length,
                            itemBuilder: (_, index) => ArchivePart.staggered(
                              index,
                              child: Padding(
                                padding: EdgeInsets.only(
                                  bottom: WikiStyle.classic(context) ? 8 : 3,
                                ),
                                child: KeyedSubtree(
                                  key: ObjectKey(group.value[index]),
                                  child: _GradeCard(
                                    group.value[index],
                                    segmentCorners(index, group.value.length),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
            revision: selectedTerm,
          ),
        ),
      ],
    );
  }
}

String _value(Json course, String key) => course[key]?.toString().trim() ?? '';

class _GradeCard extends StatelessWidget {
  const _GradeCard(this.course, this.corners);
  final BorderRadius corners;

  final Json course;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final classic = WikiStyle.classic(context);
    final tone = context.design.resolve(
      ColorZone.grades,
      colors,
      fill: classic ? colors.surface : colors.panel,
      fallbackAccent: classic ? colors.secondary : colors.primary,
    );
    final shape = RoundedRectangleBorder(
      borderRadius: classic ? BorderRadius.circular(16) : corners,
    );
    final details = [
      for (final key in ['code', 'nature', 'assessment', 'attempt', 'mark'])
        if (_value(course, key).isNotEmpty) _value(course, key),
    ];
    // The filter or the group header already supplies the term.
    final header = AreaContent(
      tone,
      child: GradeCourseSummary(
        course,
        showTerm: false,
        color: tone.accentChanged
            ? tone.emphasis
            : tone.fillChanged
            ? readableAccent(
                tone.fill,
                classic ? colors.secondary : colors.primary,
              )
            : null,
      ),
    );
    return Material(
      color: tone.fill,
      shape: classic
          ? shape.copyWith(side: BorderSide(color: colors.outlineVariant))
          : shape,
      clipBehavior: Clip.antiAlias,
      child: details.isEmpty
          ? Padding(padding: const EdgeInsets.all(14), child: header)
          : ExpansionTile(
              key: PageStorageKey(ObjectKey(course)),
              shape: shape,
              collapsedShape: shape,
              iconColor: tone.muted,
              collapsedIconColor: tone.muted,
              backgroundColor: tone.fillChanged
                  ? tone.fill
                  : classic
                  ? null
                  : Color.lerp(colors.panel, colors.primaryContainer, .58),
              tilePadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 8,
              ),
              childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              expandedAlignment: AlignmentDirectional.centerStart.resolve(
                Directionality.of(context),
              ),
              expansionAnimationStyle: MediaQuery.disableAnimationsOf(context)
                  ? AnimationStyle.noAnimation
                  : null,
              title: header,
              children: [
                const Divider(height: 16),
                Text(details.join(' · '), style: TextStyle(color: tone.muted)),
              ],
            ),
    );
  }
}
