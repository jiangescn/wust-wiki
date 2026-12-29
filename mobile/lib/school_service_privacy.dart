import 'academic/models.dart';

final _privateName = RegExp(
  r'password|passwd|pwd|sms.?code|verify|token|secret|验证码|密码|口令|^(?:cookie|authorization|otp|otp.?code)$',
  caseSensitive: false,
);

bool sensitive(String key) => _privateName.hasMatch(key);

bool privateControl(Map control) =>
    control['type'] == 'password' ||
    sensitive(control['key']?.toString() ?? '') ||
    sensitive(control['label']?.toString() ?? '');

bool _hiddenValue(Map map, Set<String> keys) =>
    map['type'] == 'password' ||
    sensitive(map['name']?.toString() ?? '') ||
    keys.contains(map['name']) ||
    keys.contains(map['key']) ||
    sensitive(map['key']?.toString() ?? '') ||
    (map.containsKey('key') && sensitive(map['label']?.toString() ?? ''));

/// Walk both map-style fields and lists of {name, value} controls. Inputs are
/// not mutated: the original options are used for exactly the initial request.
Json withoutSecrets(Json options, [Set<String> keys = const {}]) {
  Object? clean(Object? item) {
    if (item is List) return item.map(clean).toList();
    if (item is! Map) return item;
    final hide = _hiddenValue(item, keys);
    return <String, dynamic>{
      for (final entry in item.entries)
        if (entry.key is String &&
            !sensitive(entry.key) &&
            !keys.contains(entry.key) &&
            !(hide && entry.key == 'value'))
          entry.key: clean(entry.value),
    };
  }

  return clean(options) as Json;
}

Json retryOptions(String resource, Json options, Set<String> keys) {
  final safe = withoutSecrets(options, keys);
  if (resource == 'laundry-sms' || resource == 'laundry-login') {
    safe.remove('action');
  }
  return safe;
}

List<String> submittedSecrets(Json options, Set<String> keys) {
  final values = <String>{};
  void collect(Object? value, bool hidden) {
    if (value is List) {
      for (final item in value) {
        collect(item, hidden);
      }
    } else if (value is Map) {
      final privateValue = _hiddenValue(value, keys);
      value.forEach((key, item) {
        collect(
          item,
          hidden ||
              sensitive(key.toString()) ||
              keys.contains(key) ||
              (privateValue && key == 'value'),
        );
      });
    } else if (hidden && value is String && value.isNotEmpty) {
      values.add(value);
    }
  }

  collect(options, false);
  // If one code is a prefix of another, avoid leaving a visible suffix.
  return values.toList()..sort((a, b) => b.length.compareTo(a.length));
}

String redactText(String text, List<String> secrets) {
  for (final secret in secrets) {
    if (secret.isNotEmpty) text = text.replaceAll(secret, '••••');
  }
  return text;
}

/// Retain field descriptors for rendering and opaque file contents for the
/// Android file bridge. No entered password becomes a default control value.
Json redactResult(
  Json result,
  List<String> secrets,
  Set<String> submittedKeys,
) {
  // The response can introduce a new password control, with a server-chosen
  // key also used in action options. Never turn that value into a future input.
  final controls = result['controls'];
  final keys = <String>{
    ...submittedKeys,
    if (controls is List)
      for (final control in controls.whereType<Map>())
        if (privateControl(control) && control['key'] is String)
          control['key'] as String,
  };
  Object? redact(Object? value) {
    if (value is String) return redactText(value, secrets);
    if (value is List) return value.map(redact).toList();
    if (value is! Map) return value;
    final hidden = _hiddenValue(value, keys);
    return <String, dynamic>{
      for (final entry in value.entries)
        if (entry.key is String &&
            !sensitive(entry.key) &&
            !keys.contains(entry.key))
          entry.key: switch (entry.key) {
            'value' when hidden => '',
            'key' ||
            'type' ||
            'resource' ||
            'mime' ||
            'base64' when entry.value is String => entry.value,
            _ => redact(entry.value),
          },
    };
  }

  return redact(result) as Json;
}
