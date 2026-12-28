import 'responsive_layout.dart';
import 'balanced_text.dart';
import 'wiki_style.dart';
import 'blog_surface.dart';
import 'expressive.dart';
import 'archive_motion.dart';
import 'grade_course_summary.dart';

import 'grade_statistics.dart';

import 'package:flutter/material.dart';

export 'grade_statistics.dart' show RecordData, latestAttempt, termOrder;

class GradeSelection extends StatefulWidget {
  final List<RecordData> courses;
  final WikiPageMark? mark;
  final VoidCallback? onManual;
  const GradeSelection(this.courses, {this.mark, this.onManual, super.key});
  @override
  State<GradeSelection> createState() => _GradeState();
}

class _GradeState extends State<GradeSelection> {
  late final groups = gradeGroups(widget.courses);
  final chosen = <String, int>{};
  @override
  void initState() {
    super.initState();
    for (final e in groups.entries) {
      final i = latestAttempt(e.value);
      if (i != null) chosen[e.key] = i;
    }
  }

  @override
  Widget build(BuildContext context) {
    final average = gradeAverage(
      chosen.entries.map((e) => groups[e.key]![e.value]),
    );
    final credits = average.credits;
    final skipped = chosen.length - average.count;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final summary = context.design.resolve(
      ColorZone.gpa,
      scheme,
      fill: scheme.panel,
      fallbackAccent: blogTint(context, 266),
    );
    final classic = WikiStyle.classic(context);
    final entries = groups.entries.toList();
    final rows = WikiResultRows(context, entries.length);
    final inlineManual =
        widget.onManual != null && WikiPageWidth.tablet(context);
    return Scaffold(
      appBar: AppBar(title: WikiPageTitle('绩点计算', mark: widget.mark)),
      bottomNavigationBar: inlineManual || widget.onManual == null
          ? null
          : ManualGpaFooter(onPressed: widget.onManual!),
      body: SafeArea(
        top: false,
        child: WikiPageWidth(
          maxWidth: WikiPageWidth.results(context),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: ContentReveal.grouped(
                  BlogPanel(
                    ListTile(
                      trailing: inlineManual
                          ? _manualButton(widget.onManual!)
                          : null,
                      leading: classic
                          ? const BlogIcon(Icons.calculate_outlined, hue: 266)
                          : const ExpressiveBadge(
                              Icons.calculate_rounded,
                              hue: 266,
                              size: 54,
                            ),
                      title: ArchivePart(
                        travel: const Offset(-8, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ArchiveText(
                              '加权平均绩点',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: summary.muted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            ArchiveText(
                              credits == 0
                                  ? '—'
                                  : average.value!.toStringAsFixed(2),
                              style:
                                  (classic
                                          ? theme.textTheme.headlineLarge
                                          : theme.textTheme.displaySmall)
                                      ?.copyWith(
                                        color: summary.emphasis,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                            ),
                          ],
                        ),
                      ),
                      subtitle: ArchivePart(
                        start: .25,
                        end: 1,
                        travel: const Offset(-5, 0),
                        child: BalancedText(
                          (credits == 0
                                  ? '请选择可计入的课程'
                                  : '选中 ${chosen.length} 门 · ${credits.toString().replaceFirst(RegExp(r'\.0$'), '')} 学分') +
                              (skipped > 0 ? ' · $skipped 条缺少有效学分或绩点' : ''),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: summary.muted,
                          ),
                        ),
                      ),
                    ),
                    zone: ColorZone.gpa,
                    hue: 266,
                    padding: EdgeInsets.zero,
                  ),
                  revision: (average, chosen.length),
                ),
              ),
              Expanded(
                child: ContentReveal.sequence(
                  ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
                    itemCount: rows.length,
                    separatorBuilder: (_, _) =>
                        SizedBox(height: classic ? 8 : 3),
                    itemBuilder: (_, row) => rows.row(row, (index) {
                      final e = entries[index];
                      return ArchivePart.staggered(
                        index,
                        child: Material(
                          color: classic ? scheme.surface : scheme.panel,
                          shape: RoundedRectangleBorder(
                            borderRadius: classic || rows.columns > 1
                                ? BorderRadius.circular(16)
                                : segmentCorners(index, entries.length),
                            side: classic
                                ? BorderSide(color: scheme.outlineVariant)
                                : BorderSide.none,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            children: [
                              for (final (i, r) in e.value.indexed) ...[
                                if (i > 0)
                                  Divider(
                                    height: 1,
                                    color: scheme.outlineVariant,
                                  ),
                                MergeSemantics(
                                  child: Ink(
                                    color: chosen[e.key] == i
                                        ? classic
                                              ? scheme.primary.withValues(
                                                  alpha: .035,
                                                )
                                              : scheme
                                                    .accent(266)
                                                    .withValues(alpha: .09)
                                        : null,
                                    child: InkWell(
                                      onTap: () =>
                                          choose(e.key, i, chosen[e.key] != i),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 10,
                                        ),
                                        child: GradeCourseSummary(
                                          r,
                                          color: readableAccent(
                                            scheme.panel,
                                            summary.accent,
                                          ),
                                          primary: GradeMetric.point,
                                          showAttempt: true,
                                          trailing: Checkbox(
                                            visualDensity:
                                                VisualDensity.compact,
                                            materialTapTargetSize:
                                                MaterialTapTargetSize
                                                    .shrinkWrap,
                                            value: chosen[e.key] == i,
                                            activeColor: summary.accentChanged
                                                ? summary.accent
                                                : scheme.primary,
                                            checkColor: summary.accentChanged
                                                ? summary.onAccent
                                                : scheme.onPrimary,
                                            onChanged: (yes) =>
                                                choose(e.key, i, yes == true),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void choose(String key, int index, bool selected) => setState(() {
    if (selected) {
      chosen[key] = index;
    } else {
      chosen.remove(key);
    }
  });
}

Widget _manualButton(VoidCallback onPressed) => OutlinedButton.icon(
  onPressed: onPressed,
  icon: const Icon(Icons.edit_outlined, size: 18),
  label: const ArchiveText('从零开始计算'),
);

class ManualGpaFooter extends StatelessWidget {
  const ManualGpaFooter({required this.onPressed, super.key});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: WikiPageWidth(
      maxWidth: WikiPageWidth.form,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
        child: _manualButton(onPressed),
      ),
    ),
  );
}
