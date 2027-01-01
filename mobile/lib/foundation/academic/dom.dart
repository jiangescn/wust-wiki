import 'package:html/dom.dart';

typedef AcademicJson = Map<String, dynamic>;

/// Pure parsing failures are translated to FoundationException at the HTTP edge.
class AcademicParseException implements Exception {
  AcademicParseException(this.code, this.message);
  final String code;
  final String message;
  @override
  String toString() => '$code: $message';
}

Never academicFail(String message, [String code = 'parse_error']) =>
    throw AcademicParseException(code, message);

String academicText(Node node) {
  String visit(Node n) {
    if (n is Text) return n.data;
    if (n is Element) {
      if (['script', 'style', 'noscript'].contains(n.localName)) return '';
      if (n.localName == 'br') return ' ';
    }
    return n.nodes.map(visit).join('');
  }

  return visit(node).replaceAll(RegExp(r'\s+|\u00a0'), ' ').trim();
}

List<Element> academicRows(Element table) =>
    table.querySelectorAll('tr').where((row) {
      var parent = row.parent;
      while (parent != null) {
        if (parent.localName == 'table') return identical(parent, table);
        parent = parent.parent;
      }
      return false;
    }).toList();
List<Element> academicCells(Element row) => row.children
    .where((cell) => ['th', 'td'].contains(cell.localName))
    .toList();
Element academicElement(Node root, String selector) {
  final elements = switch (root) {
    Document value => value.querySelectorAll(selector),
    DocumentFragment value => value.querySelectorAll(selector),
    Element value => value.querySelectorAll(selector),
    _ => <Element>[],
  };
  if (elements.length != 1) academicFail('缺少或重复的页面结构：$selector');
  return elements.single;
}

List<AcademicJson> academicFields(Map<String, String> values) => [
  for (final entry in values.entries) {'name': entry.key, 'value': entry.value},
];
AcademicJson academicRow(String title, Map<String, String> values) => {
  'title': title,
  'fields': academicFields(values),
};

void rejectPagination(Document document) {
  bool isPageControl(Element node) {
    final attrs = node.attributes;
    if (attrs.containsKey('disabled') || attrs['aria-disabled'] == 'true') {
      return false;
    }
    final text = academicText(node);
    final label = text.isNotEmpty
        ? text
        : attrs['value'] ?? attrs['aria-label'] ?? attrs['title'] ?? '';
    return attrs['rel'] == 'next' ||
        ['下页', '下一页', '尾页', '末页'].contains(label.trim());
  }

  if (document.querySelectorAll('a,button,input').any(isPageControl) ||
      RegExp(r'(?:共|第\s*\d+\s*\/)\s*(\d+)\s*页')
          .allMatches(academicText(document))
          .any((m) => (int.tryParse(m[1]!) ?? 2) > 1)) {
    academicFail('学校返回了分页结果，请到教务系统核对', 'unsupported_pagination');
  }
}

List<Map<String, String>> academicRecords(
  Element table,
  List<String> required, {
  bool requireRecords = true,
}) {
  final rows = academicRows(table);
  if (rows.isEmpty) academicFail('表格没有表头');
  final header = academicCells(rows.first);
  final names = header
      .map((c) => academicText(c).replaceAll(RegExp(r'\s'), ''))
      .toList();
  if (header.any((c) => c.localName != 'th') ||
      names.any((n) => n.isEmpty) ||
      names.toSet().length != names.length ||
      !required.every(names.contains)) {
    academicFail('表格缺少必需列或列名重复');
  }
  final result = <Map<String, String>>[];
  var emptySeen = false;
  for (final row in rows.skip(1)) {
    final cells = academicCells(row);
    if (cells.isEmpty && academicText(row).isEmpty) continue;
    if (cells.length == 1 &&
        academicText(cells.single) == '未查询到数据' &&
        int.tryParse(cells.single.attributes['colspan'] ?? '') ==
            names.length) {
      if (emptySeen || result.isNotEmpty) academicFail('空记录标记与数据冲突');
      emptySeen = true;
      continue;
    }
    if (emptySeen || cells.length != names.length) academicFail('表格数据列数不一致');
    for (final cell in cells) {
      for (final span in ['rowspan', 'colspan']) {
        if (cell.attributes.containsKey(span) &&
            int.tryParse(cell.attributes[span]!) != 1) {
          academicFail('记录表不支持合并数据单元格');
        }
      }
    }
    result.add(Map.fromIterables(names, cells.map(academicText)));
    if (result.length > 4096) academicFail('表格过大');
  }
  if (requireRecords && result.isEmpty && !emptySeen)
    academicFail('缺少数据或明确的空记录标记');
  return result;
}
