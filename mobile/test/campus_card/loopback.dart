import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The production client still constructs the real HTTPS URL. No external
// connection is made and there is no endpoint override in app configuration.
class CardLoopback implements HttpClient {
  CardLoopback(this.port);
  final int port;
  final http = HttpClient()..findProxy = (_) => 'DIRECT';
  @override
  set connectionTimeout(Duration? value) => http.connectionTimeout = value;
  @override
  Future<HttpClientRequest> postUrl(Uri url) {
    expect(url.toString(), 'https://schedule.wiki.jianges.com/api/campus-card');
    return http.postUrl(Uri.http('127.0.0.1:$port', url.path));
  }

  @override
  void close({bool force = false}) => http.close(force: force);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
