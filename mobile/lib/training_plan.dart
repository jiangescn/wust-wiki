import 'foundation/plan_table.dart';

export 'foundation/plan_table.dart' show PlanTable;

class PlanPart {
  const PlanPart.text(this.text) : table = null;
  const PlanPart.grid(this.table) : text = '';
  final String text;
  final PlanTable? table;
}

class TrainingPlan {
  const TrainingPlan(this.courses, this.notes);
  final List<PlanTable> courses;
  final List<PlanPart> notes;
  bool get isEmpty => courses.isEmpty && notes.isEmpty;

  static final _heading = RegExp(r'^(?:第?[一二三四五六七八九十\d]+[.、章节．])?课程设置总表[：:]?$');
  // Some Word exports embed the very same bilingual introduction in
  // multiple numbered sections. Match a complete run from the plan title,
  // never individual paragraphs, course rows, or text across an appendix.
  static final _chapter = RegExp(r'^([一二三四五六七八九十]+)[、.．]');
  // Word can strip spaces from the second copy of English text and split
  // its paragraphs differently. Compare the text only, preserving the first
  // copy verbatim. Both sides must end at a whole paragraph boundary.
  static String _compareText(String text) =>
      PlanTable.compact(text).replaceAll('\u200b', '');

  static int _repeatedEnd(List<PlanPart> notes, int first, int copy) {
    var left = first, right = copy, end = copy, matched = 0;
    var a = '', b = '', x = 0, y = 0;
    var introduction = false, goals = false, hasBody = false;
    while (true) {
      if (x == a.length) {
        if (left >= copy || notes[left].table != null) break;
        final original = notes[left++].text;
        a = _compareText(original);
        x = 0;
        final number = a.length < 64 ? _chapter.firstMatch(a)?.group(1) : null;
        if (number == '一') introduction = true;
        if (introduction && number == '二') goals = true;
        if (goals && number == null && a.length >= 40) hasBody = true;
      }
      if (y == b.length) {
        if (right >= notes.length || notes[right].table != null) break;
        b = _compareText(notes[right++].text);
        y = 0;
      }
      while (x < a.length && y < b.length) {
        if (a.codeUnitAt(x++) != b.codeUnitAt(y++)) return end;
        matched++;
      }
      if (x == a.length && y == b.length && hasBody && matched >= 300) {
        end = right;
      }
    }
    return end;
  }

  factory TrainingPlan.forReading(
    List<PlanTable> courses,
    List<PlanPart> notes,
  ) {
    final titles = <String, int>{};
    final visible = <PlanPart>[];
    var kept = 0;
    for (var i = 0; i < notes.length; i++) {
      final part = notes[i];
      if (part.table != null) {
        titles.clear();
        continue;
      }
      if (part.text.length > 80) continue;
      final title = _compareText(part.text);
      if (!title.contains('培养方案')) continue;
      final first = titles.putIfAbsent(title, () => i);
      if (first == i) continue;
      final end = _repeatedEnd(notes, first, i);
      if (end == i) continue;

      var start = i;
      // The short line immediately before the title may be part of the
      // repeated letterhead. Keep a different label or a different year.
      if (first > 0 && i > kept) {
        final prefix = notes[i - 1].text;
        if (prefix.isNotEmpty &&
            prefix.length <= 80 &&
            _compareText(prefix) == _compareText(notes[first - 1].text) &&
            !_chapter.hasMatch(prefix)) {
          start--;
        }
      }
      visible.addAll(notes.getRange(kept, start));
      kept = end;
      i = end - 1;
    }
    if (kept == 0) return TrainingPlan(courses, notes);
    visible.addAll(notes.getRange(kept, notes.length));
    return TrainingPlan(courses, visible);
  }

  factory TrainingPlan.fromResult(Map<String, dynamic> data) {
    final courses = <PlanTable>[];
    final notes = <PlanPart>[];
    void prose(Object? raw) {
      final text = raw?.toString().trim() ?? '';
      if (text.isNotEmpty) notes.add(PlanPart.text(text));
    }

    void add(PlanTable table) {
      if (!table.isCourses) {
        notes.add(PlanPart.grid(table));
        return;
      }
      final previous = courses
          .where(
            (s) =>
                s.columns.length == table.columns.length &&
                s.columns.asMap().entries.every(
                  (e) => table.columns[e.key] == e.value,
                ),
          )
          .firstOrNull;
      if (previous == null) {
        courses.add(table);
      } else {
        previous.rows.addAll(table.rows);
      }
    }

    final blocks = data['blocks'];
    if (blocks is List) {
      for (final block in blocks.whereType<Map>()) {
        final source = block['grid'];
        if (block['type'] == 'table' && source is List) {
          final grid = <List<String>>[
            for (final row in source.whereType<List>())
              if (row.isNotEmpty)
                [for (final field in row) field?.toString().trim() ?? ''],
          ];
          if (grid.isNotEmpty) {
            add(PlanTable.parse(grid));
            continue;
          }
        }
        prose(block['text']);
      }
    }
    if (courses.isEmpty && data['rows'] is List) {
      final records = <Map<String, String>>[];
      final keys = <String>{};
      for (final item in (data['rows'] as List).whereType<Map>()) {
        if (item['fields'] is! List) continue;
        final fields = <String, String>{
          for (final f in (item['fields'] as List).whereType<Map>())
            if (f['name'] is String)
              PlanTable.fieldName(f['name']): f['value']?.toString() ?? '',
        };
        if (PlanTable.courseFields.every(fields.containsKey)) {
          keys.addAll(fields.keys);
          records.add(fields);
        } else if (fields.containsKey('培养方案')) {
          prose(fields['培养方案']);
        } else {
          prose(
            [
              item['title'],
              for (final f in fields.entries) '${f.key}  ${f.value}',
            ].join('\n'),
          );
        }
      }
      if (records.isNotEmpty) {
        add(
          PlanTable(keys.toList(), [
            for (final row in records) [for (final key in keys) row[key] ?? ''],
          ]),
        );
      }
    }
    if (courses.isNotEmpty) {
      notes.removeWhere(
        (part) =>
            part.table == null &&
            _heading.hasMatch(PlanTable.compact(part.text)),
      );
    }
    if (notes.isEmpty && courses.isEmpty) prose(data['body']);
    return TrainingPlan.forReading(courses, notes);
  }
}
