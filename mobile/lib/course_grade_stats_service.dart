import 'dart:async';

import 'foundation/transport.dart';
import 'geetest_verification.dart';

typedef CourseGradeTarget = ({String courseName, String teacherName});
typedef CourseGradeLookup = ({CourseGradeTarget course, String term});
typedef CourseGradeChallenge = ({String id, GeeTestChallenge verification});

const _invalidResponse = FormatException('课程成绩统计响应异常，请稍后重试。');

enum CourseGradeStatus { available, insufficient, missing }

class CourseGradeStats {
  const CourseGradeStats._(
    this.status, {
    this.mean,
    this.median,
    this.passRate,
    this.fullGpaRate,
  });

  factory CourseGradeStats.fromJson(Object? data) {
    if (data is! Map<String, dynamic>) throw _invalidResponse;
    switch (data['status']) {
      case 'missing':
        return const CourseGradeStats._(CourseGradeStatus.missing);
      case 'insufficient':
        return const CourseGradeStats._(CourseGradeStatus.insufficient);
      case 'unavailable':
        throw const FormatException('成绩统计暂不可用，请稍后重试。');
      case 'available':
        return CourseGradeStats._(
          CourseGradeStatus.available,
          mean: _number(data['mean'], 100),
          median: data['median'] == null ? null : _number(data['median'], 100),
          passRate: _number(data['passRate'], 1),
          fullGpaRate: _number(data['fullGpaRate'], 1),
        );
      default:
        throw _invalidResponse;
    }
  }

  final CourseGradeStatus status;
  final double? mean, median, passRate, fullGpaRate;

  static double _number(Object? value, int max) {
    if (value is! num || !value.isFinite || value < 0 || value > max) {
      throw _invalidResponse;
    }
    return value.toDouble();
  }
}

class CourseGradeStatsService {
  CourseGradeStatsService({SchoolTransport? transport})
    : _http = transport ?? SchoolTransport();

  static final _endpoint = Uri.https(
    'schedule.wiki.jianges.com',
    '/api/course-grade-stats',
  );
  final SchoolTransport _http;

  // Existing Web deployments already expose the public ID in their bound
  // verification frame. Keep those deployments usable without changing a
  // server or embedding a captcha ID in the APK.
  Future<String> _frameCaptchaId(String challengeId) async {
    final uri = _endpoint.replace(
      queryParameters: {
        'parent': 'https://wiki.wustacm.com',
        'challenge': challengeId,
      },
    );
    try {
      final response = await _http
          .send(uri, headers: {'Accept': 'text/html'}, followRedirects: false)
          .timeout(const Duration(seconds: 8));
      if (response.status != 200 ||
          response.uri != uri ||
          response.bytes.length > 65536) {
        throw _invalidResponse;
      }
      final match = RegExp(
        r'window\.initGeetest4\(\{\s*captchaId:\s*"([a-fA-F0-9]{32})"',
      ).firstMatch(response.text);
      if (match == null) throw _invalidResponse;
      return match[1]!;
    } on TimeoutException {
      throw const FormatException('安全验证响应超时，请重试。');
    } on FoundationException {
      throw const FormatException('安全验证暂不可用，请稍后重试。');
    }
  }

  Future<Map<String, dynamic>> _request(Map<String, dynamic> body) async {
    try {
      final response = await _http
          .send(
            _endpoint,
            method: 'POST',
            jsonBody: body,
            headers: {
              'Origin': 'https://wiki.wustacm.com',
              'Accept': 'application/json',
            },
            followRedirects: false,
          )
          .timeout(const Duration(seconds: 22));
      if (response.uri != _endpoint) throw _invalidResponse;
      final Object? data;
      try {
        data = response.json;
      } on FormatException {
        throw _invalidResponse;
      }
      if (data is! Map<String, dynamic>) throw _invalidResponse;
      if (response.status != 200) {
        final message = data['message'];
        throw FormatException(
          message is String && message.isNotEmpty
              ? message
              : '课程成绩统计暂不可用，请稍后重试。',
        );
      }
      return data;
    } on TimeoutException {
      throw const FormatException('课程成绩统计响应超时，请重试。');
    } on FoundationException catch (error) {
      throw FormatException(
        error.code == 'network_timeout' ? '课程成绩统计响应超时，请重试。' : '网络连接异常，请重试。',
      );
    }
  }

  Future<List<CourseGradeTarget>> directory(String keyword) async {
    final data = await _request({'action': 'directory', 'keyword': keyword});
    final courses = data['courses'];
    if (courses is! List) throw _invalidResponse;
    return courses
        .map((row) {
          if (row is! Map<String, dynamic> ||
              row['courseName'] is! String ||
              row['teacherName'] is! String) {
            throw _invalidResponse;
          }
          final courseName = (row['courseName'] as String).trim();
          final teacherName = (row['teacherName'] as String).trim();
          if (courseName.isEmpty || teacherName.isEmpty) throw _invalidResponse;
          return (courseName: courseName, teacherName: teacherName);
        })
        .toSet()
        .toList();
  }

  Future<CourseGradeChallenge> challenge(CourseGradeLookup lookup) async {
    final data = await _request({
      'action': 'challenge',
      'courseName': lookup.course.courseName,
      'teacherName': lookup.course.teacherName,
      'term': lookup.term,
    });
    final id = data['challengeId'];
    if (id is! String || !RegExp(r'^[a-f\d]{48}$').hasMatch(id)) {
      throw _invalidResponse;
    }
    final captchaId = data['captchaId'] ?? await _frameCaptchaId(id);
    if (captchaId is! String) {
      throw const FormatException('安全验证暂不可用，请稍后重试。');
    }
    return (
      id: id,
      verification: GeeTestChallenge(
        captchaId,
        scene: GeeTestScene.courseGradeStats,
      ),
    );
  }

  Future<CourseGradeStats> query(String challengeId, GeeTestProof proof) async {
    final data = await _request({
      'action': 'query',
      'challengeId': challengeId,
      'proof': proof.toJson(),
    });
    return CourseGradeStats.fromJson(data['stats']);
  }

  void close() => _http.close();
}
