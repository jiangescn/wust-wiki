import 'dart:convert';

import 'package:html/parser.dart' as html;

import '../transport.dart';
import 'dom.dart';
import 'form.dart';
import 'request.dart';
import 'schedule_parser.dart';

const _schedule = '/jsxsd/xskb/xskb_list.do';

Future<AcademicJson> queryTimetable(
  AcademicRequest request,
  String resource,
  AcademicJson options,
) async {
  final entry = await request.fetch(_schedule);
  final form = parseAcademicForm(entry.text, entry.uri, id: 'Form1');
  final term = form.choose('xnxq01id', options['termID'], nonempty: true);
  final template = options['templateID']?.toString() ?? form.fields['kbjcmsid'];
  if (template == null || template.isEmpty)
    academicFail('课表模板字段缺失', 'unsupported_form');
  if (options.containsKey('templateID'))
    form.choose('kbjcmsid', template, nonempty: true);
  if (resource == 'raw-schedule') {
    form.choose('zc', '');
    form.choose('kbjcmsid', template, nonempty: true);
    _gridText(entry.text);
  }
  final fields = {
    ...form.fields,
    'xnxq01id': term,
    'zc': '',
    'kbjcmsid': template,
  };
  final semester = await request.fetch(
    _schedule,
    uri: form.action,
    form: fields,
    sourceForm: form,
    referer: entry.uri,
  );
  var returned = parseAcademicForm(semester.text, semester.uri, id: 'Form1');
  verifySelection(returned, {'xnxq01id': term, 'zc': '', 'kbjcmsid': template});
  returned.choose('xnxq01id', term, nonempty: true);
  final controls = academicControls(form, {
    'xnxq01id': '学年学期',
    'zc': '周次',
    'kbjcmsid': '课表模板',
  }, fields);
  if (resource == 'schedule') {
    return {
      ...parseAcademicSchedule(semester.text, termID: term),
      'controls': controls.where((c) => c['key'] != 'week').toList(),
    };
  }
  final files = <AcademicJson>[
    _file('entry.html', entry),
    _file('semester.html', semester),
  ];
  final week = options['week']?.toString() ?? '';
  String? changed;
  if (week.isNotEmpty) {
    form.choose('zc', week);
    final weeklyFields = {
      ...returned.fields,
      'xnxq01id': term,
      'zc': week,
      'kbjcmsid': template,
    };
    final weekly = await request.fetch(
      _schedule,
      uri: returned.action,
      form: weeklyFields,
      sourceForm: returned,
      referer: semester.uri,
    );
    final weeklyForm = parseAcademicForm(weekly.text, weekly.uri, id: 'Form1');
    verifySelection(weeklyForm, {
      'xnxq01id': term,
      'zc': week,
      'kbjcmsid': template,
    });
    changed = _gridText(semester.text) == _gridText(weekly.text) ? '否' : '是';
    files.add(_file('week.html', weekly));
  }
  _gridText(entry.text);
  _gridText(semester.text);
  return {
    'rows': [
      academicRow('原始课表采集', {
        '学年学期': term,
        '周次': week,
        '课表模板': template,
        'HTML 文件数': '${files.length}',
        if (changed != null) '周课表内容变化': changed,
      }),
    ],
    'controls': [
      for (final control in controls)
        {...control, if (control['key'] == 'week') 'value': week},
    ],
    'files': files,
  };
}

String _gridText(String source) {
  final document = html.parse(source);
  final tables = document.querySelectorAll('table#kbtable');
  if (tables.length != 1) academicFail('原始课表缺少表格');
  return tables.single
      .querySelectorAll('.kbcontent:not(.sykb2)')
      .map(academicText)
      .join('\u001f');
}

AcademicJson _file(String name, SchoolResponse response) => {
  'name': name,
  'mime': 'text/html; charset=utf-8',
  'base64': base64Encode(response.bytes),
};
