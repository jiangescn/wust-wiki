import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import 'academic/models.dart';
import 'academic/timetable_source.dart' show CourseEditorSource;
import 'blog_surface.dart';
import 'native_data.dart';
import 'personal_schedule.dart';
import 'responsive_layout.dart';
import 'timetable/week_selector.dart';
import 'wiki_motion.dart';
import 'wiki_page.dart';

typedef CourseSlot = ({int day, int first, int last});

Future<void> openCourseEditor(
  BuildContext context,
  CourseEditorSource store,
  int week, {
  Lesson? source,
  CourseSlot? slot,
  bool edit = false,
}) async {
  final data = await nativeData;
  if (!context.mounted) return;
  final times = data['times']?[store.campus] as List? ?? [];
  if (times.isEmpty) return;
  await Navigator.of(context).push(
    WikiRoute(
      _CourseEditor(
        store: store,
        week: week,
        bellTimes: times,
        source: source,
        slot: slot,
        edit: edit,
      ),
      WikiMotion.reduced(context),
    ),
  );
}

enum _Repeat { once, weekly }

class _TimeDraft {
  _TimeDraft({
    required this.week,
    required this.day,
    required this.first,
    required this.last,
    PersonalTime? time,
    String initialTeacher = '',
  }) : id = time?.id ?? newScheduleId(),
       date = time?.date,
       repeat = time?.date == null ? _Repeat.weekly : _Repeat.once,
       weeks = time == null || time.weeks.isEmpty
           ? [week]
           : time.weeks.toList(),
       place = TextEditingController(text: time?.place),
       teacher = TextEditingController(text: time?.teacher ?? initialTeacher);

  final String id;
  final TextEditingController place, teacher;
  int week, day, first, last;
  _Repeat repeat;
  List<int> weeks;
  DateTime? date;

  DateTime? occurrence(DateTime? monday) =>
      date ?? monday?.add(Duration(days: (week - 1) * 7 + day - 1));

  PersonalTime build(DateTime monday) => PersonalTime(
    id: id,
    day: day,
    first: first,
    last: last,
    weeks: repeat == _Repeat.weekly ? weeks : const [],
    date: repeat == _Repeat.once ? occurrence(monday) : null,
    place: place.text.trim(),
    teacher: teacher.text.trim(),
  );

  void dispose() {
    place.dispose();
    teacher.dispose();
  }
}

class _CourseEditor extends StatefulWidget {
  const _CourseEditor({
    required this.store,
    required this.week,
    required this.bellTimes,
    this.source,
    this.slot,
    required this.edit,
  });

  final CourseEditorSource store;
  final int week;
  final List bellTimes;
  final Lesson? source;
  final CourseSlot? slot;
  final bool edit;

  @override
  State<_CourseEditor> createState() => _CourseEditorState();
}

class _CourseEditorState extends State<_CourseEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.source?.name);
  late final _note = TextEditingController(text: _existing?.note);
  late final String _term, _owner;
  late final String _id = _existing?.id ?? newScheduleId();
  DateTime? _monday;
  late final List<_TimeDraft> _drafts;
  final _removed = <_TimeDraft>[];
  bool _saving = false;

  PersonalLesson? get _personal => switch (widget.source) {
    final PersonalLesson value => value,
    _ => null,
  };
  PersonalCourse? get _existing => _personal?.course;
  bool get _supplement => _existing?.supplement ?? (widget.source != null);
  bool get _newCourse => widget.source == null;

  _TimeDraft _initialTime() {
    final source = widget.source;
    final old = widget.edit ? _personal?.time : null;
    final min =
        (old?.first ?? source?.sections?.firstOrNull ?? widget.slot?.first ?? 1)
            .clamp(1, widget.bellTimes.length);
    final max =
        (old?.last ?? source?.sections?.lastOrNull ?? widget.slot?.last ?? min)
            .clamp(min, widget.bellTimes.length);
    return _TimeDraft(
      week: widget.week.clamp(1, maxPersonalWeeks),
      day:
          old?.day ??
          widget.slot?.day ??
          ((source?.day ?? 0) >= 1 ? source!.day : chinaDay().weekday),
      first: min,
      last: max,
      time: old,
      initialTeacher: source?.data['teacher']?.toString() ?? '',
    );
  }

  @override
  void initState() {
    super.initState();
    _term = widget.store.courseTerm;
    _owner = _existing?.owner ?? widget.store.courseOwner;
    _monday = widget.store.courseTermMonday;
    _drafts = [_initialTime()];
    _original = _values;
  }

  late final List<Object?> _original;
  bool _confirming = false;

  List<Object?> get _values => [
    _name.text,
    _note.text,
    _monday,
    for (final draft in _drafts)
      (
        draft.id,
        draft.repeat,
        draft.day,
        draft.first,
        draft.last,
        draft.place.text,
        draft.teacher.text,
        draft.weeks.join(','),
        draft.date,
      ),
  ];
  bool get _dirty => !listEquals(_original, _values);

  void _textChanged(String _) => setState(() {});

  Future<void> _back(bool didPop, Object? _) async {
    if (didPop || _confirming || _saving) return;
    _confirming = true;
    final discard = await showWikiDialog<bool>(
      context,
      (dialog) => AlertDialog(
        title: const Text('放弃未保存的更改？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('放弃更改'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('继续编辑'),
          ),
        ],
      ),
    );
    _confirming = false;
    if (mounted && discard == true) Navigator.pop(context);
  }

  String _summary(_TimeDraft draft) {
    if (draft.repeat == _Repeat.once) {
      final date = draft.occurrence(_monday);
      return date == null ? '仅此一次' : '仅 ${date.month} 月 ${date.day} 日';
    }
    if (draft.weeks.length == 1) return '仅第 ${draft.weeks.single} 周';
    return '已选 ${draft.weeks.length} 周';
  }

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    for (final draft in [..._drafts, ..._removed]) {
      draft.dispose();
    }
    super.dispose();
  }

  Future<void> _chooseMonday() async {
    final today = chinaDay();
    final date = await showDatePicker(
      context: context,
      helpText: '选择第 1 教学周的周一',
      initialDate: _monday ?? today.subtract(Duration(days: today.weekday - 1)),
      firstDate: DateTime(today.year - 5),
      lastDate: DateTime(today.year + 3),
      selectableDayPredicate: (value) => value.weekday == DateTime.monday,
    );
    if (date != null && mounted) setState(() => _monday = calendarDate(date));
  }

  Future<void> _chooseDate(_TimeDraft draft) async {
    final monday = _monday;
    if (monday == null) return;
    final date = await showDatePicker(
      context: context,
      helpText: '选择上课日期',
      initialDate: draft.occurrence(monday),
      firstDate: monday,
      lastDate: monday.add(const Duration(days: maxPersonalWeeks * 7 - 1)),
    );
    if (date == null || !mounted) return;
    setState(() {
      draft.date = calendarDate(date);
      draft.day = date.weekday;
      draft.week = weekAt(monday, date)!;
    });
  }

  Future<void> _chooseWeeks(_TimeDraft draft) async {
    // A timetable may end before the semester. Offer the actual range by
    // number, and only when another week is present in the imported data.
    var lastScheduled = 0;
    for (final lesson in widget.store.lessons) {
      final end = lesson.weeks?.lastOrNull;
      if (end != null && end <= maxPersonalWeeks && end > lastScheduled) {
        lastScheduled = end;
      }
    }
    final weeks = await showWikiDialog<List<int>>(
      context,
      (_) => CourseWeekSelector(draft.weeks, lastScheduled),
    );
    if (weeks != null && mounted) setState(() => draft.weeks = weeks);
  }

  void _addTime() {
    final previous = _drafts.last;
    setState(
      () => _drafts.add(
        _TimeDraft(
          week: previous.week,
          day: previous.day % 7 + 1,
          first: previous.first,
          last: previous.last,
          initialTeacher: previous.teacher.text,
        ),
      ),
    );
  }

  PersonalCourse _course(List<PersonalTime> times, {String unnamed = ''}) =>
      PersonalCourse(
        id: _id,
        owner: _owner,
        term: _term,
        name: _name.text.trim().isEmpty ? unnamed : _name.text.trim(),
        note: _note.text.trim(),
        supplement: _supplement,
        times: times,
      );

  List<String> _conflicts(List<PersonalTime> times, DateTime monday) {
    final editedId = widget.edit ? _personal?.time.id : null;
    return courseConflicts(
      widget.store.displayedLessons.where(
        (item) => item is! PersonalLesson || item.time.id != editedId,
      ),
      _course(times, unnamed: '本次添加').lessons(monday),
    );
  }

  Widget _timePreview(DateTime monday) {
    final times = [for (final draft in _drafts) draft.build(monday)];
    final conflicts = _conflicts(times, monday);
    final theme = Theme.of(context);
    final palette = theme.colorScheme;
    final bells = widget.bellTimes;
    return BlogPanel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('时段预览', style: theme.textTheme.titleMedium),
          for (final time in times) ...[
            const SizedBox(height: 12),
            Text(
              [
                weekDays[(time.date?.weekday ?? time.day) - 1],
                time.first == time.last
                    ? '第 ${time.first} 节'
                    : '第 ${time.first}–${time.last} 节',
                '${bells[time.first - 1][0]}–${bells[time.last - 1][1]}',
              ].join(' · '),
              style: theme.textTheme.titleSmall,
            ),
            Text(
              [
                if (time.date case final date?)
                  '${date.month} 月 ${date.day} 日'
                else
                  '第 ${formatNumberRanges(time.weeks)} 周',
                if (time.place.isNotEmpty) time.place,
                if (time.teacher.isNotEmpty) time.teacher,
              ].join(' · '),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: palette.onSurfaceVariant,
              ),
            ),
          ],
          const Divider(height: 26),
          Row(
            children: [
              Icon(
                conflicts.isEmpty
                    ? Icons.event_available_outlined
                    : Icons.event_busy_outlined,
                size: 20,
                color: conflicts.isEmpty ? palette.primary : palette.error,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  conflicts.isEmpty ? '未发现时间冲突' : '上课时间有重叠',
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
          for (final conflict in conflicts)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(conflict, style: theme.textTheme.bodyMedium),
            ),
        ],
      ),
      quiet: true,
    );
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    if (_name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('请输入课程名称')));
      return;
    }
    FocusScope.of(context).unfocus();
    final monday = _monday;
    if (monday == null) {
      await _chooseMonday();
      return;
    }
    setState(() => _saving = true);
    try {
      final times = _drafts.map((draft) => draft.build(monday)).toList();
      final editedId = widget.edit ? _personal?.time.id : null;
      final conflicts = _conflicts(times, monday);
      if (conflicts.isNotEmpty) {
        final approved = await showWikiDialog<bool>(
          context,
          (dialog) => AlertDialog(
            title: const Text('上课时间有重叠'),
            content: SingleChildScrollView(child: Text(conflicts.join('\n'))),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text('返回修改'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: const Text('仍然保存'),
              ),
            ],
          ),
        );
        if (approved != true || !mounted) return;
      }
      final previous = _existing?.times ?? const <PersonalTime>[];
      final next = widget.edit
          ? [
              for (final time in previous)
                time.id == editedId ? times.single : time,
            ]
          : [...previous, ...times];
      await _persist(_course(next), monday);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    if (_saving) return;
    final lesson = _personal!;
    final confirmed = await showWikiDialog<bool>(
      context,
      (dialog) => AlertDialog(
        title: const Text('删除这个上课时段？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await _persist(
        lesson.course.withTimes([
          for (final time in lesson.course.times)
            if (time.id != lesson.time.id) time,
        ]),
        _monday!,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _persist(PersonalCourse course, DateTime monday) async {
    try {
      await widget.store.savePersonalCourse(course, monday: monday);
      if (mounted) Navigator.pop(context);
    } on Exception catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is FormatException ? error.message : '保存失败，请重试',
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final semester = _term.substring(_term.length - 1);
    final year = _term.substring(0, _term.length - 2);
    final splitTerm =
        MediaQuery.textScalerOf(context).scale(12) * 11 >
        MediaQuery.sizeOf(context).width - 64;
    final title = widget.edit
        ? '编辑上课时间'
        : _newCourse
        ? '添加课程'
        : '添加上课时间';
    return PopScope(
      canPop: !_saving && !_dirty,
      onPopInvokedWithResult: _back,
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(
          child: WikiPageWidth(
            maxWidth: WikiPageWidth.results(context),
            child: Form(
              key: _form,
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: WikiSections(
                        firstFlex: 2,
                        secondFlex: 3,
                        compactGap: 0,
                        first: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            BlogPanel(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    splitTerm
                                        ? '$year\n第 $semester 学期'
                                        : '$year · 第 $semester 学期',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium,
                                  ),
                                  const SizedBox(height: 10),
                                  if (_newCourse ||
                                      (widget.edit && !_supplement))
                                    TextFormField(
                                      controller: _name,
                                      onChanged: _textChanged,
                                      textInputAction: TextInputAction.next,
                                      decoration: const InputDecoration(
                                        labelText: '课程名称',
                                      ),
                                      validator: (value) =>
                                          value == null || value.trim().isEmpty
                                          ? '请输入课程名称'
                                          : null,
                                    )
                                  else
                                    Text(
                                      _name.text,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge,
                                    ),
                                  if (_newCourse ||
                                      (widget.edit && !_supplement)) ...[
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _note,
                                      onChanged: _textChanged,
                                      decoration: const InputDecoration(
                                        labelText: '备注',
                                      ),
                                    ),
                                  ],
                                  if (_monday == null)
                                    TextButton.icon(
                                      onPressed: _chooseMonday,
                                      icon: const Icon(
                                        Icons.calendar_month_outlined,
                                      ),
                                      label: const Text('设置第 1 教学周'),
                                    ),
                                ],
                              ),
                            ),
                            if (WikiPageWidth.tablet(context) &&
                                _monday != null) ...[
                              const SizedBox(height: 12),
                              _timePreview(_monday!),
                            ],
                          ],
                        ),
                        second: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final (index, draft) in _drafts.indexed) ...[
                              if (index > 0 || !WikiPageWidth.tablet(context))
                                const SizedBox(height: 12),
                              _timePanel(draft, index),
                            ],
                            if (_newCourse)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: OutlinedButton.icon(
                                  onPressed: _addTime,
                                  icon: const Icon(Icons.add),
                                  label: const Text('再加一个上课时间'),
                                ),
                              ),
                            if (widget.edit && _monday != null)
                              TextButton(
                                onPressed: _saving ? null : _delete,
                                child: const Text('删除这个时段'),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _drafts.length == 1
                                ? _summary(_drafts.single)
                                : '共 ${_drafts.length} 个时段',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 48),
                            ),
                            onPressed: _saving ? null : _save,
                            child: const Text('保存'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _timePanel(_TimeDraft draft, int index) {
    final date = draft.occurrence(_monday);
    final times = widget.bellTimes;
    return BlogPanel(
      key: ValueKey(draft.id),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_drafts.length > 1)
            Row(
              children: [
                Expanded(
                  child: Text(
                    '上课时间 ${index + 1}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: '移除这个时段',
                  onPressed: () =>
                      setState(() => _removed.add(_drafts.removeAt(index))),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          LayoutBuilder(
            builder: (context, bounds) {
              // Leave room for the checkmark without splitting a four-character
              // label across two lines when the system font is enlarged.
              final vertical =
                  MediaQuery.textScalerOf(context).scale(14) * 4 + 44 >
                  bounds.maxWidth / 2;
              final buttons = SegmentedButton<_Repeat>(
                direction: vertical ? Axis.vertical : Axis.horizontal,
                style: vertical
                    ? SegmentedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 32,
                          vertical: 6,
                        ),
                      )
                    : null,
                segments: const [
                  ButtonSegment(value: _Repeat.once, label: Text('仅此一次')),
                  ButtonSegment(value: _Repeat.weekly, label: Text('按周选择')),
                ],
                selected: {draft.repeat},
                onSelectionChanged: (value) =>
                    setState(() => draft.repeat = value.single),
              );
              return vertical ? Center(child: buttons) : buttons;
            },
          ),
          const SizedBox(height: 8),
          if (draft.repeat == _Repeat.once && date != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('上课日期'),
              subtitle: Text(
                '${date.month}月${date.day}日 · ${weekDays[date.weekday - 1]} · 第 ${weekAt(_monday!, date)} 周',
              ),
              trailing: const Icon(Icons.calendar_today_outlined),
              onTap: () => _chooseDate(draft),
            )
          else if (draft.repeat == _Repeat.weekly) ...[
            _numberField(
              '星期',
              draft.day,
              1,
              7,
              (value) => setState(() => draft.day = value),
              labels: weekDays,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('上课周次'),
              subtitle: Text(
                draft.weeks.length == 1
                    ? '第 ${draft.weeks.single} 周 · 点此选择多周'
                    : '第 ${formatNumberRanges(draft.weeks)} 周',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _chooseWeeks(draft),
            ),
          ],
          LayoutBuilder(
            builder: (context, box) {
              final startField = _numberField(
                '开始节次',
                draft.first,
                1,
                times.length,
                (value) => setState(() {
                  draft.first = value;
                  if (draft.last < value) draft.last = value;
                }),
              );
              final endField = _numberField(
                '结束节次',
                draft.last,
                draft.first,
                times.length,
                (value) => setState(() => draft.last = value),
              );
              if (box.maxWidth <
                  MediaQuery.textScalerOf(context).scale(16) * 8 + 36) {
                return Column(
                  children: [startField, const SizedBox(height: 12), endField],
                );
              }
              return Row(
                children: [
                  Expanded(child: startField),
                  const SizedBox(width: 12),
                  Expanded(child: endField),
                ],
              );
            },
          ),
          const SizedBox(height: 6),
          Text(
            '${times[draft.first - 1][0]}–${times[draft.last - 1][1]}',
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: draft.place,
            onChanged: _textChanged,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(labelText: '教室'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: draft.teacher,
            onChanged: _textChanged,
            decoration: const InputDecoration(labelText: '教师'),
          ),
        ],
      ),
    );
  }
}

Widget _numberField(
  String label,
  int value,
  int min,
  int max,
  ValueChanged<int> changed, {
  List<String>? labels,
}) => InputDecorator(
  decoration: InputDecoration(labelText: label),
  child: DropdownButtonHideUnderline(
    child: DropdownButton<int>(
      isDense: true,
      isExpanded: true,
      value: value,
      onChanged: (value) {
        if (value != null) changed(value);
      },
      items: [
        for (var number = min; number <= max; number++)
          DropdownMenuItem(
            value: number,
            child: Text(labels?[number - 1] ?? '$number'),
          ),
      ],
    ),
  ),
);
