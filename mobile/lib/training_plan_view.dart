import 'package:flutter/material.dart';

import 'balanced_text.dart';
import 'training_plan.dart';
import 'plan_grid.dart';
import 'wiki_style.dart';
import 'wiki_glass.dart';
import 'wiki_motion.dart';

/// Tabs are tap-only. Horizontal drags belong exclusively to the wide grid.
/// Keeping the two viewports alive also preserves both scroll offsets.
class TrainingPlanReader extends StatefulWidget {
  const TrainingPlanReader(this.plan, {this.extras = const [], super.key});
  final TrainingPlan plan;
  final List<Widget> extras;

  @override
  State<TrainingPlanReader> createState() => _TrainingPlanReaderState();
}

class _TrainingPlanReaderState extends State<TrainingPlanReader> {
  final prose = ScrollController();
  bool reading = false;
  bool opened = false;
  late Widget _courses = _PlanCourses(widget.plan.courses);
  late Widget _notes = _PlanProse(widget.plan, widget.extras, prose);

  @override
  void didUpdateWidget(TrainingPlanReader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.plan != widget.plan) {
      _courses = _PlanCourses(widget.plan.courses);
    }
    if (oldWidget.plan != widget.plan || oldWidget.extras != widget.extras) {
      _notes = _PlanProse(widget.plan, widget.extras, prose);
    }
    if (widget.plan.notes.isEmpty && widget.extras.isEmpty) reading = false;
  }

  @override
  void dispose() {
    prose.dispose();
    super.dispose();
  }

  void select(bool next) {
    if (next == reading) return;
    FocusScope.of(context).unfocus();
    setState(() {
      reading = next;
      opened = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.plan.courses.isEmpty) return _notes;
    final hasNotes = widget.plan.notes.isNotEmpty || widget.extras.isNotEmpty;
    final c = Theme.of(context).colorScheme;
    final lens =
        hasNotes &&
        WikiStyle.glass(context, GlassArea.filters) &&
        MediaQuery.textScalerOf(context).scale(14) * 14 + 76 <
            MediaQuery.sizeOf(context).width;
    return Column(
      children: [
        if (lens)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: WikiGlassSegments(
              labels: const ['课程设置总表', '方案正文'],
              selected: reading ? 1 : 0,
              onSelected: (index) => select(index == 1),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                for (final entry in {
                  false: '课程设置总表',
                  if (hasNotes) true: '方案正文',
                }.entries)
                  Expanded(
                    child: Material(
                      color: reading == entry.key
                          ? c.primaryContainer
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(
                        context.design.corner(20),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Semantics(
                        selected: reading == entry.key,
                        button: true,
                        child: InkWell(
                          onTap: () => select(entry.key),
                          child: Container(
                            alignment: Alignment.center,
                            height: 44,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                entry.value,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: reading == entry.key
                                      ? c.onPrimaryContainer
                                      : c.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: WikiSlidingPanes(
            showSecond: reading,
            first: _courses,
            second: opened && hasNotes ? _notes : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }
}

class _PlanProse extends StatelessWidget {
  const _PlanProse(this.plan, this.extras, this.controller);
  final TrainingPlan plan;
  final List<Widget> extras;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final parts = plan.notes;
    var tables = 0;
    final indices = [
      for (final part in parts)
        if (part.table != null) ++tables else 0,
    ];
    // A SelectableText per paragraph adds an EditableText and a competing
    // vertical scrollable for every paragraph. Select across ordinary Text
    // instead, leaving the document as the only vertical drag target.
    return SelectionArea(
      child: ListView.builder(
        primary: false,
        controller: controller,
        key: const PageStorageKey('plan-prose'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
        itemCount: extras.length + parts.length,
        itemBuilder: (context, i) {
          if (i < extras.length) return extras[i];
          final n = i - extras.length;
          final part = parts[n], grid = part.table;
          if (grid != null) {
            final caption =
                n > 0 &&
                    parts[n - 1].text.length < 40 &&
                    parts[n - 1].text.contains('表')
                ? parts[n - 1].text
                : '附表 ${indices[n]}';
            return Card(
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                leading: const Icon(Icons.table_chart_outlined),
                title: BalancedText(caption),
                subtitle: Text(
                  '${grid.rows.length} 行 · ${grid.columns.length} 列',
                ),
                trailing: const Icon(Icons.open_in_full_rounded),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      appBar: AppBar(
                        title: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(caption),
                        ),
                      ),
                      body: SafeArea(
                        child: PlanGrid(table: grid, rows: grid.rows),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }
          if (n + 1 < parts.length &&
              parts[n + 1].table != null &&
              part.text.length < 40 &&
              part.text.contains('表'))
            return const SizedBox.shrink();
          final heading =
              part.text.length < 64 &&
              (n == 0 ||
                  RegExp(r'^(第[一二三四五六七八九十\d]+[章节]|[一二三四五六七八九十]+[、.]|[IVX]+\.)')
                      .hasMatch(part.text));
          return Padding(
            padding: EdgeInsets.fromLTRB(4, heading ? 10 : 0, 4, 12),
            child: Text(
              part.text,
              style: heading
                  ? type.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      height: 1.55,
                    )
                  : type.bodyLarge?.copyWith(height: 1.65),
            ),
          );
        },
      ),
    );
  }
}

class _PlanCourses extends StatefulWidget {
  const _PlanCourses(this.tables);
  final List<PlanTable> tables;
  @override
  State<_PlanCourses> createState() => _PlanCoursesState();
}

class _PlanCoursesState extends State<_PlanCourses> {
  final search = TextEditingController();
  int active = 0;

  String? term;
  final vertical = ScrollController(), horizontal = ScrollController();
  PlanTable get table => widget.tables[active];

  @override
  void dispose() {
    search.dispose();
    vertical.dispose();
    horizontal.dispose();
    super.dispose();
  }

  void resetScroll() {
    for (final controller in [horizontal, vertical]) {
      if (controller.hasClients) controller.jumpTo(0);
    }
  }

  @override
  void didUpdateWidget(_PlanCourses oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (active >= widget.tables.length) active = 0;
    if (term != null && !table.terms.contains(term)) term = null;
  }

  @override
  Widget build(BuildContext context) {
    final visible = table.filter(search.text, term);
    final terms = table.terms;
    final compact =
        MediaQuery.sizeOf(context).height < 440 ||
        MediaQuery.viewInsetsOf(context).bottom > 0;

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(12, compact ? 0 : 10, 12, 8),
          child: Row(
            children: [
              if (widget.tables.length > 1)
                PopupMenuButton<int>(
                  popUpAnimationStyle: WikiMotion.menuStyle(context),
                  tooltip: '切换课程表',
                  itemBuilder: (_) => [
                    for (final (index, _) in widget.tables.indexed)
                      PopupMenuItem(
                        value: index,
                        child: Text('课程表 ${index + 1}'),
                      ),
                  ],
                  onSelected: (next) {
                    resetScroll();
                    setState(() {
                      active = next;
                      term = null;
                      search.clear();
                    });
                  },
                  icon: const Icon(Icons.table_chart_outlined),
                ),
              Expanded(
                child: TextField(
                  controller: search,
                  key: const ValueKey('plan-search'),
                  textInputAction: TextInputAction.search,
                  onChanged: (_) {
                    resetScroll();
                    setState(() {});
                  },
                  decoration: InputDecoration(
                    isDense: true,
                    hint: const FittedBox(
                      alignment: AlignmentDirectional.centerStart,
                      fit: BoxFit.scaleDown,
                      child: Text('课程或编号'),
                    ),
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: '清空搜索',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () {
                              search.clear();
                              resetScroll();
                              setState(() {});
                            },
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (terms.isNotEmpty)
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * .36,
                  ),
                  child: PopupMenuButton<String>(
                    popUpAnimationStyle: WikiMotion.menuStyle(context),
                    key: const ValueKey('plan-filter'),
                    tooltip: '筛选开设学期',
                    initialValue: term ?? '',
                    onSelected: (next) {
                      resetScroll();
                      setState(() => term = next.isEmpty ? null : next);
                    },
                    itemBuilder: (_) => [
                      for (final t in ['', ...terms])
                        CheckedPopupMenuItem(
                          value: t,
                          checked: t == (term ?? ''),
                          child: Text(termLabel(t)),
                        ),
                    ],
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      height: 48,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(
                          context.design.corner(18),
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              termLabel(term ?? ''),
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSecondaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Icon(
                              Icons.arrow_drop_down_rounded,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSecondaryContainer,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? const Center(child: Text('没有匹配的课程'))
              : PlanGrid(
                  table: table,
                  rows: visible,
                  vertical: vertical,
                  horizontal: horizontal,
                ),
        ),
      ],
    );
  }

  String termLabel(String t) => t.isEmpty
      ? '全部学期'
      : int.tryParse(t) == null
      ? t
      : '第 $t 学期';
}
