import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'data.dart';

const laundryWasherType = 'c9892cb4-bd78-40f6-83c2-ba73383b090a';
bool isRunningWasher(Map<String, dynamic> order) =>
    order['orderType'] == 1 &&
    order['orderStatus'] == 2 &&
    '${order['parentTypeId']}' == laundryWasherType;

Object? laundryPayload(Object? value, {bool authenticated = false}) {
  final root = campusMap(value);
  if (root['code'] is! int) campusFail('invalid_response', '胖乖响应业务码无效。');
  final code = root['code'] as int;
  if (code == 2 && authenticated)
    campusFail('laundry_login_required', '胖乖凭据已失效（业务码 2），请重新登录。');
  if (code != 0) campusFail('laundry_rejected_$code', '胖乖拒绝请求（业务码 $code）。');
  return root['data'];
}

Map<String, dynamic> parseLaundryOrder(Object? value) {
  final order = campusMap(value);
  if (order['id'] is! String ||
      (order['id'] as String).isEmpty ||
      order['orderType'] is! int ||
      order['orderStatus'] is! int)
    campusFail('invalid_response', '胖乖订单结构无效。');
  if (order['parentTypeId'] != null &&
      order['parentTypeId'] is! String &&
      order['parentTypeId'] is! int)
    campusFail('invalid_response', '胖乖设备类型无效。');
  for (final key in ['machineName', 'shopName', 'machineFunctionName']) {
    if (order[key] != null && order[key] is! String)
      campusFail('invalid_response', '胖乖订单字段无效。');
  }
  return order;
}

DateTime? laundryCompletionDate(Object? value) {
  if (value == null || value == '') return null;
  if (value is! String ||
      !RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2}$')
          .hasMatch(value))
    campusFail('invalid_response', '胖乖预计结束时间无效。');
  final date = campusDate(value.substring(0, 10), exact: true);
  final parts = value.substring(11).split(':').map(int.parse).toList();
  if (date == null || parts[0] > 23 || parts[1] > 59 || parts[2] > 59)
    campusFail('invalid_response', '胖乖预计结束时间无效。');
  return DateTime.parse('${value.replaceFirst(' ', 'T')}+08:00').toUtc();
}

Map<String, dynamic> laundrySnapshot(
  Object? value, {
  required DateTime observedAt,
  required DateTime serverDate,
}) {
  final order = parseLaundryOrder(value);
  final completion = laundryCompletionDate(order['completeTime']);
  final seconds = isRunningWasher(order) && completion != null
      ? math.max(
          0,
          (completion.difference(serverDate).inMicroseconds / 1000000).ceil(),
        )
      : null;
  return {
    'order': order,
    'estimatedCompletionTime': completion?.toIso8601String(),
    'observedAt': observedAt.toUtc().toIso8601String(),
    'remainingSeconds': seconds,
  };
}

int? laundryRemaining(Map<String, dynamic> snapshot, DateTime now) {
  final seconds = snapshot['remainingSeconds'] as int?;
  if (seconds == null) return null;
  final observed = DateTime.parse(snapshot['observedAt'] as String);
  final elapsed = math.max(
    0,
    (now.difference(observed).inMicroseconds / 1000000).floor(),
  );
  return math.max(0, seconds - elapsed);
}

int laundryCacheLifetime(int seconds) => seconds > 600
    ? 120
    : seconds > 300
    ? 60
    : seconds > 120
    ? 30
    : 0;

bool laundrySnapshotIsFresh(Map<String, dynamic> snapshot, DateTime now) {
  final remaining = laundryRemaining(snapshot, now);
  final age = now.difference(DateTime.parse(snapshot['observedAt'] as String));
  return remaining != null &&
      !age.isNegative &&
      age.inMicroseconds < laundryCacheLifetime(remaining) * 1000000;
}

DateTime laundryServerDate(String? header, DateTime fallback) {
  try {
    return header == null ? fallback : HttpDate.parse(header);
  } on HttpException {
    return fallback;
  }
}

class CampusLaundryCredential {
  CampusLaundryCredential(
    this.userID,
    this.token,
    this.firstVerifiedAt,
    this.lastVerifiedAt,
  );
  final String userID, token;
  final DateTime firstVerifiedAt, lastVerifiedAt;
  static final _swiftEpoch = DateTime.utc(2001);
  static DateTime _date(Object? value) {
    if (value is num && value.isFinite)
      return _swiftEpoch.add(Duration(microseconds: (value * 1000000).round()));
    final date = value is String ? DateTime.tryParse(value) : null;
    if (date == null) campusFail('invalid_credential', '保存的胖乖凭据日期无效。');
    return date.toUtc();
  }

  static CampusLaundryCredential decode(String value) {
    try {
      final root = campusMap(jsonDecode(utf8.decode(base64Decode(value))));
      if (root['token'] is! String || (root['token'] as String).isEmpty)
        campusFail('invalid_credential', '保存的胖乖凭据无效。');
      return CampusLaundryCredential(
        campusID(root['userID']),
        root['token'] as String,
        _date(root['firstVerifiedAt']),
        _date(root['lastVerifiedAt']),
      );
    } on FormatException {
      campusFail('invalid_credential', '保存的胖乖凭据格式无效。');
    }
  }

  String encode() => base64Encode(
    utf8.encode(
      jsonEncode({
        'userID': userID,
        'token': token,
        'firstVerifiedAt':
            firstVerifiedAt.difference(_swiftEpoch).inMicroseconds / 1000000,
        'lastVerifiedAt':
            lastVerifiedAt.difference(_swiftEpoch).inMicroseconds / 1000000,
      }),
    ),
  );
  @override
  String toString() => 'CampusLaundryCredential';
}
