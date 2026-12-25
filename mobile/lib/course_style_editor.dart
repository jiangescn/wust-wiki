import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'academic.dart';
import 'balanced_text.dart';
import 'blog_surface.dart';
import 'color_picker.dart';
import 'course_tile.dart';
import 'personal_schedule.dart';
import 'wiki_glass.dart';
import 'wiki_motion.dart';
import 'wiki_style.dart';

int _rgb(Color color) => color.toARGB32() & 0xffffff;

class CourseStyleEditor extends StatefulWidget {
  const CourseStyleEditor({
    required this.initial,
    required this.lessons,
    super.key,
  });
  final WikiDesign initial;
  final List<Lesson> lessons;

  @override
  State<CourseStyleEditor> createState() => _CourseStyleEditorState();
}

class _CourseStyleEditorState extends State<CourseStyleEditor> {
  late WikiDesign draft = widget.initial;
  CoursePreferences get prefs => draft.courses;
  late final courses = (<String, Lesson>{
    for (final course in widget.lessons) course.name: course,
  }.values.toList()..sort((a, b) => a.name.compareTo(b.name)));

  void change(WikiDesign next) => setState(() => draft = next);
  void setPrefs(CoursePreferences next) =>
      change(draft.copyWith(courses: next));

  List<int> colors(CoursePalette palette) {
    final scheme = Theme.of(context).colorScheme;
    final option = prefs.copyWith(palette: palette);
    return List.generate(
      CoursePreferences.count,
      (index) => _rgb(
        coursePaletteTone(
          scheme,
          index,
          option,
          classic: WikiStyle.classic(context),
        ).fill,
      ),
    );
  }

  void choose(CoursePalette choice) {
    var next = prefs.copyWith(palette: choice);
    if (choice == CoursePalette.custom && prefs.swatches.isEmpty) {
      next = next.copyWith(swatches: colors(prefs.palette));
    }
    // A group background selected in Settings can mask all swatches. Retain
    // its independent accent, and leave all individual overrides in place.
    final group = draft.style(ColorZone.lessons);
    change(
      draft
          .paint(ColorZone.lessons, AreaStyle(accent: group.accent))
          .copyWith(courses: next),
    );
  }

  Future<void> changeSlot(int index) async {
    final next = prefs.swatches.toList();
    final value = await pickRgb(context, next[index]);
    if (!mounted || value == null) return;
    next[index] = value;
    setPrefs(prefs.copyWith(swatches: next));
  }

  Future<void> edit(int index) async {
    final result = await editCourseLook(
      context,
      design: draft,
      course: courses[index],
      index: index,
    );
    if (result != null && mounted) change(result.design);
  }

  Widget section(String label, Widget child) => Padding(
    padding: const EdgeInsets.only(top: 15),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
          child: Text(
            label,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        child,
      ],
    ),
  );

  Widget paletteButton(CoursePalette palette, double width) {
    final current =
        prefs.palette == palette &&
        draft.style(ColorZone.lessons).mode == SurfaceMode.normal;
    final scheme = Theme.of(context).colorScheme;
    final swatches = colors(
      palette == CoursePalette.custom && prefs.swatches.isEmpty
          ? prefs.palette
          : palette,
    );
    return SizedBox(
      width: width,
      child: Semantics(
        selected: current,
        button: true,
        child: Material(
          color: current
              ? scheme.secondaryContainer
              : scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('course-palette-${palette.name}'),
            onTap: () => choose(palette),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 9, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          palette.label,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: current
                                    ? scheme.onSecondaryContainer
                                    : scheme.onSurface,
                              ),
                        ),
                      ),
                      if (current)
                        Icon(
                          Icons.check_circle_rounded,
                          color: scheme.onSecondaryContainer,
                          size: 18,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 18,
                    child: Row(
                      children: [
                        for (final rgb in swatches)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 1,
                              ),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: opaque(rgb),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const SizedBox.expand(),
                              ),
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

  Widget tile(String name, bool current, ValueChanged<bool> onChanged) =>
      wikiSwitchTile(
        context,
        title: Text(name),
        value: current,
        onChanged: onChanged,
      );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final height = MediaQuery.sizeOf(context).height;
    final group = draft.style(ColorZone.lessons);
    final editable = prefs.palette == CoursePalette.custom;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const FittedBox(fit: BoxFit.scaleDown, child: Text('课表样式')),
        actions: [
          IconButton(
            tooltip: '重置课表样式',
            onPressed: () {
              final base = Map.of(draft.areas)
                ..removeWhere(
                  (k, _) =>
                      k == ColorZone.lessons.name || k.startsWith('course:'),
                );
              change(
                draft.copyWith(
                  courses: const CoursePreferences(),
                  showTeachers: false,
                  showRooms: true,
                  areas: base,
                ),
              );
            },
            icon: const Icon(Icons.restart_alt_rounded),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, draft),
            child: const Text('保存'),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (height >= 410)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                child: CourseStrip(
                  design: draft,
                  courses: courses,
                  onSelected: edit,
                ),
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                children: [
                  if (height < 410)
                    CourseStrip(
                      design: draft,
                      courses: courses,
                      onSelected: edit,
                    ),
                  section(
                    '课程配色',
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (group.mode != SurfaceMode.normal)
                          const Padding(
                            padding: EdgeInsets.only(bottom: 8),
                            child: BalancedText('当前使用统一底色。选择配色后保留单科设置。'),
                          ),
                        LayoutBuilder(
                          builder: (context, bounds) {
                            final n =
                                (bounds.maxWidth /
                                        math.max(
                                          140,
                                          MediaQuery.textScalerOf(context)
                                              .scale(90),
                                        ))
                                    .floor()
                                    .clamp(1, 3);
                            final unit = (bounds.maxWidth - (n - 1) * 8) / n;
                            return Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final palette in CoursePalette.values)
                                  paletteButton(palette, unit),
                              ],
                            );
                          },
                        ),
                        WikiSwap(
                          showSecond: editable,
                          first: const SizedBox.shrink(),
                          second: Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: _ColorRow(
                              colors: prefs.swatches,
                              onPick: changeSlot,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  section(
                    '字体颜色',
                    BlogPanel(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              for (final ink in CourseInk.values)
                                ChoiceChip(
                                  label: Text(ink.label),
                                  selected: prefs.ink == ink,
                                  onSelected: (_) =>
                                      setPrefs(prefs.copyWith(ink: ink)),
                                ),
                            ],
                          ),
                          if (prefs.ink == CourseInk.color)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('文字颜色'),
                              subtitle: Text(hexColor(prefs.color)),
                              trailing: ColorDot(opaque(prefs.color)),
                              onTap: () async {
                                final rgb = await pickRgb(context, prefs.color);
                                if (mounted && rgb != null)
                                  setPrefs(prefs.copyWith(color: rgb));
                              },
                            ),
                          if (prefs.ink == CourseInk.tonal)
                            const Padding(
                              padding: EdgeInsets.only(top: 6),
                              child: BalancedText('浅底加深文字，深底提亮文字。'),
                            ),
                        ],
                      ),
                      quiet: true,
                    ),
                  ),
                  section(
                    '换行方式',
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final wrap in CourseWrap.values)
                          ChoiceChip(
                            label: Text(wrap.label),
                            selected: prefs.wrap == wrap,
                            onSelected: (_) =>
                                setPrefs(prefs.copyWith(wrap: wrap)),
                          ),
                      ],
                    ),
                  ),
                  section(
                    '课程格内容',
                    BlogPanel(
                      Column(
                        children: [
                          tile(
                            '课程名称',
                            prefs.showName,
                            (v) => setPrefs(prefs.copyWith(showName: v)),
                          ),
                          tile(
                            '教室',
                            draft.showRooms,
                            (v) => change(draft.copyWith(showRooms: v)),
                          ),
                          tile(
                            '教师',
                            draft.showTeachers,
                            (v) => change(draft.copyWith(showTeachers: v)),
                          ),
                          tile(
                            '节次',
                            prefs.sections,
                            (v) => setPrefs(prefs.copyWith(sections: v)),
                          ),
                          tile(
                            '其他周课程',
                            prefs.otherWeeks,
                            (v) => setPrefs(prefs.copyWith(otherWeeks: v)),
                          ),
                        ],
                      ),
                      padding: EdgeInsets.zero,
                      quiet: true,
                    ),
                  ),
                  if (courses.isNotEmpty)
                    section(
                      '单科设置',
                      BlogPanel(
                        Column(
                          children: [
                            for (final (index, lesson) in courses.indexed)
                              ListTile(
                                key: ValueKey('course-style-$index'),
                                leading: ColorDot(
                                  courseCellColors(
                                    draft,
                                    scheme,
                                    lesson.name,
                                    index,
                                    classic: WikiStyle.classic(context),
                                  ).fill,
                                ),
                                title: BalancedText(lesson.name),
                                subtitle: prefs.aliases.containsKey(lesson.name)
                                    ? BalancedText(prefs.aliases[lesson.name]!)
                                    : null,
                                trailing: const Icon(
                                  Icons.chevron_right_rounded,
                                ),
                                onTap: () => edit(index),
                              ),
                          ],
                        ),
                        padding: EdgeInsets.zero,
                        quiet: true,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tapping any real lesson in the preview opens the same editor as a
/// long press in the timetable. Demo cells are only shown before import.
class CourseStrip extends StatelessWidget {
  const CourseStrip({
    required this.design,
    required this.courses,
    this.onSelected,
    super.key,
  });
  final WikiDesign design;
  final List<Lesson> courses;
  final ValueChanged<int>? onSelected;
  static final _example = [
    for (final (i, name) in [
      '线性代数',
      '大学英语',
      '大学物理',
      '高等数学',
      '程序设计',
      '概率论',
      '工程制图',
    ].indexed)
      Lesson({
        'name': name,
        'sections': '1-2',
        'location': '教三楼${301 + i}',
        'teacher': '陈老师',
      }),
  ];

  @override
  Widget build(BuildContext context) {
    final items = courses.isEmpty ? _example : courses;
    return WikiStyle(
      look: WikiStyle.of(context),
      design: design,
      child: LayoutBuilder(
        builder: (context, box) {
          final width = ((box.maxWidth - 18) / 7).clamp(36.0, 62.0);
          final height = math.max(
            106.0,
            (MediaQuery.sizeOf(context).height * .14).clamp(104.0, 136.0),
          );
          return SizedBox(
            height: height,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 3),
              itemBuilder: (_, index) => SizedBox(
                width: width,
                child: CourseTile(
                  key: ValueKey('course-sample-$index'),
                  course: items[index],
                  colorIndex: index,
                  open: courses.isEmpty || onSelected == null
                      ? null
                      : () => onSelected!(index),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ColorRow extends StatelessWidget {
  const _ColorRow({required this.colors, required this.onPick, this.selected});
  final List<int> colors;
  final int? selected;
  final ValueChanged<int> onPick;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = box.maxWidth >= 8 * 44 ? 8 : 4;
      return Wrap(
        children: [
          for (final (index, rgb) in colors.indexed)
            Semantics(
              button: true,
              selected: rgb == selected,
              child: Tooltip(
                message: '第 ${index + 1} 色 · ${hexColor(rgb)}',
                child: InkWell(
                  key: ValueKey('course-swatch-$index'),
                  onTap: () => onPick(index),
                  borderRadius: BorderRadius.circular(24),
                  child: SizedBox(
                    width: (box.maxWidth / columns).floorToDouble(),
                    height: 48,
                    child: Center(
                      child: ColorDot(
                        opaque(rgb),
                        selected: rgb == selected,
                        icon: selected == null ? Icons.edit_outlined : null,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

typedef _CourseResult = ({WikiDesign design, bool manage});

Future<_CourseResult?> editCourseLook(
  BuildContext context, {
  required WikiDesign design,
  required Lesson course,
  required int index,
  bool canManage = false,
}) => showWikiSheet<_CourseResult>(
  context,
  (_) => _CourseLook(
    initial: design,
    lesson: course,
    index: index,
    canManage: canManage,
  ),
);

class _CourseLook extends StatefulWidget {
  const _CourseLook({
    required this.initial,
    required this.lesson,
    required this.index,
    required this.canManage,
  });
  final WikiDesign initial;
  final Lesson lesson;
  final int index;
  final bool canManage;

  @override
  State<_CourseLook> createState() => _CourseLookState();
}

class _CourseLookState extends State<_CourseLook> {
  String get name => widget.lesson.name;
  String get keyName => WikiDesign.course(name);
  late final input = TextEditingController(
    text: widget.initial.courses.aliases[name] ?? name,
  );
  late final initial = widget.initial.style(keyName);
  late int? fill = initial.mode == SurfaceMode.custom
      ? initial.background
      : null;
  late int? accent = initial.accent;
  late SurfaceMode mode = initial.mode;

  WikiDesign get draft => widget.initial
      .paint(
        keyName,
        AreaStyle(
          mode: mode,
          background: fill,
          accent: accent,
          strength: initial.strength,
        ),
      )
      .copyWith(courses: widget.initial.courses.named(name, input.text));

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void setColor(int rgb) => setState(() {
    mode = SurfaceMode.custom;
    fill = rgb;
  });

  void finish(bool manage) =>
      Navigator.pop(context, (design: draft, manage: manage));

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final classic = WikiStyle.classic(context);
    final local = draft;
    final current = courseCellColors(
      local,
      scheme,
      name,
      widget.index,
      classic: classic,
    );
    final swatches = List.generate(
      CoursePreferences.count,
      (i) => _rgb(
        coursePaletteTone(scheme, i, local.courses, classic: classic).fill,
      ),
    );
    final isPersonal = widget.lesson is PersonalLesson;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: BalancedText(
                      name,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  TextButton(
                    onPressed: () => finish(false),
                    child: const Text('保存'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  WikiStyle(
                    look: WikiStyle.of(context),
                    design: local,
                    child: SizedBox(
                      width: ((MediaQuery.sizeOf(context).width - 66) / 7)
                          .clamp(36.0, 64.0),
                      height: 120,
                      child: CourseTile(
                        course: widget.lesson,
                        colorIndex: widget.index,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextField(
                      key: const ValueKey('course-alias'),
                      controller: input,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 80,
                      keyboardType: TextInputType.multiline,
                      textInputAction: TextInputAction.newline,
                      decoration: InputDecoration(
                        labelText: '课表显示名',
                        hintText: name,
                        helperText: local.courses.wrap == CourseWrap.compact
                            ? '单行模式会合并换行'
                            : '回车换行，留空恢复原名',
                        helperMaxLines: 3,
                        counterText: '',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text('课程底色', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 6),
              _ColorRow(
                colors: swatches,
                onPick: (index) => setColor(swatches[index]),
                selected: fill ?? -1,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: ColorDot(current.fill),
                title: const Text('自定义底色'),
                subtitle: Text(hexColor(_rgb(current.fill))),
                trailing: const Icon(Icons.colorize_rounded),
                onTap: () async {
                  final value = await pickRgb(context, _rgb(current.fill));
                  if (value != null && mounted) setColor(value);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: ColorDot(current.accent),
                title: const Text('强调色'),
                subtitle: BalancedText(
                  accent == null ? '跟随配色' : hexColor(accent!),
                ),
                trailing: const Icon(Icons.colorize_rounded),
                onTap: () async {
                  final value = await pickRgb(context, _rgb(current.accent));
                  if (value != null && mounted) setState(() => accent = value);
                },
              ),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton(
                    onPressed: () => setState(() {
                      input.text = name;
                      mode = SurfaceMode.normal;
                      fill = null;
                      accent = null;
                    }),
                    child: const Text('恢复默认'),
                  ),
                  if (widget.canManage)
                    FilledButton.tonalIcon(
                      onPressed: () => finish(true),
                      icon: const Icon(Icons.schedule_rounded),
                      label: Text(isPersonal ? '编辑上课时间' : '添加上课时间'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
