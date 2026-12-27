import 'responsive_layout.dart';
import 'balanced_text.dart';
import 'wiki_style.dart';
import 'blog_surface.dart';
import 'expressive.dart';
import 'archive_motion.dart';
import 'grade_course_summary.dart';

import 'dart:convert';

import 'package:flutter/material.dart';

typedef RecordData = Map<String, dynamic>;
int? termOrder(String value) {
  final m = RegExp(
    r'^(\d{4})\s*[-–—/]\s*\d{4}\s*(?:学年)?\s*[-–—/ ]\s*(?:第)?([123一二三])(?:学期)?$',
  ).firstMatch(value.trim());
  if (m == null) return null;
  return int.parse(m[1]!) * 10 +
      ({'一': 1, '二': 2, '三': 3}[m[2]] ?? int.parse(m[2]!));
}

int? latestAttempt(List<RecordData> rows) {
  if (rows.length == 1) return 0;
  final terms = <int>[];
  for (final r in rows) {
    final makeup = (r['makeupTerm'] ?? '').toString().trim();
    final t = termOrder(
      makeup.isNotEmpty && !RegExp(r'^[-—–/]+$').hasMatch(makeup)
          ? makeup
          : r['term'] ?? '',
    );
    if (t == null) return null;
    terms.add(t);
  }
  final latest = terms.reduce((a, b) => a > b ? a : b);
  final candidates = [
    for (int i = 0; i < terms.length; i++)
      if (terms[i] == latest) i,
  ];
  final repeats = candidates
      .where((i) => RegExp('重修|补考|补修').hasMatch(rows[i]['attempt'] ?? ''))
      .toList();
  final pool = repeats.isEmpty ? candidates : repeats;
  return pool.every((i) => jsonEncode(rows[i]) == jsonEncode(rows[pool.first]))
      ? pool.first
      : null;
}

class GradeSelection extends StatefulWidget {
  final List<RecordData> courses;
  final WikiPageMark? mark;
  final VoidCallback? onManual;
  const GradeSelection(this.courses, {this.mark, this.onManual, super.key});
  @override
  State<GradeSelection> createState() => _GradeState();
}

class _GradeState extends State<GradeSelection> {
  final groups = <String, List<RecordData>>{}, chosen = <String, int>{};
  @override
  void initState() {
    super.initState();
    for (final (i, r) in widget.courses.indexed) {
      final code = (r['code'] ?? '').toString().trim();
      (groups[code.isEmpty ? 'row-$i' : 'code-$code'] ??= []).add(r);
    }
    for (final e in groups.entries) {
      final i = latestAttempt(e.value);
      if (i != null) chosen[e.key] = i;
    }
  }

  @override
  Widget build(BuildContext context) {
    double sum = 0, credits = 0;
    int skipped = 0;
    for (final e in chosen.entries) {
      final r = groups[e.key]![e.value];
      final c = double.tryParse(r['credit'] ?? ''),
          p = double.tryParse(r['point'] ?? '');
      if (c == null ||
          p == null ||
          !c.isFinite ||
          !p.isFinite ||
          c <= 0 ||
          p < 0) {
        skipped++;
        continue;
      }
      sum += c * p;
      credits += c;
    }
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
                                  : (sum / credits).toStringAsFixed(2),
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
                  revision: (sum, credits, chosen.length),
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
