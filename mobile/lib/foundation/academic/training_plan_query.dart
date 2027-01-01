import 'dart:isolate';

import 'package:html/dom.dart';

import 'dom.dart';
import 'form.dart';
import 'request.dart';
import 'training_plan_parser.dart';

const _plan = '/jsxsd/pyfa/topyfamx';

Future<AcademicJson> _parseLargeGrid(String source, String name, String term) =>
    Isolate.run(
      () => parseAcademicTrainingPlan(source, courseName: name, termID: term),
      debugName: 'plan-grid',
    );

Future<AcademicJson> queryTrainingPlan(
  AcademicRequest request,
  AcademicJson options,
) async {
  late String source;
  late Document document;
  void receive(String value, Document doc) {
    source = value;
    document = doc;
  }

  var response = await request.fetch(_plan, onDocument: receive);
  final directory = <AcademicJson>[];
  for (final link in document.querySelectorAll('a[href]')) {
    final target = response.uri.resolve(link.attributes['href']!);
    if (_planUri(target) && academicText(link).isNotEmpty) {
      directory.add({
        'label': academicText(link),
        'resource': 'training-plan',
        'options': {'planHref': target.toString()},
      });
    }
  }
  if (options['planHref'] != null) {
    final selected = options['planHref'].toString();
    if (!directory.any((a) => (a['options'] as Map)['planHref'] == selected))
      academicFail('培养方案链接不在学校目录中', 'invalid_query');
    response = await request.fetch(
      '',
      uri: Uri.parse(selected),
      referer: response.uri,
      onDocument: receive,
    );
  }
  final forms = document
      .querySelectorAll('form')
      .where((f) => f.querySelector('select') != null)
      .toList();
  List<AcademicJson> controls = [];
  if (forms.isNotEmpty) {
    if (forms.length != 1 || (forms.single.id).isEmpty)
      academicFail('培养方案表单结构不明确', 'unsupported_form');
    final formElement = forms.single;
    final target = response.uri.resolve(formElement.attributes['action'] ?? '');
    if (!_planUri(target) || target.hasQuery)
      academicFail('培养方案提交地址不符合预期', 'unsupported_form');
    final form = parseAcademicForm(
      source,
      response.uri,
      id: formElement.id,
      actionPath: target.path,
    );
    controls = form.controls;
    final topLevel = {
      for (final control in controls)
        if (options.containsKey(control['key']))
          control['key']: options[control['key']],
    };
    final requested = options['fields'] ?? (topLevel.isEmpty ? null : topLevel);
    if (requested != null) {
      if (requested is! Map) academicFail('培养方案筛选参数必须为字段对象', 'invalid_query');
      final fields = {...form.fields};
      for (final e in requested.entries) {
        final key = e.key.toString();
        final visible = controls.where((c) => c['key'] == key).toList();
        if (visible.length != 1)
          academicFail('不可覆盖隐藏或未知字段：$key', 'invalid_query');
        fields[key] = visible.single['type'] == 'select'
            ? form.choose(key, e.value)
            : e.value.toString();
      }
      final original = response;
      response = await request.fetch(
        target.path,
        uri: target,
        form: fields,
        sourceForm: form,
        referer: original.uri,
        onDocument: receive,
      );
      final returned = parseAcademicForm(
        source,
        response.uri,
        id: formElement.id,
        actionPath: target.path,
      );
      verifySelection(returned, {
        for (final e in requested.entries) e.key.toString(): e.value.toString(),
      });
      controls = returned.controls;
    }
  }
  if (document.querySelector('#dataList table#mxh') != null ||
      isAcademicWordTrainingPlan(document, source)) {
    final name = options['courseName']?.toString() ?? '';
    final term = options['termID']?.toString() ?? '';
    final result = source.length >= AcademicRequest.largeDocument
        ? await _parseLargeGrid(source, name, term)
        : parseAcademicTrainingPlan(source, courseName: name, termID: term);
    return {
      ...result,
      'controls': [...controls, ...result['controls'] as List],
      if (directory.isNotEmpty) 'actions': directory,
    };
  }
  if (directory.isEmpty && controls.isEmpty) academicFail('未找到培养方案正文、目录或查询表单');
  return {'rows': <AcademicJson>[], 'controls': controls, 'actions': directory};
}

bool _planUri(Uri uri) =>
    uri.scheme == 'https' &&
    uri.origin == AcademicRequest.base.origin &&
    uri.userInfo.isEmpty &&
    !uri.hasFragment &&
    uri.path.startsWith('/jsxsd/pyfa/') &&
    !uri.path.contains('..') &&
    !uri.path.contains('%');
