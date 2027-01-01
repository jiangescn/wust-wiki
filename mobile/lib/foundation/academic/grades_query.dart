import 'dom.dart';
import 'form.dart';
import 'grades_parser.dart';
import 'request.dart';

Future<AcademicJson> queryGrades(
  AcademicRequest request,
  AcademicJson options,
) async {
  final entry = await request.fetch('/jsxsd/kscj/cjcx_query');
  final form = parseAcademicForm(
    entry.text,
    entry.uri,
    id: 'kscjQueryForm',
    actionPath: '/jsxsd/kscj/cjcx_list',
    allowScriptAction: true,
  );
  for (final name in ['kksj', 'kcxz', 'kcmc', 'xsfs', 'sfxsbcxq']) {
    final controls = form.element.querySelectorAll('[name="$name"]');
    if (controls.length != 1 ||
        controls.single.attributes.containsKey('disabled'))
      academicFail('成绩表单缺少查询控件：$name', 'unsupported_form');
  }
  final checkbox = form.element.querySelector('[name="sfxsbcxq"]')!;
  if (checkbox.localName != 'input' ||
      checkbox.attributes['type']?.toLowerCase() != 'checkbox' ||
      checkbox.attributes['value'] != '1') {
    academicFail('成绩重修控件不受支持', 'unsupported_form');
  }
  final term = form.choose('kksj', options['termID'] ?? '');
  final nature = form.choose('kcxz', options['courseNatureID'] ?? '');
  final display = form.choose('xsfs', options['displayMode'] ?? 'all');
  final fields = {
    ...form.fields,
    'kksj': term,
    'kcxz': nature,
    'kcmc': options['courseName']?.toString() ?? '',
    'xsfs': display,
  };
  fields.remove('sfxsbcxq');
  if (options['includesRetakes'] != false) fields['sfxsbcxq'] = '1';
  final response = await request.fetch(
    form.action.path,
    uri: form.action,
    form: fields,
    sourceForm: form,
    referer: entry.uri,
  );
  return {
    ...parseAcademicGrades(response.text, termID: term),
    'controls': academicControls(form, {
      'kksj': '开课学期',
      'kcxz': '课程性质',
      'kcmc': '课程名称',
      'xsfs': '显示方式',
    }, fields),
  };
}
