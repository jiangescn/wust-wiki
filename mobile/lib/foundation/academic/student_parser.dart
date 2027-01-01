import 'package:html/parser.dart' as html;

import 'dom.dart';

AcademicJson parseAcademicStudent(String source) {
  final table = academicElement(html.parse(source), 'table#xjkpTable');
  final rows = academicRows(table);
  String cell(int r, int c) {
    if (rows.length < r || academicCells(rows[r - 1]).length < c)
      academicFail('学籍表缺少字段');
    return academicText(academicCells(rows[r - 1])[c - 1]);
  }

  String labeled(int r, int c, String label) {
    final text = cell(r, c);
    if (!text.startsWith('$label：') ||
        text.substring(label.length + 1).trim().isEmpty)
      academicFail('学籍字段不符合预期：$label');
    return text.substring(label.length + 1).trim();
  }

  final values = {
    '姓名': cell(4, 2),
    '学号': labeled(3, 5, '学号'),
    '院系': labeled(3, 1, '院系'),
    '专业': labeled(3, 2, '专业'),
    '班级': labeled(3, 4, '班级'),
    '出生日期': cell(5, 2),
    '性别': cell(4, 4),
    '民族': cell(8, 4),
    '籍贯': cell(7, 2),
  };
  // Validate the original layout without exposing the identity-card value in results.
  cell(50, 4);
  return {
    'rows': [academicRow(values['姓名']!, values)],
  };
}
