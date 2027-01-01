import 'package:html/parser.dart' as html;

import 'credit_values.dart';
import 'dom.dart';

AcademicJson parseAcademicCredits(String source) {
  final document = html.parse(source);
  final result = <AcademicJson>[];
  for (final id in ['byxf1', 'byxf2']) {
    final key = id == 'byxf1' ? '课程性质' : '类别';
    final records = academicRecords(academicElement(document, 'table#$id'), [
      key,
      if (id == 'byxf1') '课程属性',
      '要求学分',
      '已获得学分',
    ], requireRecords: false);
    for (final record in records) {
      if (record[key]!.isEmpty) academicFail('学分类别缺少名称');
      final required = creditValue(record['要求学分']),
          earned = creditValue(record['已获得学分']);
      result.add({
        ...academicRow(record[key]!, {
          '类别': record[key]!,
          '课程属性': record['课程属性'] ?? '',
          '要求学分': required ?? '未提供',
          '已获学分': earned ?? '未提供',
          '还需学分': remainingCredits(required, earned),
        }),
        'creditGroup': id == 'byxf1' ? 'graduation' : 'general-elective',
      });
    }
  }
  final stats = academicRecords(academicElement(document, 'table#byxf3'), [
    '学期数',
    '已修门数',
    '已修学分',
    '学期平均学分',
    '不及格门数',
    '不及格学分',
    '未选门数',
    '未选学分',
    '必修未获学分门数',
    '必修未获学分',
  ], requireRecords: false);
  if (stats.length > 1) academicFail('学期统计出现多行');
  for (final record in stats) {
    for (final e in record.entries) {
      if (['学期数', '已修门数', '不及格门数', '未选门数', '必修未获学分门数'].contains(e.key)) {
        if (e.value.isNotEmpty &&
            (!RegExp(r'^\d+$').hasMatch(e.value) ||
                int.tryParse(e.value) == null))
          academicFail('门数或学期数无效', 'invalid_number');
      } else {
        creditValue(e.value);
      }
    }
    result.add(academicRow('学期统计', record));
  }
  final courses = academicRecords(
    academicElement(document, 'table#pyfakcxdmx'),
    ['学期', '课程编码', '课程名称', '课程学分', '课程性质', '课程属性', '状态'],
    requireRecords: false,
  );
  for (final c in courses) {
    if (c['课程编码']!.isEmpty || c['课程名称']!.isEmpty) academicFail('学分课程缺少编号或名称');
    result.add(
      academicRow(c['课程名称']!, {
        '课程': c['课程名称']!,
        '课程编号': c['课程编码']!,
        '学期': c['学期'] ?? '',
        '学分': creditValue(c['课程学分']) ?? '未提供',
        '课程性质': c['课程性质'] ?? '',
        '课程属性': c['课程属性'] ?? '',
        '状态': c['状态'] ?? '',
      }),
    );
  }
  return {'rows': result};
}
