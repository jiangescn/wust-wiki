import 'dom.dart';
import 'exams_parser.dart';
import 'form.dart';
import 'request.dart';

Future<AcademicJson> queryExams(
  AcademicRequest request,
  AcademicJson options,
) async {
  final entry = await request.fetch('/jsxsd/xsks/xsksap_query');
  final form = parseAcademicForm(
    entry.text,
    entry.uri,
    id: 'ksapQueryForm',
    actionPath: '/jsxsd/xsks/xsksap_list',
    allowScriptAction: true,
  );
  for (final input in form.element.querySelectorAll('input, textarea')) {
    if (input.attributes.containsKey('disabled')) continue;
    final type = input.attributes['type']?.toLowerCase();
    if (input.localName != 'input' ||
        !['hidden', 'submit', 'button', 'reset', 'image'].contains(type))
      academicFail('考试表单含不受支持的输入控件', 'unsupported_form');
  }
  if (!form.fields.containsKey('xqlbmc'))
    academicFail('考试表单缺少类别名称', 'unsupported_form');
  final term = form.choose('xnxqid', options['termID'], nonempty: true);
  final categories = form.options('xqlb');
  final all = categories
      .where((choice) => choice['label'].toString().startsWith('全部'))
      .firstOrNull;
  final category = form.choose('xqlb', options['categoryID'] ?? all?['value']);
  final label = category.isEmpty
      ? form.fields['xqlbmc']!
      : categories.firstWhere((o) => o['value'] == category)['label'] as String;
  final fields = {
    ...form.fields,
    'xnxqid': term,
    'xqlb': category,
    'xqlbmc': label,
  };
  final response = await request.fetch(
    form.action.path,
    uri: form.action,
    form: fields,
    sourceForm: form,
    referer: entry.uri,
  );
  return {
    ...parseAcademicExams(response.text, termID: term),
    'controls': academicControls(form, {
      'xnxqid': '学年学期',
      'xqlb': '考试类别',
    }, fields),
  };
}
