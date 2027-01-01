import 'package:html/dom.dart';
import 'package:html/parser.dart' as html;

import '../plan_table.dart';
import 'credit_values.dart';
import 'dom.dart';

/// Expands merged cells only inside a single HTML row group. Nested tables are
/// excluded from row enumeration, and conflicting/oversized spans fail closed.
List<List<String>> academicTableGrid(Element table) {
  final rows = academicRows(table);
  if (rows.isEmpty || rows.length > 4096) academicFail('培养方案表格大小无效');
  final grid = List.generate(rows.length, (_) => <int, String>{});
  var count = 0;
  for (var r = 0; r < rows.length; r++) {
    var column = 0;
    var remaining = 0;
    for (
      var i = r;
      i < rows.length && identical(rows[i].parent, rows[r].parent);
      i++
    ) {
      remaining++;
    }
    for (final cell in academicCells(rows[r])) {
      while (grid[r].containsKey(column)) {
        column++;
      }
      int span(String attr) {
        if (!cell.attributes.containsKey(attr)) return 1;
        final raw = cell.attributes[attr]!.trim();
        final value = RegExp(r'^\d+$').hasMatch(raw) ? int.tryParse(raw) : null;
        if (value == null || (value == 0 && attr != 'rowspan'))
          academicFail('培养方案合并单元格跨度无效');
        return value == 0 ? remaining : value;
      }

      final rs = span('rowspan'), cs = span('colspan');
      if (rs > remaining || cs > 256 - column || count + rs * cs > 262144)
        academicFail('培养方案跨度越界或内容过大');
      for (var y = r; y < r + rs; y++) {
        for (var x = column; x < column + cs; x++) {
          if (grid[y].containsKey(x)) academicFail('培养方案单元格重叠');
          grid[y][x] = academicText(cell);
          count++;
        }
      }
      column += cs;
    }
  }
  final width = grid
      .expand((r) => r.keys)
      .fold<int>(0, (n, x) => x + 1 > n ? x + 1 : n);
  if (width == 0) academicFail('培养方案表格为空');
  return [
    for (final row in grid) [for (var x = 0; x < width; x++) row[x] ?? ''],
  ];
}

AcademicJson parseAcademicTrainingPlan(
  String source, {
  String courseName = '',
  String termID = '',
}) {
  // The Word export sometimes removes the space before the first
  // attribute. Recover actual table boundaries before HTML5 parsing moves
  // their child paragraphs out of the table. Never infer missing checkmarks.
  var recoveredTable = false;
  final document = html.parse(
    source.replaceAllMapped(
      RegExp(
        r'<(p|span|table|thead|tbody|tfoot|tr|td|th)(?=(?:style|class|width|height|border|rowspan|colspan|cellspacing|cellpadding|valign|align|lang)\s*=)',
        caseSensitive: false,
      ),
      (match) {
        if (match[1]!.toLowerCase() == 'table') recoveredTable = true;
        return '<${match[1]} ';
      },
    ),
  );
  // Repairing a Word table can expose an id="mxh" that the original
  // markup hid. It is still a document with paragraphs and other tables.
  final hasCourseGrid = document.querySelector('#dataList table#mxh') != null;
  if ((!hasCourseGrid ||
          (recoveredTable && courseName.isEmpty && termID.isEmpty)) &&
      isAcademicWordTrainingPlan(document, source)) {
    return _wordTrainingPlan(
      document,
      source,
      courseName: courseName,
      termID: termID,
    );
  }
  final root = academicElement(document, '#dataList');
  final courses = academicElement(root, 'table#mxh');
  for (final table in root.querySelectorAll('table')) {
    var depth = 0;
    var parent = table.parent;
    while (parent != null && !identical(parent, root)) {
      if (parent.localName == 'table') depth++;
      parent = parent.parent;
    }
    if (depth > 16) academicFail('培养方案嵌套过深', 'content_too_large');
    if (!identical(table, courses)) academicTableGrid(table);
  }
  final captions = root.children
      .where((e) => e.localName == 'caption')
      .toList();
  if (captions.length != 1 || academicText(captions.single).isEmpty)
    academicFail('培养方案缺少标题');
  // Both exports use the same merged hour columns. Read the complete
  // header before constructing any maps so repeated headings cannot
  // overwrite an adjacent value.
  final table = PlanTable.parse(academicTableGrid(courses));
  if (!table.isCourses) academicFail('培养方案缺少课程列');
  final result = <AcademicJson>[];
  for (final row in table.rows) {
    final values = Map<String, String>.fromIterables(table.columns, row);
    if (table.summary(row)) {
      if (courseName.isEmpty && termID.isEmpty) {
        result.add(academicRow(values['课程名称']!, values));
      }
      continue;
    }
    if (values['课程编号']!.isEmpty || values['课程名称']!.isEmpty) {
      academicFail('培养方案课程缺少编号或名称');
    }
    creditValue(values['学分']);
    if (!values['课程名称']!.toLowerCase().contains(courseName.toLowerCase())) {
      continue;
    }
    if (termID.isNotEmpty && !table.termsOf(row).contains(termID)) continue;
    result.add(academicRow(values['课程名称']!, values));
  }
  // Keep non-course prose/tables available as ordinary rows for the generic UI.
  final summary = root.clone(true);
  summary
      .querySelectorAll('table#mxh, script, style, input, select, button')
      .forEach((e) => e.remove());
  final body = academicText(summary);
  return {
    'rows': [
      if (body.isNotEmpty)
        academicRow(academicText(captions.single), {'培养方案': body}),
      ...result,
    ],
    'controls': [
      {
        'key': 'courseName',
        'label': '课程名称',
        'type': 'text',
        'value': courseName,
        'options': <AcademicJson>[],
      },
      {
        'key': 'termID',
        'label': '开设学期',
        'type': 'text',
        'value': termID,
        'options': <AcademicJson>[],
      },
    ],
  };
}

bool isAcademicWordTrainingPlan(Document document, String source) {
  final marker = source.toLowerCase();
  if (!marker.contains('<pstyle=') && !marker.contains('msonormal'))
    return false;
  final text = academicText(document).replaceAll(RegExp(r'\s'), '');
  return (document.querySelector('table') != null ||
          RegExp(
            r'<table(?:style|class|width|border|cellspacing|cellpadding)\s*=',
          ).hasMatch(marker)) &&
      ['培养方案', '课程编号', '课程名称', '学分', '开设学期'].every(text.contains);
}

AcademicJson _wordTrainingPlan(
  Document document,
  String source, {
  required String courseName,
  required String termID,
}) {
  if (!isAcademicWordTrainingPlan(document, source)) academicFail('未找到培养方案正文');
  if (courseName.isNotEmpty || termID.isNotEmpty) {
    academicFail('学校文档版培养方案提供完整正文，暂不支持课程筛选', 'unsupported_form');
  }
  final blocks = <AcademicJson>[];
  var pending = StringBuffer();
  void flush() {
    final text = pending.toString().replaceAll(RegExp(r'[ \t]+'), ' ').trim();
    if (text.isNotEmpty) blocks.add({'type': 'paragraph', 'text': text});
    pending = StringBuffer();
  }

  for (final table in document.querySelectorAll('table')) {
    var nested = 0;
    for (var parent = table.parent; parent != null; parent = parent.parent) {
      if (parent.localName == 'table') nested++;
    }
    if (nested > 16) academicFail('培养方案嵌套过深', 'content_too_large');
  }
  var visited = 0;
  // Word's broken span tags may form deep inline trees. Walk iteratively;
  // bound total nodes and nested tables instead of rejecting harmless spans.
  // dataList is sometimes a layout table wrapping the whole Word file.
  // Traverse its cells rather than flattening the document into one row.
  final containers = <Element>{};
  for (final course in document.querySelectorAll('#dataList table#mxh')) {
    for (var p = course.parent; p != null; p = p.parent) {
      if (p.localName == 'table') containers.add(p);
    }
  }
  final stack = <(Node, bool)>[(document.body!, false)];
  while (stack.isNotEmpty) {
    final (node, exit) = stack.removeLast();
    if (exit) {
      flush();
      continue;
    }
    if (++visited > 262144) academicFail('培养方案内容过大', 'content_too_large');
    if (node is Text) {
      pending.write(node.data.replaceAll(RegExp(r'\s+'), ' '));
      continue;
    }
    if (node is! Element) continue;
    final tag = node.localName ?? '';
    if ([
      'script',
      'style',
      'noscript',
      'iframe',
      'input',
      'button',
      'select',
      'textarea',
      'object',
      'embed',
    ].contains(tag))
      continue;
    if (tag == 'table' && !containers.contains(node)) {
      flush();
      final grid = academicTableGrid(node);
      blocks.add({
        'type': 'table',
        'grid': grid,
        'text': grid.map((r) => r.join('\t')).join('\n'),
      });
      continue;
    }
    final boundary =
        tag.startsWith('pstyle=') ||
        [
          'caption',
          'th',
          'td',
          'p',
          'div',
          'section',
          'article',
          'li',
          'ul',
          'ol',
          'h1',
          'h2',
          'h3',
          'h4',
          'h5',
          'h6',
          'br',
          'blockquote',
        ].contains(tag);
    if (boundary) {
      flush();
      stack.add((node, true));
    }
    if (tag == 'img') pending.write(node.attributes['alt'] ?? '');
    for (final child in node.nodes.reversed) {
      stack.add((child, false));
    }
  }
  flush();
  final paragraphs = blocks.where(
    (b) => b['type'] == 'paragraph' && b['text'].toString().contains('培养方案'),
  );
  final title = paragraphs.isEmpty
      ? '培养方案'
      : paragraphs.first['text'].toString();
  return {
    'title': title.length <= 160 ? title : '培养方案',
    'body': blocks.map((b) => b['text']).join('\n\n'),
    'blocks': blocks,
    'rows': <AcademicJson>[],
    'controls': <AcademicJson>[],
  };
}
