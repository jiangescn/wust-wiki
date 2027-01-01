import 'dart:convert';

import '../platform.dart';
import '../shuttle_schedule.dart';
import '../transport.dart';
import 'access.dart';
import 'data.dart';
import 'response.dart';
import 'shuttle_labels.dart';

class ShuttleService {
  ShuttleService(this.access, this.platform);

  final CampusAccess access;
  SchoolTransport get http => access.http;
  final FoundationPlatform platform;

  String? _portalXsrf;

  void _captureXsrf(SchoolResponse response) {
    final cookie = response.headers['set-cookie'];
    if (cookie == null) return;
    final match = RegExp(r'(?:^|[,;]\s*)XSRF-TOKEN=([^;,]+)')
        .firstMatch(cookie);
    if (match != null) _portalXsrf = Uri.decodeComponent(match[1]!);
  }

  static String? _portalAuthorization(Uri uri) {
    final encoded = uri.toString();
    final marker = encoded.indexOf('#');
    final fragment = marker < 0 ? '' : encoded.substring(marker + 1);
    final address = marker < 0 ? encoded : encoded.substring(0, marker);
    final queries = [
      if (fragment.contains('?')) fragment.substring(fragment.indexOf('?') + 1),
      if (address.contains('?')) address.substring(address.indexOf('?') + 1),
    ];
    for (final query in queries) {
      for (final item in query.split('&')) {
        final equals = item.indexOf('=');
        if (equals < 0) continue;
        final key = Uri.decodeComponent(item.substring(0, equals));
        final value = Uri.decodeComponent(item.substring(equals + 1));
        if (['Authorization', 'tokenId'].contains(key) && value.isNotEmpty)
          return value;
      }
    }
    return null;
  }

  Future<Map<String, String>> _portalHeaders() async {
    final timestamp = '${DateTime.now().millisecondsSinceEpoch}';
    final digest = await platform.invoke('digest', {
      'algorithm': 'MD5',
      'data': base64Encode(utf8.encode(shuttleSignatureInput(timestamp))),
    });
    final value = digest['data'];
    if (value is! String) campusFail('invalid_response', '原生签名能力返回格式无效。');
    final bytes = base64Decode(value);
    if (bytes.length != 16) campusFail('invalid_response', '原生 MD5 签名长度无效。');
    return {
      'Accept': 'application/json, text/plain, */*',
      'X-Requested-With': 'XMLHttpRequest',
      'Referer': 'https://portal.wust.edu.cn/',
      'csrfTimestamp': timestamp,
      'csrfToken': bytes.map((v) => v.toRadixString(16).padLeft(2, '0')).join(),
      if (_portalXsrf != null) 'X-XSRF-TOKEN': _portalXsrf!,
    };
  }

  Future<Map<String, dynamic>> _portalRequest(
    String path, {
    String method = 'GET',
    Map<String, String> headers = const {},
  }) async {
    final uri = Uri.https(
      'portal.wust.edu.cn',
      '/$path',
      method == 'GET'
          ? {'_t': '${DateTime.now().millisecondsSinceEpoch ~/ 1000}'}
          : null,
    );
    final response = await http.send(
      uri,
      method: method,
      form: method == 'POST' ? {} : null,
      headers: {...await _portalHeaders(), ...headers},
      followRedirects: false,
    );
    _captureXsrf(response);
    if (!sameOrigin(response.uri, Uri.parse('https://portal.wust.edu.cn')))
      campusFail('unexpected_redirect', '信息门户跳转到非预期地址。');
    if (response.status == 401 ||
        (response.status >= 300 && response.status < 400))
      throw FoundationException('authentication_required', '信息门户会话未建立或已失效。');
    checkStatus(response);
    final root = campusMap(response.json), meta = campusMap(root['meta']);
    final code = campusInt(meta['statusCode']);
    if ([302, 401].contains(code))
      throw FoundationException(
        'authentication_required',
        '信息门户会话未建立或已失效（业务码 $code）。',
      );
    if (meta['success'] is! bool) campusFail('invalid_response', '信息门户状态字段无效。');
    if (meta['success'] != true)
      campusFail('shuttle_rejected_$code', '信息门户拒绝请求（业务码 $code）。');
    return campusMap(root['data']);
  }

  Future<Map<String, dynamic>> query() async {
    final tgt = access.ticketProvider == null ? await access.tgt() : null;
    const callback = 'https://portal.wust.edu.cn/shiro-cas';
    Future<Map<String, dynamic>> fetch([String? authorization]) async {
      access.onQuery?.call();
      final profile = await _portalRequest(
        'tryLoginUserInfo',
        method: 'POST',
        headers: {
          'gatewayAppId': 'ly-upp',
          'Content-Type': 'application/x-www-form-urlencoded;charset=utf-8',
          'Origin': 'https://portal.wust.edu.cn',
          'Authorization': authorization ?? 'undefined',
        },
      );
      if (profile['userId'] == '')
        throw FoundationException('authentication_required', '信息门户没有有效登录用户。');
      final userID = campusID(profile['userId']);
      final card = await _portalRequest(
        'api/upp/contentDisplay/queryAppointCard/e05973ba27214e7a97234733848f05d5',
        headers: {
          'Authorization': profile['accessToken'] is String
              ? profile['accessToken'] as String
              : 'null',
          'loginUserId': userID,
          'loginUserName': userID,
          if (profile['orgId'] != null)
            'loginUserOrgId': campusID(profile['orgId']),
          if (profile['departmentId'] != null)
            'loginUserDeptId': campusID(profile['departmentId']),
        },
      );
      final content = campusMap(card['contentDisplay'])['html'];
      if (content is! String) campusFail('invalid_response', '校车信息卡片缺少正文。');
      return readShuttleCard(content);
    }

    Map<String, dynamic> schedule;
    try {
      schedule = await fetch();
    } on FoundationException catch (error) {
      if (error.code != 'authentication_required') rethrow;
      final prepare = await http.send(
        Uri.https('portal.wust.edu.cn', '/auth', {
          'service': 'https://portal.wust.edu.cn/#/index70',
        }),
        followRedirects: false,
      );
      if (!sameOrigin(prepare.uri, Uri.parse('https://portal.wust.edu.cn')) ||
          prepare.status < 300 ||
          prepare.status >= 400)
        campusFail('invalid_response', '信息门户认证预热失败。');
      final location = prepare.headers['location'];
      final redirect = location == null || campusURLHasUserInfo(location)
          ? null
          : Uri.tryParse(location);
      if (redirect == null ||
          !sameOrigin(redirect, Uri.parse('https://auth.wust.edu.cn')) ||
          !{
            '/lyuapServer/login',
            '/authserver/login',
          }.contains(redirect.path) ||
          redirect.queryParameters['service'] != callback)
        campusFail('invalid_response', '信息门户认证目标无效。');
      final ticket = await access.ticket(tgt, callback);
      final exchanged = await access.followWithin(
        Uri.parse(callback).replace(queryParameters: {'ticket': ticket}),
        Uri.parse('https://portal.wust.edu.cn'),
        observe: _captureXsrf,
        stopAt: (uri) => _portalAuthorization(uri) != null,
      );
      String? authorization;
      if (exchanged.status >= 300 && exchanged.status < 400) {
        final target = exchanged.headers['location'];
        if (target == null) campusFail('invalid_response', '信息门户认证回调缺少地址。');
        authorization = _portalAuthorization(exchanged.uri.resolve(target));
        if (authorization == null)
          throw FoundationException('authentication_required', '信息门户认证未返回授权。');
      } else {
        checkStatus(exchanged);
        authorization = _portalAuthorization(exchanged.uri);
      }
      schedule = await fetch(authorization);
    }
    return {
      'title': schedule['title'],
      'message': (schedule['notes'] as List).join('\n'),
      'rows': [
        for (final departure in campusRecords(schedule['departures']))
          campusRow(
            '${shuttleDirection(departure['origin'] as String, departure['destination'] as String)} ${departure['departureTime']}',
            {
              '日期': departure['operatingDays'],
              '起点': departure['origin'],
              '终点': departure['destination'],
              '发车时间': departure['departureTime'],
              '行车线路': departure['route'],
            },
          ),
      ],
      'schedule': schedule,
    };
  }
}
