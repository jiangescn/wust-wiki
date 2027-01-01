import 'package:html/parser.dart' as html;

import 'dom.dart';

AcademicJson parseAcademicExams(String source, {required String termID}) {
  if (termID.isEmpty) academicFail('考试查询缺少学期', 'invalid_query');
  final document = html.parse(source);
  rejectPagination(document);
  final tables = document.querySelectorAll('table[id="dataList"]');
  if (tables.length != 2) academicFail('考试页面必须包含集中与自行申请两张表');
  final sources = <bool>{};
  final result = <AcademicJson>[];
  for (final table in tables) {
    if (academicRows(table).isEmpty) academicFail('考试表格没有表头');
    final centralized = academicCells(academicRows(table).first)
        .any((c) => academicText(c) == '考试场次');
    if (!sources.add(centralized)) academicFail('考试安排来源重复');
    final records = academicRecords(table, [
      '学年学期',
      '课程编号',
      '课程名称',
      '周次',
      '星期',
      '节次',
      '时间',
      '座位号',
      '场地',
      '校区',
    ]);
    for (final values in records) {
      if (['学年学期', '课程编号', '课程名称'].any((k) => values[k]!.isEmpty))
        academicFail('考试记录缺少课程或学期');
      if (values['学年学期'] != termID)
        academicFail('考试学期不符合查询', 'selection_not_reflected');
      result.add(academicRow(values['课程名称']!, values));
    }
  }
  return {'rows': result};
}
