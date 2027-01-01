import 'package:flutter/material.dart';

import '../json_types.dart';
import '../school_service_privacy.dart' as privacy;
import '../school_service_result.dart' as service;

/// A form owns both its text controllers and the sensitivity of each field.
/// Never carry submitted private values into retry options or child routes.
class ServiceForm {
  final _inputs = <String, TextEditingController>{};
  final _secretKeys = <String>{};
  int _revision = 0;

  Json retryOptions(String resource, Json options) =>
      privacy.retryOptions(resource, options, _secretKeys);
  Json safeOptions(Json options) =>
      privacy.withoutSecrets(options, _secretKeys);
  List<String> submittedSecrets(Json options) =>
      privacy.submittedSecrets(options, _secretKeys);

  Json validateAndRedact(Json result, List<String> secrets) {
    service.validate(result);
    final safe = privacy.redactResult(result, secrets, _secretKeys);
    service.validate(safe);
    return safe;
  }

  void replace(Json safe) {
    _revision++;
    clear();
    for (final control in service.records(safe['controls'])) {
      final key = service.text(control['key']);
      final secret = privacy.privateControl(control);
      if (secret) _secretKeys.add(key);
      final choices = service.records(control['options']);
      _inputs[key] = TextEditingController(
        text: secret
            ? ''
            : service.text(
                control['value'] ??
                    (choices.isEmpty ? '' : choices.first['value']),
              ),
      );
    }
  }

  void clearSecrets() {
    for (final key in _secretKeys) {
      _inputs[key]?.clear();
    }
  }

  Json withInputs(Json base) {
    final values = {
      for (final entry in _inputs.entries) entry.key: entry.value.text,
    };
    return {
      ...base,
      ...values,
      if (base['fields'] is Map)
        'fields': {
          ...service.record(base['fields']),
          for (final key in service.record(base['fields']).keys)
            if (values.containsKey(key)) key: values[key],
        },
    };
  }

  void clear() {
    for (final input in _inputs.values) {
      input.dispose();
    }
    _inputs.clear();
    _secretKeys.clear();
  }

  Widget control(Json control, {required bool locked, VoidCallback? onSelect}) {
    final key = service.text(control['key']),
        label = service.text(control['label']);
    final input = _inputs[key]!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: control['type'] == 'select'
          ? DropdownButtonFormField<String>(
              key: ValueKey('foundation-select-$key-$_revision'),
              initialValue: input.text,
              isExpanded: true,
              decoration: InputDecoration(labelText: label),
              items: [
                for (final choice in service.records(control['options']))
                  DropdownMenuItem(
                    value: service.text(choice['value']),
                    child: Text(service.text(choice['label'])),
                  ),
              ],
              onChanged: locked
                  ? null
                  : (value) {
                      if (value == null || value == input.text) return;
                      input.text = value;
                      onSelect?.call();
                    },
            )
          : TextField(
              key: ValueKey('foundation-input-$key'),
              controller: input,
              enabled: !locked,
              obscureText: _secretKeys.contains(key),
              autocorrect: !_secretKeys.contains(key),
              enableSuggestions: !_secretKeys.contains(key),
              enableIMEPersonalizedLearning: !_secretKeys.contains(key),
              autofillHints: _secretKeys.contains(key)
                  ? const <String>[]
                  : null,
              keyboardType: key == 'phone'
                  ? TextInputType.phone
                  : key == 'page' || key == 'pageSize' || key == 'smsCode'
                  ? TextInputType.number
                  : TextInputType.text,
              decoration: InputDecoration(labelText: label),
            ),
    );
  }
}

typedef ServiceAction = Future<void> Function(
  Json action, {
  bool row,
  String? title,
});

class ServiceControls {
  const ServiceControls(
    this.form, {
    required this.locked,
    required this.act,
    required this.refresh,
  });
  final ServiceForm form;
  final bool locked;
  final ServiceAction act;
  final Future<void> Function() refresh;

  Widget field(Json control, {VoidCallback? onSelect}) =>
      form.control(control, locked: locked, onSelect: onSelect);
}

const pagingLabels = {'上一页', '下一页'};
