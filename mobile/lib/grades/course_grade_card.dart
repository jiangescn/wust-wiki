import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../course_grade_stats_service.dart';
import '../course_grade_timeline.dart';

class CourseGradeCard extends StatelessWidget {
  const CourseGradeCard({
    required this.row,
    required this.stats,
    required this.personal,
    required this.loading,
    required this.error,
    required this.onLookup,
  });

  final CourseGradeRow row;
  final CourseGradeStats? stats;
  final bool personal, loading;
  final String? error;
  final VoidCallback? onLookup;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final scoreStyle = theme.textTheme.bodyMedium?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    Widget metric(String label, Widget value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ArchiveText(label, style: muted),
        const SizedBox(height: 2),
        value,
      ],
    );

    Widget number(String label, double? value, {bool rate = false}) {
      final text = value == null
          ? '--'
          : rate
          ? '${(value * 100).toStringAsFixed(1)}%'
          : value.toStringAsFixed(2);
      return metric(
        label,
        ArchiveText(text, style: value == null ? muted : scoreStyle),
      );
    }

    Widget scores() => metric(
      '我的成绩',
      row.scores.isEmpty
          ? ArchiveText('--', style: muted)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final grade in row.scores)
                  Wrap(
                    spacing: 4,
                    children: [
                      ArchiveText(
                        grade.score,
                        style: grade.score == '--'
                            ? muted
                            : scoreStyle?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      if (grade.attempt.isNotEmpty)
                        ArchiveText(grade.attempt, style: muted),
                    ],
                  ),
              ],
            ),
    );

    Widget columns(List<Widget> children) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [for (final child in children) Expanded(child: child)],
    );

    final mean = number('平均分', stats?.mean);
    final median = number('中位数', stats?.median);
    final pass = number('及格率', stats?.passRate, rate: true);
    final full = number('满绩率', stats?.fullGpaRate, rate: true);
    final status = switch (stats?.status) {
      CourseGradeStatus.insufficient => '样本不足',
      CourseGradeStatus.missing => '暂无数据',
      _ => '',
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      decoration: BoxDecoration(
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ArchiveText(
                        row.courseName,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (row.teacherName.isNotEmpty)
                        ArchiveText(row.teacherName, style: muted),
                      if (row.group.isNotEmpty)
                        ArchiveText('分组 ${row.group}', style: muted),
                    ],
                  ),
                ),
              ),
              if (status.isNotEmpty) ArchiveText(status, style: muted),
              if (row.teacherName.isNotEmpty && stats == null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: OutlinedButton(
                    onPressed: onLookup,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(52, 34),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    child: loading
                        ? const SizedBox.square(
                            dimension: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              semanticsLabel: '正在查询',
                            ),
                          )
                        : const ArchiveText('查询'),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          if (personal) ...[
            columns([scores(), mean, median]),
            const SizedBox(height: 6),
            columns([pass, full, const SizedBox.shrink()]),
          ] else
            columns([mean, median, pass, full]),
          if (error case final text?)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Semantics(
                liveRegion: true,
                child: ArchiveText(
                  text,
                  style: muted?.copyWith(color: colors.error),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
