import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../exam_schedule.dart';
import '../responsive_layout.dart';
import '../wiki_motion.dart';
import '../wiki_style.dart';
import 'presentation.dart';

// Let whole labels move to the next row before shrinking a single label.
class PastSchoolExams extends StatefulWidget {
  const PastSchoolExams({super.key, required this.exams, required this.now});
  final List<ScheduledExam> exams;
  final DateTime now;
  @override
  State<PastSchoolExams> createState() => _PastSchoolExamsState();
}

class _PastSchoolExamsState extends State<PastSchoolExams> {
  final _expanded = ValueNotifier<bool?>(null);

  @override
  void dispose() {
    _expanded.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(context.design.corner(18));
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: ValueListenableBuilder(
        valueListenable: _expanded,
        child: Column(
          children: WikiResultRows.group(context, [
            for (final exam in widget.exams)
              SchoolExamRow(exam, now: widget.now),
          ]),
        ),
        builder: (context, expanded, rows) {
          final open = expanded == true;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                expanded: open,
                button: true,
                child: Material(
                  type: MaterialType.transparency,
                  borderRadius: radius,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    borderRadius: radius,
                    onTap: () => _expanded.value = !open,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: ExamSingleLine(
                                ArchiveText(
                                  '已开考 ${widget.exams.length} 门',
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            AnimatedRotation(
                              turns: open ? 0.5 : 0,
                              duration: WikiMotion.reduced(context)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 200),
                              curve: Curves.easeOutCubic,
                              child: const Icon(Icons.expand_more_rounded),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              WikiSwap(
                showSecond: open,
                keepSecond: expanded != null,
                first: const SizedBox.shrink(),
                second: rows!,
              ),
            ],
          );
        },
      ),
    );
  }
}
