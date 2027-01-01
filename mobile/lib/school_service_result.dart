import 'dart:convert';

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

import 'json_types.dart';

/// Only constructed from a redacted response. Parsed HTML, controls and
/// normalized rows live for one result, never across pages or accounts.
class ServiceResult {
  ServiceResult(this.data, this.title);

  final Json data;
  final String title;
  late final List<Json> rows = _rows(data, title);
  late final List<Json> controls = records(data['controls']);
  late final List<Json> actions = records(data['actions']);
  late final List<Json> files = records(data['files']);
  late final String body = readBody(data);
  final _rowBodies = Map<Json, String>.identity();
  String rowBody(Json row) => _rowBodies.putIfAbsent(row, () => readBody(row));
}

Json record(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

List<Json> records(Object? value) =>
    value is List ? value.map((item) => record(item)).toList() : <Json>[];

String text(Object? value) => value == null
    ? ''
    : value is String
    ? value
    : value is Map || value is List
    ? jsonEncode(value)
    : '$value';

String _htmlText(String source) {
  final fragment = html.parseFragment(source);
  for (final node in fragment.querySelectorAll(
    'script,style,noscript,template',
  )) {
    node.remove();
  }
  final out = StringBuffer();
  void visit(dom.Node node) {
    if (node is dom.Text) {
      out.write(node.text);
    } else {
      final tag = node is dom.Element ? node.localName : '';
      final block = const {
        'p',
        'div',
        'section',
        'article',
        'li',
        'tr',
        'h1',
        'h2',
        'h3',
        'h4',
        'h5',
        'h6',
        'blockquote',
        'pre',
        'br',
      }.contains(tag);
      if (block) out.write('\n');
      for (final child in node.nodes) {
        visit(child);
      }
      if (tag == 'td' || tag == 'th') out.write('  ');
      if (node is dom.Element && tag == 'a') {
        final href = node.attributes['href'];
        if (href != null && href != node.text) out.write(' ($href)');
      }
      if (block) out.write('\n');
    }
  }

  visit(fragment);
  return out.toString().replaceAll(RegExp(r'\n[ \t]*\n+'), '\n\n').trim();
}

String readBody(Json result) {
  for (final key in ['body', 'text', 'html']) {
    final value = result[key];
    if (value is String && value.trim().isNotEmpty) {
      return key == 'html' || RegExp(r'<[a-zA-Z][^>]*>').hasMatch(value)
          ? _htmlText(value)
          : value;
    }
    if (value is Map) {
      final nested = readBody(record(value));
      if (nested.isNotEmpty) return nested;
    }
  }
  final detail = record(result['detail']);
  if (detail.isNotEmpty) {
    final body = readBody(detail);
    if (body.isNotEmpty) return body;
    if (detail['paragraphs'] is List) {
      return (detail['paragraphs'] as List).map(text).join('\n\n');
    }
  }
  return '';
}

List<Json> _rows(Json result, String title) {
  if (result['rows'] is List) return records(result['rows']);
  if (result['fields'] is List) {
    return [
      {'title': result['title'] ?? title, 'fields': result['fields']},
    ];
  }
  final items = result['courses'] ?? result['lessons'];
  if (items is! List) return [];
  return records(items)
      .map(
        (item) => <String, dynamic>{
          'title': item['name'] ?? title,
          'fields':
              item['fields'] ??
              [
                for (final entry in item.entries)
                  if (entry.key != 'name')
                    {'name': entry.key, 'value': text(entry.value)},
              ],
        },
      )
      .toList();
}

void validate(Json result) {
  if (![
    'rows',
    'fields',
    'courses',
    'lessons',
    'body',
    'html',
    'text',
    'detail',
    'controls',
    'actions',
    'files',
    'message',
  ].any(result.containsKey)) {
    throw const FormatException('服务没有返回可识别的内容。');
  }
  for (final key in [
    'rows',
    'fields',
    'courses',
    'lessons',
    'controls',
    'actions',
    'files',
  ]) {
    if (result.containsKey(key) &&
        (result[key] is! List ||
            (result[key] as List).any((item) => item is! Map))) {
      throw const FormatException('服务返回的数据结构无效。');
    }
  }
  final keys = <String>{};
  for (final control in records(result['controls'])) {
    final key = text(control['key']);
    if (key.isEmpty ||
        !keys.add(key) ||
        !['text', 'password', 'select'].contains(control['type'] ?? 'text')) {
      throw const FormatException('服务返回了无法使用的查询控件。');
    }
    if (control['type'] == 'select') {
      final choices = records(control['options']);
      final values = choices.map((choice) => text(choice['value'])).toList();
      final selected = control['value'];
      if (choices.isEmpty ||
          values.toSet().length != values.length ||
          (selected != null && !values.contains(text(selected)))) {
        throw const FormatException('服务返回的默认选项无效。');
      }
    }
  }
  for (final row in _rows(result, '')) {
    if (row['fields'] != null &&
        (row['fields'] is! List ||
            (row['fields'] as List).any((field) => field is! Map))) {
      throw const FormatException('服务返回的记录字段无效。');
    }
  }
}

Map<String, String> namedFields(Json row) => {
  for (final field in records(row['fields']))
    if (text(field['value']).isNotEmpty)
      text(field['name']): text(field['value']),
};
