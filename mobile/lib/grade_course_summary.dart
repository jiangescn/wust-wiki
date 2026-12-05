import 'package:flutter/material.dart';

enum GradeMetric { score, point }

class GradeCourseSummary extends StatelessWidget {
  const GradeCourseSummary(
    this.course, {
    this.color,
    this.primary = GradeMetric.score,
    this.showAttempt = false,
    this.trailing,
    super.key,
  });

  final Map<String, dynamic> course;
  final Color? color;
  final GradeMetric primary;
  final bool showAttempt;
  final Widget? trailing;

  String value(String key) => course[key]?.toString().trim() ?? '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent = color ?? colors.secondary;
    final score = value('score');
    final point = value('point');
    final pointFirst = primary == GradeMetric.point;
    final mainValue = pointFirst ? point : score;
    final secondaryValue = pointFirst ? score : point;
    final tags = [
      if (value('credit').isNotEmpty) '${value('credit')} 学分',
      if (value('term').isNotEmpty) value('term'),
      if (showAttempt && value('attempt').isNotEmpty) value('attempt'),
    ];
    final result = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Semantics(
          label:
              '${pointFirst ? '绩点' : '成绩'} ${mainValue.isEmpty ? '暂无' : mainValue}',
          excludeSemantics: true,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 76),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                mainValue.isEmpty ? '—' : mainValue,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontSize: 28,
                  color: accent,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.proportionalFigures()],
                  letterSpacing: -.3,
                  height: 1.05,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        DecoratedBox(
          decoration: BoxDecoration(
            color: accent.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            child: Text(
              '${pointFirst ? '成绩' : '绩点'} ${secondaryValue.isEmpty ? '—' : secondaryValue}',
              maxLines: 1,
              softWrap: false,
              style: theme.textTheme.labelMedium?.copyWith(
                color: accent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
    return Stack(
      children: [
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          child: Container(
            width: 3,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: .7),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      value('name'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                    if (tags.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final (index, tag) in tags.indexed) ...[
                              if (index > 0) const SizedBox(width: 4),
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color: colors.onSurface.withValues(
                                    alpha: .055,
                                  ),
                                  borderRadius: BorderRadius.circular(7),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 3,
                                  ),
                                  child: Text(
                                    tag,
                                    maxLines: 1,
                                    softWrap: false,
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          color: colors.onSurfaceVariant,
                                          fontWeight: FontWeight.w500,
                                        ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 14),
              result,
              if (trailing != null) ...[const SizedBox(width: 6), trailing!],
            ],
          ),
        ),
      ],
    );
  }
}
