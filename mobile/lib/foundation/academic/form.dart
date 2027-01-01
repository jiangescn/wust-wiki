import 'package:html/dom.dart';
import 'package:html/parser.dart' as html;

import 'dom.dart';

class AcademicForm {
  AcademicForm(
    this.action,
    this.fields,
    this.controls,
    this.element, {
    this.successfulFields = const [],
  });
  final Uri action;
  final Map<String, String> fields;
  final List<AcademicJson> controls;
  final Element element;
  final List<MapEntry<String, String>> successfulFields;
  List<MapEntry<String, String>> submission(Map<String, String> values) {
    if (successfulFields.isEmpty) return values.entries.toList();
    final emitted = <String>{};
    final result = <MapEntry<String, String>>[];
    for (final entry in successfulFields) {
      if (!values.containsKey(entry.key)) continue;
      final unchanged = values[entry.key] == fields[entry.key];
      if (emitted.add(entry.key) || unchanged) {
        result.add(
          MapEntry(entry.key, unchanged ? entry.value : values[entry.key]!),
        );
      }
    }
    result.addAll(
      values.entries.where((entry) => !emitted.contains(entry.key)),
    );
    return result;
  }

  List<AcademicJson> options(String name) {
    final control = academicElement(element, '[name="$name"]');
    if (control.localName != 'select' ||
        control.attributes.containsKey('multiple') ||
        control.attributes.containsKey('disabled')) {
      academicFail('不支持的选项控件：$name', 'unsupported_form');
    }
    return _options(control);
  }

  String choose(String name, Object? requested, {bool nonempty = false}) {
    final value = requested?.toString() ?? fields[name] ?? '';
    if ((nonempty && value.isEmpty) ||
        !options(name).any((o) => o['value'] == value)) {
      academicFail('查询选项不在学校表单中：$name', 'invalid_query');
    }
    return value;
  }
}

List<AcademicJson> _options(Element select) {
  final result = <AcademicJson>[];
  final seen = <String>{};
  int selected = 0;
  for (final option in select.querySelectorAll('option')) {
    if (option.attributes.containsKey('disabled')) continue;
    final value = option.attributes['value'] ?? academicText(option);
    final label = academicText(option);
    if (!seen.add(value) || label.isEmpty) {
      academicFail('重复或无名称的表单选项', 'unsupported_form');
    }
    if (option.attributes.containsKey('selected')) selected++;
    result.add({'value': value, 'label': label});
  }
  if (result.isEmpty || selected > 1) {
    academicFail('空选项或多个默认选项', 'unsupported_form');
  }
  return result;
}

/// Resolves only a known same-origin endpoint. Never executes page JavaScript.
AcademicForm parseAcademicForm(
  String source,
  Uri sourceUri, {
  required String id,
  String? actionPath,
  bool allowScriptAction = false,
}) {
  final document = html.parse(source);
  final form = academicElement(document, 'form[id="$id"]');
  if ((form.attributes['method'] ?? '').toLowerCase() != 'post') {
    academicFail('教务表单必须使用 POST', 'unsupported_form');
  }
  final rawAction = (form.attributes['action'] ?? '').trim();
  final expected = Uri(
    scheme: sourceUri.scheme,
    host: sourceUri.host,
    port: sourceUri.hasPort ? sourceUri.port : null,
    path: actionPath ?? sourceUri.path,
  );
  Uri action;
  if (rawAction.isEmpty && actionPath != null && actionPath != sourceUri.path) {
    final scripts = document
        .querySelectorAll('script')
        .map((s) => s.text)
        .join('\n');
    final pattern = RegExp(
      'document\\.forms\\s*\\[\\s*["\']${RegExp.escape(id)}["\']\\s*\\]\\s*\\.action\\s*=\\s*["\']${RegExp.escape(actionPath)}["\']',
    );
    if (!allowScriptAction || !pattern.hasMatch(scripts)) {
      academicFail('无法确认表单提交地址', 'unsupported_form');
    }
    action = expected;
  } else {
    action = rawAction.isEmpty ? sourceUri : sourceUri.resolve(rawAction);
  }
  if (action.scheme != expected.scheme ||
      !['https', 'http'].contains(action.scheme) ||
      action.origin != expected.origin ||
      action.path != expected.path ||
      action.userInfo.isNotEmpty ||
      action.hasFragment ||
      action.hasQuery) {
    academicFail('表单提交地址不符合预期', 'unsupported_form');
  }
  final fields = <String, String>{};
  final successfulFields = <MapEntry<String, String>>[];
  final hiddenNames = <String>{};
  final controls = <AcademicJson>[];
  for (final control in form.querySelectorAll('input, select, textarea')) {
    final name = control.attributes['name'] ?? '';
    if (name.isEmpty || control.attributes.containsKey('disabled')) continue;
    final type = (control.attributes['type'] ?? 'text').toLowerCase();
    if (['submit', 'button', 'reset', 'file', 'image'].contains(type)) continue;
    if (['checkbox', 'radio'].contains(type) &&
        !control.attributes.containsKey('checked'))
      continue;
    String value;
    if (control.localName == 'select') {
      if (control.attributes.containsKey('multiple')) {
        academicFail('暂不支持多选教务表单', 'unsupported_form');
      }
      final available = _options(control);
      final selected = control.querySelectorAll(
        'option[selected]:not([disabled])',
      );
      value = selected.isEmpty
          ? available.first['value'] as String
          : selected.single.attributes['value'] ??
                academicText(selected.single);
      controls.add({
        'key': name,
        'label': name,
        'type': 'select',
        'value': value,
        'options': available,
      });
    } else {
      value = control.localName == 'textarea'
          ? control.text
          : control.attributes['value'] ??
                (['checkbox', 'radio'].contains(type) ? 'on' : '');
      if (type == 'text' || control.localName == 'textarea') {
        controls.add({
          'key': name,
          'label': name,
          'type': 'text',
          'value': value,
          'options': <AcademicJson>[],
        });
      }
    }
    if (fields.containsKey(name)) {
      if (type == 'hidden' && hiddenNames.contains(name)) {
        successfulFields.add(MapEntry(name, value));
        continue;
      }
      academicFail('重复的非隐藏表单字段：$name', 'unsupported_form');
    }
    if (type == 'hidden') hiddenNames.add(name);
    fields[name] = value;
    successfulFields.add(MapEntry(name, value));
  }
  return AcademicForm(
    action,
    fields,
    controls,
    form,
    successfulFields: successfulFields,
  );
}

List<AcademicJson> academicControls(
  AcademicForm form,
  Map<String, String> labels,
  Map<String, String> values,
) => [
  for (final control in form.controls)
    if (labels.containsKey(control['key']))
      {
        ...control,
        'key':
            const {
              'xnxq01id': 'termID',
              'zc': 'week',
              'kbjcmsid': 'templateID',
              'kksj': 'termID',
              'kcxz': 'courseNatureID',
              'kcmc': 'courseName',
              'xsfs': 'displayMode',
              'xnxqid': 'termID',
              'xqlb': 'categoryID',
            }[control['key']] ??
            control['key'],
        'label': labels[control['key']],
        'value': values[control['key']] ?? control['value'],
      },
];

void verifySelection(AcademicForm returned, Map<String, String> expected) {
  for (final e in expected.entries) {
    if (returned.fields[e.key] != e.value)
      academicFail('学校未回显所选字段：${e.key}', 'selection_not_reflected');
  }
}
