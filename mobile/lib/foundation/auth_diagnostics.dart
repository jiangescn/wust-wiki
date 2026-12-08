import 'dart:convert';

const schoolAuthTraceEnabled = bool.fromEnvironment('WIKI_AUTH_TRACE');

// Opt-in device diagnosis: never pass credentials, cookie values, query strings,
// request/response bodies, account IDs, challenges or signatures here.
void schoolAuthTrace(String event, Map<String, Object?> fields) {
  if (schoolAuthTraceEnabled) {
    print('WIKI_AUTH ${jsonEncode({'event': event, ...fields})}');
  }
}
