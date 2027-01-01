import 'dart:async';

import 'package:flutter/material.dart';

import '../academic/exam_source.dart';
import '../archive_motion.dart';
import '../balanced_text.dart';
import '../blog_surface.dart';
import '../exam_schedule.dart';
import '../expressive.dart';
import '../home_layout.dart';
import '../school_operation_status.dart';
import '../wiki_page.dart';
import '../wiki_style.dart';
import 'exam_agenda.dart';

class HomeExamCard extends StatelessWidget {
  const HomeExamCard({
    super.key,
    required this.store,
    required this.layout,
    required this.style,
    required this.now,
    required this.personalExams,
    required this.mark,
    required this.onOpen,
  });
  final ExamSummarySource store;
  final HomeLayout layout;
  final WikiDesign style;
  final DateTime now;
  final List<ScheduledExam> personalExams;
  final WikiPageMark mark;
  final void Function({required bool signIn}) onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final classic = WikiStyle.classic(context);
    final filter = layout.exams;
    final examColors = style.resolve(
      ColorZone.exams,
      colors,
      fill: classic ? colors.surface : colors.panel,
    );
    final records = store.canSyncExams ? store.examSchedule : null;
    final retry = store.canSyncExams && store.examFailed && !store.syncingExams;
    final needsLogin = !store.canSyncExams;
    final compactHeader =
        MediaQuery.sizeOf(context).width <
        MediaQuery.textScalerOf(context).scale(255);
    final all = mergeHomeExams(records ?? const [], personalExams);
    final hasPersonal = filter.visible(personalExams, now).isNotEmpty;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: BlogPanel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    hint: countdownEntry.label,
                    child: WikiPress(
                      key: const ValueKey('exams-link'),
                      onTap: () => onOpen(signIn: false),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final room =
                                box.maxWidth -
                                filter.label.length *
                                    MediaQuery.textScalerOf(context).scale(16);
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (room >= 82) ...[
                                  mark,
                                  const SizedBox(width: 10),
                                ],
                                Flexible(
                                  child: BalancedText(
                                    filter.label,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          color: examColors.ink,
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: examColors.muted,
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
                if (!compactHeader && (needsLogin || retry))
                  TextButton(
                    onPressed: retry
                        ? () => unawaited(store.ensureExamSchedule(force: true))
                        : () => onOpen(signIn: true),
                    child: ArchiveText(
                      retry
                          ? '重试同步'
                          : store.needsVerification
                          ? '继续验证'
                          : '登录查看',
                    ),
                  ),
              ],
            ),
            if (!needsLogin || hasPersonal || filter.manual)
              HomeExamAgenda(
                now: now,
                exams: all,
                filter: filter,
                known: records != null || filter.manual || hasPersonal,
                syncing: store.syncingExams,
                failed: store.examFailed,
                progress: SchoolOperationStatus.examSync(
                  store.foundation,
                  store.examSyncStartedAt,
                ),
                onRetry: () => unawaited(store.ensureExamSchedule(force: true)),
              ),
          ],
        ),
        padding: classic
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 6)
            : const EdgeInsets.fromLTRB(14, 8, 8, 8),
        quiet: true,
        zone: ColorZone.exams,
      ),
    );
  }
}
