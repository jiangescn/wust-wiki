import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../blog_surface.dart';
import '../json_types.dart';
import '../major_progress.dart';
import '../responsive_layout.dart';
import '../school_service_result.dart' as service;
import 'result_panel.dart';

Widget _creditProgress(
  BuildContext context,
  String title, {
  String earned = '',
  String required = '',
  String remaining = '',
  String detail = '',
}) {
  final theme = Theme.of(context);
  final colors = theme.colorScheme;
  final a = double.tryParse(earned), b = double.tryParse(required);
  final progress = a != null && a.isFinite && b != null && b.isFinite && b > 0
      ? (a / b).clamp(0.0, 1.0)
      : null;
  return servicePanel([
    ArchiveText(title, style: theme.textTheme.titleMedium),
    if (earned.isNotEmpty) ...[
      const SizedBox(height: 4),
      ArchiveText(
        [
          if (a != null && b != null)
            '$earned / $required 学分'
          else ...[
            if (a != null) '已获 $earned 学分',
            if (b != null) '需修 $required 学分',
            if (a == null && b == null) '暂无学分数据',
          ],
        ].join(' · '),
        style: theme.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          color: colors.primary,
        ),
      ),
    ],
    if (progress != null) ...[
      const SizedBox(height: 8),
      LinearProgressIndicator(
        value: progress,
        borderRadius: BorderRadius.circular(8),
      ),
    ],
    if (double.tryParse(remaining) case final left?)
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: ArchiveText(left == 0 ? '已达标' : '还差 $remaining 学分'),
      ),
    if (detail.isNotEmpty)
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: ArchiveText(
          detail,
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
      ),
  ]);
}

List<Widget>? buildStudentSections(
  BuildContext context,
  String resource,
  Json? result,
  List<Json> rows,
) {
  if (result == null) return null;
  if (resource == 'student') {
    final fields = rows.isEmpty
        ? const <String, String>{}
        : service.namedFields(rows.first);
    final entries = [
      for (final label in const ['院系', '专业', '班级', '出生日期', '性别', '民族', '籍贯'])
        if (fields[label] case final value?)
          ListTile(title: ArchiveText(value), subtitle: ArchiveText(label)),
    ];
    return [
      if (fields.isEmpty)
        const ListTile(title: ArchiveText('暂无学籍信息'))
      else
        BlogPanel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (fields['姓名'] case final name?)
                ListTile(
                  title: ArchiveText(
                    name,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  subtitle: fields['学号'] == null
                      ? null
                      : ArchiveText('学号 ${fields['学号']}'),
                ),
              for (final row in WikiResultRows.group(context, entries)) ...[
                const Divider(height: 1, indent: 16),
                row,
              ],
            ],
          ),
          padding: EdgeInsets.zero,
          quiet: true,
        ),
    ];
  }
  if (resource == 'credits') {
    final fields = rows.map(service.namedFields).toList();
    return [
      MajorProgress(
        statistics: fields
            .where((row) => row.containsKey('学期数') || row.containsKey('已修学分'))
            .firstOrNull,
        graduation: [
          for (final (index, row) in fields.indexed)
            if (row.containsKey('类别') &&
                rows[index]['creditGroup'] != 'general-elective')
              row,
        ],
        generalEducation: [
          for (final (index, row) in fields.indexed)
            if (row.containsKey('类别') &&
                rows[index]['creditGroup'] == 'general-elective')
              row,
        ],
        courses: fields.where((row) => row.containsKey('课程')).toList(),
      ),
    ];
  }
  if (resource == 'second-class') {
    final transcript = service.record(result['transcript']);
    if (transcript.isEmpty) {
      return [const ListTile(title: ArchiveText('暂无第二课堂成绩'))];
    }
    return [
      _creditProgress(
        context,
        '累计学分',
        earned: service.text(transcript['earnedCredits']),
        detail: service.text(transcript['evaluation']),
      ),
      ...WikiResultRows.group(context, [
        for (final category in service.records(transcript['categories']))
          _creditProgress(
            context,
            service.text(category['name']),
            earned: service.text(category['earnedCredits']),
            required: service.text(category['requiredCredits']),
            detail: [
              for (final rule in service.records(category['requirements']))
                '${rule['kind'] == 'required' ? '必修' : '选修'}${rule['isCompleted'] == true ? '已达标' : '还差 ${rule['remainingCredits']} 学分'}',
            ].join(' · '),
          ),
      ]),
    ];
  }
  return null;
}
