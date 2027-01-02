import 'wiki_glass.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'balanced_text.dart';
import 'daily_timeline.dart';
import 'dashboard_edit.dart';
import 'exam_schedule.dart';
import 'wiki_motion.dart';

Future<HomeExamFilter?> pickHomeExams(
  BuildContext context,
  HomeExamFilter filter,
  List<ScheduledExam> records, {
  required ValueChanged<HomeExamFilter> onPreview,
  required VoidCallback onPaint,
}) => showDashboardSheet<HomeExamFilter>(
  context,
  (_) => _ExamFilterSheet(filter, records, onPreview, onPaint),
);

class _ExamFilterSheet extends StatefulWidget {
  const _ExamFilterSheet(
    this.filter,
    this.records,
    this.onPreview,
    this.onPaint,
  );
  final ValueChanged<HomeExamFilter> onPreview;
  final VoidCallback onPaint;
  final HomeExamFilter filter;
  final List<ScheduledExam> records;

  @override
  State<_ExamFilterSheet> createState() => _ExamFilterSheetState();
}

class _ExamFilterSheetState extends State<_ExamFilterSheet> {
  final now = DateTime.now();
  late final upcoming = upcomingExams(widget.records, now);
  late bool manual = widget.filter.manual;
  late bool personal = widget.filter.includePersonal;
  late final days = TextEditingController(text: widget.filter.days.toString());
  late Set<String>? picks = widget.filter.selection?.toSet();
  Set<String> get selected => picks!;
  int? get window {
    final n = int.tryParse(days.text);
    return n != null && n >= 1 && n <= 180 ? n : null;
  }

  @override
  void dispose() {
    days.dispose();
    super.dispose();
  }

  HomeExamFilter get draft => HomeExamFilter(
    days: window ?? widget.filter.days,
    selection: picks == null ? null : Set.unmodifiable(selected),
    manual: manual,
    includePersonal: personal,
  );
  void change(VoidCallback action) {
    setState(action);
    if (manual || window != null) widget.onPreview(draft);
  }

  void apply() => Navigator.pop(context, draft);

  String description(ScheduledExam exam) {
    final time = exam.startsAt!.toUtc().add(const Duration(hours: 8));
    return '${time.month}月${time.day}日  ${clockLabel(time.hour * 60 + time.minute)}'
        '  ·  ${exam.isPersonal ? '个人倒计时' : '教务安排'}';
  }

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final visible = HomeExamFilter(
      days: window ?? widget.filter.days,
      includePersonal: personal,
    ).visible(upcoming, now);
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .77,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text('首页考试', style: type.titleLarge),
                      ),
                    ),
                    IconButton(
                      tooltip: '考试配色',
                      icon: const Icon(Icons.palette_outlined),
                      onPressed: widget.onPaint,
                    ),
                    FilledButton(
                      key: const ValueKey('apply-exams'),
                      onPressed: manual || window != null ? apply : null,
                      child: const Text('应用'),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final item in {
                            false: '按天数',
                            true: '手动选择',
                          }.entries)
                            ChoiceChip(
                              showCheckmark: false,
                              selected: manual == item.key,
                              label: Text(item.value),
                              onSelected: (_) => change(() {
                                if (manual != item.key)
                                  FocusScope.of(context).unfocus();
                                manual = item.key;
                                if (manual) {
                                  picks ??= {
                                    for (final exam in visible)
                                      exam.selectionId,
                                  };
                                }
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      WikiSwap(
                        key: const ValueKey('home-exam-filter'),
                        showSecond: manual,
                        keepFirst: false,
                        first: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Wrap(
                              spacing: 8,
                              children: [
                                for (final item in {
                                  7: '一周',
                                  14: '两周',
                                  30: '30 天',
                                }.entries)
                                  ChoiceChip(
                                    selected: window == item.key,
                                    showCheckmark: false,
                                    label: Text(item.value),
                                    onSelected: (_) => change(
                                      () => days.text = item.key.toString(),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              key: const ValueKey('exam-days'),
                              controller: days,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(3),
                              ],
                              decoration: InputDecoration(
                                labelText: '显示天数',
                                suffixText: '天',
                                errorText: window == null
                                    ? '可填写 1 到 180'
                                    : null,
                              ),
                              onChanged: (_) => change(() {}),
                              textInputAction: TextInputAction.done,
                            ),
                            wikiSwitchTile(
                              context,
                              contentPadding: EdgeInsets.zero,
                              title: const BalancedText('包含个人倒计时'),
                              value: personal,
                              onChanged: (value) =>
                                  change(() => personal = value),
                            ),
                            if (window != null)
                              Text(
                                '近 $window 天共 ${visible.length} 门',
                                style: type.titleSmall,
                              ),

                            for (final exam in visible)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: BalancedText(exam.name),
                                subtitle: BalancedText(description(exam)),
                              ),
                          ],
                        ),
                        second: Builder(
                          builder: (context) => Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (upcoming.isEmpty)
                                const BalancedText('暂无待考记录。可同步考试安排，或在考试倒计时中添加。')
                              else
                                Row(
                                  children: [
                                    Expanded(
                                      child: BalancedText(
                                        '已选 ${upcoming.where((e) => selected.contains(e.selectionId)).length} 门',
                                        style: type.titleSmall,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () => change(() {
                                        selected.addAll(
                                          upcoming.map((e) => e.selectionId),
                                        );
                                      }),
                                      child: const Text('全选'),
                                    ),
                                    TextButton(
                                      onPressed: () => change(selected.clear),
                                      child: const Text('清空'),
                                    ),
                                  ],
                                ),
                              for (final exam in upcoming)
                                CheckboxListTile(
                                  key: ValueKey(exam.selectionId),
                                  contentPadding: EdgeInsets.zero,
                                  value: selected.contains(exam.selectionId),
                                  onChanged: (value) => change(() {
                                    if (value == true) {
                                      selected.add(exam.selectionId);
                                    } else {
                                      selected.remove(exam.selectionId);
                                    }
                                  }),
                                  title: BalancedText(exam.name),
                                  subtitle: BalancedText(description(exam)),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
