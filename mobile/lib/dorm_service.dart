import 'dart:async';
import 'foundation/transport.dart';
import 'geetest_verification.dart';

class DormResult {
  const DormResult(this.area, this.room, this.type, this.people);
  final String area, room, type;
  final int? people;
  String get label => const {
    'standard_5': '标准五人寝',
    'standard_4': '标准四人寝',
    'special_5': '特殊五人寝',
    'special_4': '特殊四人寝',
    'special_3': '特殊三人寝',
    'unknown': '暂未确认寝室类型',
  }[type]!;
}

class DormService {
  DormService({SchoolTransport? transport})
    : _http = transport ?? SchoolTransport();
  final SchoolTransport _http;
  static final _base = Uri.https('dorm.wustacm.com', '/');

  Future<Map<String, dynamic>> _request(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = _base.resolve(path);
    try {
      final response = await _http
          .send(
            uri,
            method: body == null ? 'GET' : 'POST',
            jsonBody: body,
            headers: {'Accept': 'application/json'},
            followRedirects: false,
          )
          .timeout(
            const Duration(seconds: 25),
            onTimeout: () {
              _http.close();
              throw const FormatException('查询服务响应超时，请重试');
            },
          );
      if (response.uri != uri || response.bytes.length > 100000)
        throw const FormatException('查询服务响应异常，请重试');
      Object? data;
      try {
        data = response.json;
      } on FormatException {
        throw const FormatException('查询服务响应异常，请重试');
      }
      if (data is! Map<String, dynamic>)
        throw const FormatException('查询服务响应异常，请重试');
      if (response.status != 200 || body != null && data['success'] != true) {
        throw FormatException(switch (data['code']) {
          'ROOM_UNAVAILABLE' => '未查到该寝室，请检查区域和寝室号',
          'INVALID_REQUEST' => '请检查区域和完整寝室号',
          'HUMAN_VERIFICATION_REQUIRED' => '验证已失效，请重新查询并验证',
          'VERIFICATION_UNAVAILABLE' => '验证服务暂不可用，请稍后重试',
          'RATE_LIMITED' => '查询过于频繁，请稍后重试',
          _ => '宿舍查询服务暂不可用，请稍后重试',
        });
      }
      return data;
    } on FoundationException catch (error) {
      throw FormatException(
        error.code == 'network_timeout' ? '查询服务响应超时，请重试' : '网络连接异常，请重试',
      );
    }
  }

  Future<GeeTestChallenge?> challenge() async {
    final config = await _request('/api/public-config');
    if (config['geetest_enabled'] == false) return null;
    if (config['geetest_enabled'] != true ||
        config['geetest_captcha_id'] is! String) {
      throw const FormatException('验证服务配置异常，请稍后重试');
    }
    return GeeTestChallenge(config['geetest_captcha_id']);
  }

  Future<DormResult> query(
    String area,
    String room, {
    GeeTestProof? proof,
  }) async {
    if (!['A', 'B', 'C', 'D'].contains(area) ||
        !RegExp(r'^\d{3,16}$').hasMatch(room)) {
      throw const FormatException('请检查区域和完整寝室号');
    }
    final data = (await _request(
      '/api/query',
      body: {
        'area': area,
        'room': room,
        if (proof != null) 'geetest': proof.toJson(),
      },
    ))['data'];
    const types = {
      'standard_5': 5,
      'standard_4': 4,
      'special_5': 5,
      'special_4': 4,
      'special_3': 3,
      'unknown': null,
    };
    if (data is! Map ||
        data['area'] != area ||
        data['room']?.toString() != room ||
        !types.containsKey(data['type']) ||
        data['people'] != types[data['type']] ||
        data['people'] != null && data['people'] is! int) {
      throw const FormatException('寝室查询结果异常，请重试');
    }
    return DormResult(area, room, data['type'], data['people']);
  }

  void close() => _http.close();
}
