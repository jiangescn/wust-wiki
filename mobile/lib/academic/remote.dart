import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../service_endpoints.dart';
import 'models.dart';

/// The website login endpoint has no access to local school credentials.
Future<Json> sendRemoteAcademic(
  Json body,
  String bearer, {
  required Future<void> Function() onUnauthorized,
}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
  try {
    return await (() async {
      final req = await client.postUrl(
        Uri.https(academicHost, '/api/academic'),
      );
      req.followRedirects = false;
      req.headers.contentType = ContentType.json;
      req.headers.set('Origin', wikiAcademicOrigin);
      if (bearer.isNotEmpty) req.headers.set('Authorization', 'Bearer $bearer');
      req.write(jsonEncode({...body, 'sessionPolicy': 'school'}));
      final response = await req.close();
      final raw = await utf8.decoder.bind(response).join();
      Object? data;
      try {
        data = jsonDecode(raw);
      } on FormatException {
        if (response.statusCode == 200) rethrow;
      }
      if (response.statusCode == 401 && bearer.isNotEmpty)
        await onUnauthorized();
      if (response.statusCode != 200 || data is! Json)
        throw AcademicApiException(
          data is Json && data['message'] is String
              ? data['message'] as String
              : '教务服务暂不可用',
          response.statusCode,
          code: data is Json && data['code'] is String
              ? data['code'] as String
              : null,
          retryAfter: int.tryParse(
            response.headers.value(HttpHeaders.retryAfterHeader) ?? '',
          ),
        );
      return data;
    })().timeout(const Duration(seconds: 45));
  } finally {
    client.close(force: true);
  }
}
