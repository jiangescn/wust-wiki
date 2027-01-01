import 'package:html/parser.dart' as html;

import 'dom.dart';

AcademicJson parseAcademicGrades(String source, {String termID = ''}) {
  final document = html.parse(source);
  rejectPagination(document);
  final records = academicRecords(academicElement(document, 'table#dataList'), [
    '开课学期',
    '课程编号',
    '课程名称',
    '成绩',
  ]);
  final counts = RegExp(r'共\s*(\d+)\s*条(?:记录)?')
      .allMatches(academicText(document));
  if (counts.any((m) => int.tryParse(m[1]!) != records.length)) {
    academicFail('成绩记录数量不完整，请到教务系统核对', 'unsupported_pagination');
  }
  final courses = <AcademicJson>[];
  const mapping = {
    'name': '课程名称',
    'code': '课程编号',
    'term': '开课学期',
    'score': '成绩',
    'credit': '学分',
    'point': '绩点',
    'makeupTerm': '补重学期',
    'group': '分组名',
    'attempt': '考试性质',
    'nature': '课程性质',
    'assessment': '考核方式',
    'mark': '成绩标识',
  };
  for (final values in records) {
    if (['开课学期', '课程编号', '课程名称'].any((k) => values[k]!.isEmpty))
      academicFail('成绩记录缺少课程或学期');
    if (termID.isNotEmpty && values['开课学期'] != termID)
      academicFail('学校未回显所选学期', 'selection_not_reflected');
    courses.add({
      for (final e in mapping.entries) e.key: values[e.value] ?? '',
      'fields': academicFields(values),
    });
  }
  return {'provider': 'wust-local', 'courses': courses};
}
