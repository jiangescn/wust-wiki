import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../blog_surface.dart';
import '../exam_schedule.dart';
import '../expressive.dart';
import '../wiki_motion.dart';
import '../wiki_style.dart';
import 'presentation.dart';
import 'reminders.dart';

String _formatTime(BuildContext context, DateTime value) =>
    '${MaterialLocalizations.of(context).formatCompactDate(value)}  ${examClockTime(context, value)}';

class ReminderCard extends StatelessWidget {
  const ReminderCard(
    this.exam, {
    required this.now,
    this.onEdit,
    this.onRemove,
  });

  final PersonalExam exam;
  final DateTime now;
  final VoidCallback? onEdit, onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tones = context.design.resolve(
      ColorZone.countdown,
      colors,
      fill: WikiStyle.classic(context) ? colors.surface : colors.panel,
    );
    return BlogPanel(
      InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: ExamDetails(
            exam: ScheduledExam.personal(exam.name, exam.startsAt, exam.note),
            now: now,
            tones: tones,
            menu: PopupMenuButton<String>(
              popUpAnimationStyle: WikiMotion.menuStyle(context),
              tooltip: '倒计时选项',
              iconColor: tones.muted,
              enabled: onEdit != null,
              onSelected: (choice) =>
                  choice == 'edit' ? onEdit?.call() : onRemove?.call(),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: ArchiveText('编辑')),
                PopupMenuItem(value: 'remove', child: ArchiveText('删除')),
              ],
            ),
          ),
        ),
      ),
      zone: ColorZone.countdown,
      quiet: true,
      padding: EdgeInsets.zero,
    );
  }
}

class ReminderEditor extends StatefulWidget {
  const ReminderEditor({
    required this.editing,
    required this.name,
    required this.note,
    this.startsAt,
  });

  final bool editing;
  final String name, note;
  final DateTime? startsAt;

  @override
  State<ReminderEditor> createState() => _ReminderEditorState();
}

class _ReminderEditorState extends State<ReminderEditor> {
  final _form = GlobalKey<FormState>();
  late String _name = widget.name, _note = widget.note;
  late DateTime? _startsAt = widget.startsAt;
  bool _missingTime = false;

  Future<void> _pickTime() async {
    FocusScope.of(context).unfocus();
    final value = _startsAt ?? DateTime.now().add(const Duration(days: 1));
    final day = await showDatePicker(
      context: context,
      initialDate: value,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(value),
    );
    if (time == null || !mounted) return;
    setState(() {
      _startsAt = DateTime(
        day.year,
        day.month,
        day.day,
        time.hour,
        time.minute,
      );
      _missingTime = false;
    });
  }

  void _submit() {
    final valid = _form.currentState!.validate();
    final time = _startsAt;
    if (time == null) setState(() => _missingTime = true);
    if (valid && time != null)
      Navigator.pop(context, PersonalExam(_name.trim(), time, _note.trim()));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: ArchiveText(widget.editing ? '编辑倒计时' : '添加倒计时'),
    content: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            initialValue: _name,
            decoration: const InputDecoration(labelText: '考试科目'),
            textInputAction: TextInputAction.next,
            maxLength: 60,
            onChanged: (value) => _name = value,
            validator: (value) =>
                value == null || value.trim().isEmpty ? '输入考试科目' : null,
          ),
          OutlinedButton.icon(
            onPressed: _pickTime,
            icon: const Icon(Icons.event_outlined),
            label: ArchiveText(
              _startsAt == null ? '选择考试时间' : _formatTime(context, _startsAt!),
            ),
          ),
          if (_missingTime)
            ArchiveText(
              '选择考试时间后再保存',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 12),
          TextFormField(
            initialValue: _note,
            decoration: const InputDecoration(labelText: '地点或备注'),
            maxLength: 160,
            maxLines: 2,
            onChanged: (value) => _note = value,
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const ArchiveText('取消'),
      ),
      FilledButton(onPressed: _submit, child: const ArchiveText('保存')),
    ],
  );
}
