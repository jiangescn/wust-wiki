import 'dart:convert';

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html;

import '../schedule_ranges.dart';
import 'dom.dart';

List<int> parseAcademicNumberList(String source, {required int upperBound}) {
  if (upperBound < 1 ||
      !RegExp(r'^\s*\d+\s*(?:-\s*\d+\s*)?(?:,\s*\d+\s*(?:-\s*\d+\s*)?)*$')
          .hasMatch(source)) {
    academicFail('周次或节次格式无效', 'invalid_number_list');
  }
  final result = <int>{};
  for (final part in source.split(',')) {
    final values = part.split('-').map((s) => int.tryParse(s.trim())).toList();
    final start = values.first, end = values.last;
    if (start == null ||
        end == null ||
        start < 1 ||
        end < start ||
        end > upperBound) {
      academicFail('周次或节次超出范围', 'invalid_number_list');
    }
    result.addAll(List.generate(end - start + 1, (i) => start + i));
  }
  return result.toList()..sort();
}

AcademicJson parseAcademicSchedule(
  String source, {
  required String termID,
  int maxWeek = 30,
  int maxSection = 12,
}) {
  final document = html.parse(source);
  final table = academicElement(document, 'table#kbtable');
  final rows = academicRows(table);
  if (rows.isEmpty) academicFail('课表没有表头');
  final headers = academicCells(rows.first).map(academicText).toList();
  const weekdays = ['星期一', '星期二', '星期三', '星期四', '星期五', '星期六', '星期日'];
  if (headers.length != 8 ||
      headers.skip(headers.length - 7).join('|') != weekdays.join('|')) {
    academicFail('课表星期列顺序不正确');
  }
  final lessons = <AcademicJson>[];
  final seen = <String>{};
  int gridRows = 0;
  for (final row in rows.skip(1)) {
    final cells = academicCells(row);
    if (cells.isEmpty || academicText(cells.first).startsWith('备注')) continue;
    if (cells.length != 8 ||
        cells
            .skip(1)
            .any(
              (cell) =>
                  cell.querySelectorAll('.kbcontent:not(.sykb2)').length != 1,
            )) {
      academicFail('课表缺少星期单元格');
    }
    final contents = cells
        .skip(1)
        .map((cell) => cell.querySelector('.kbcontent:not(.sykb2)')!)
        .toList();
    gridRows++;
    for (var day = 0; day < 7; day++) {
      for (final raw in contents[day].innerHtml.split(RegExp(r'-{5,}'))) {
        final block = html.parseFragment(raw);
        if (academicText(block).isEmpty) continue;
        final parts = block.nodes.whereType<Text>().map((n) => n.data.trim());
        final groupLabel = RegExp(r'^[(（]分组');
        final name = parts
            .where((text) => !groupLabel.hasMatch(text) && text.isNotEmpty)
            .join(' ');
        if (name.isEmpty) academicFail('课程缺少名称');
        final time = block.querySelectorAll('font[title="周次(节次)"]');
        if (time.length != 1) academicFail('课程缺少或重复时间');
        final match = RegExp(
          r'^\s*(.+?)\s*[(（]([单双]?)周[)）]\s*\[([\d,，、\s–—-]+)节\]\s*$',
        ).firstMatch(academicText(time.single));
        if (match == null) academicFail('课程时间格式不受支持', 'invalid_time_format');
        final weeks = scheduleWeeks('${match[1]}${match[2]}', limit: maxWeek);
        if (weeks == null || weeks.isEmpty)
          academicFail('无效的上课周次', 'invalid_time_format');
        final sections = parseAcademicNumberList(
          match[3]!
              .replaceAll(RegExp('[，、]'), ',')
              .replaceAll(RegExp('[–—]'), '-'),
          upperBound: maxSection,
        );
        String field(String title) => block
            .querySelectorAll('font[title="$title"]')
            .map(academicText)
            .join(' ');
        final lesson = <String, dynamic>{
          'name': name,
          'code': field('课程编号'),
          'group': field('分组名').isNotEmpty
              ? field('分组名')
              : parts.where(groupLabel.hasMatch).join(' '),
          'teacher': field('老师'),
          'teachingClass': field('课堂名称'),
          'location': field('教室'),
          'day': day + 1,
          'weeks': weeks.join(','),
          'sections': sections.join(','),
        };
        if (seen.add(jsonEncode(lesson))) lessons.add(lesson);
      }
    }
  }
  if (gridRows == 0) academicFail('未找到课表数据网格');
  lessons.sort((a, b) {
    var order = (a['day'] as int).compareTo(b['day'] as int);
    if (order != 0) return order;
    order = int.parse((a['sections'] as String).split(',').first)
        .compareTo(int.parse((b['sections'] as String).split(',').first));
    return order != 0 ? order : jsonEncode(a).compareTo(jsonEncode(b));
  });
  final term = RegExp(r'^(\d{4}-\d{4})-([12])$').firstMatch(termID);
  if (term == null) academicFail('学期编号格式无效', 'invalid_term');
  return {
    'provider': 'wust-local',
    'schoolYear': term[1],
    'semester': int.parse(term[2]!),
    'lessons': lessons,
  };
}
