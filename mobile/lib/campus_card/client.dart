import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'access.dart';
import 'details.dart';
import 'models.dart';
import 'transactions.dart';

abstract interface class CardPlatform {
  Future<String> recognize(Uint8List image);
  Future<String> seal(String json, String publicKey);
  Future<String> unwrap(String data);
  Future<String?> load(String key);
  Future<void> save(String key, String value);
  Future<void> clear(String key);
}

typedef CardWireResponse = ({int status, Uint8List bytes});

abstract interface class CardWire {
  Future<CardWireResponse> send(String path, {CardJson? body, String? token});
  void close();
}

class SchoolCardWire implements CardWire {
  final HttpClient _http = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15);
  @override
  Future<CardWireResponse> send(
    String path, {
    CardJson? body,
    String? token,
  }) async {
    final uri = Uri.parse('https://ykt.wust.edu.cn/server/$path');
    if (uri.host != 'ykt.wust.edu.cn' || !uri.path.startsWith('/server/'))
      throw const CardFailure('invalid_input', '不支持的学校请求。');
    try {
      return await (() async {
        final request = await _http.openUrl(body == null ? 'GET' : 'POST', uri);
        request.followRedirects = false;
        request.headers.set('V8-Language', 'zh-CN');
        if (token != null) request.headers.set('Authorization', token);
        if (body != null) {
          request.headers.contentType = ContentType.json;
          request.write(jsonEncode(body));
        }
        final response = await request.close();
        final bytes = BytesBuilder(copy: false);
        await for (final chunk in response) {
          if (bytes.length + chunk.length > 1024 * 1024)
            throw const CardFailure('invalid_response', '学校响应过大。');
          bytes.add(chunk);
        }
        return (status: response.statusCode, bytes: bytes.takeBytes());
      })().timeout(const Duration(seconds: 25));
    } on TimeoutException {
      throw const CardFailure('temporary_failure', '学校响应超时，请稍后重试。');
    } on IOException {
      throw const CardFailure('temporary_failure', '暂时无法连接学校一卡通。');
    }
  }

  @override
  void close() => _http.close(force: true);
}

class CardSession {
  const CardSession(this.access, this.refresh);
  final String access, refresh;
  static CardSession parse(Object? value) {
    final map = cardMap(value);
    bool valid(Object? token) =>
        token is String &&
        token.isNotEmpty &&
        token.length <= 8192 &&
        RegExp(r'^[!-~]+$').hasMatch(token);
    if (!valid(map['accessToken']) || !valid(map['refreshToken']))
      throw const CardFailure('invalid_response', '学校未返回完整会话。');
    return CardSession(map['accessToken'], map['refreshToken']);
  }

  CardJson get json => {'accessToken': access, 'refreshToken': refresh};
  @override
  String toString() => 'CardSession';
}

/// One immutable, already verified school identity. Card credentials never
/// become school SSO credentials, and school cookies never enter this client.
class CampusCardClient implements CardAccess {
  CampusCardClient({
    required this.account,
    required this.platform,
    CardWire? wire,
    this.onStage,
  }) : wire = wire ?? SchoolCardWire() {
    if (!validCardIdentity(account))
      throw const CardFailure('identity_required', '请先登录学校账号。');
  }
  final String account;
  final CardPlatform platform;
  final CardWire wire;
  final void Function(String)? onStage;
  CardSession? _session;
  List<CardTradeType> _types = [];
  CardTradeConfig? _tradeConfig;
  Future<void>? _refreshing;
  bool _busy = false, _closed = false;
  int _version = 0, _failures = 0;
  bool _blocked = false;
  bool _loginStateLoaded = false;
  String? _attempted, _rejected;
  final Set<Future<Object?>> _pending = {};
  String get _sessionKey => 'campus-card:session:$account';
  String get _passwordKey => 'campus-card:password:$account';
  String get _rememberKey => 'campus-card:remember:$account';
  bool _rememberByDefault = true;
  bool get rememberByDefault => _rememberByDefault;
  String get _blockedKey => 'campus-card:blocked:$account';
  bool get authenticated => _session != null;
  bool get blocked => _blocked;
  Future<void> _loadLoginState(int version) async {
    if (_loginStateLoaded) return;
    _rememberByDefault = await platform.load(_rememberKey) != 'off';
    _check(version);
    final raw = await platform.load(_blockedKey);
    _check(version);
    if (raw != null) {
      try {
        final state = cardMap(jsonDecode(raw));
        _failures = state['failures'] is int
            ? (state['failures'] as int).clamp(0, 5)
            : 5;
        _attempted = state['attempted'] as String?;
        _rejected = state['rejected'] as String?;
        _blocked = _rejected != null;
      } catch (_) {
        _blocked = true;
        _failures = 5;
      }
    }
    _loginStateLoaded = true;
  }

  Future<void> _saveLoginState() => platform.save(
    _blockedKey,
    jsonEncode({
      'failures': _failures,
      'attempted': _attempted,
      'rejected': _rejected,
    }),
  );
  void _check(int version) {
    if (_closed || version != _version)
      throw const CardFailure('cancelled', '操作已取消。');
  }

  Future<T> _track<T>(Future<T> Function(int version) work) {
    final version = _version;
    _check(version);
    late final Future<T> pending;
    pending = work(version).whenComplete(() => _pending.remove(pending));
    _pending.add(pending);
    return pending;
  }

  Future<bool> restore() => _track((version) async {
    await _loadLoginState(version);
    _check(version);
    final saved = await platform.load(_sessionKey);
    _check(version);
    if (saved == null) return false;
    try {
      _session = CardSession.parse(jsonDecode(saved));
    } on FormatException {
      await platform.clear(_sessionKey);
    } on CardFailure {
      await platform.clear(_sessionKey);
    }
    _check(version);
    return authenticated;
  });

  /// A session can be cleared before a renewal finishes. Reuse only this
  /// account's opted-in PIN, under the same rejection and retry limits.
  Future<bool> restoreRemembered() => _track((version) async {
    await _loadLoginState(version);
    _check(version);
    if (authenticated) return true;
    if (!_rememberByDefault || _blocked || _failures >= 5) return false;
    final password = await platform.load(_passwordKey);
    _check(version);
    if (password == null) return false;
    await login(password, remember: true, manual: false);
    return authenticated;
  });

  Future<Object?> _post(String path, CardJson body, {String? token}) async {
    final response = await wire.send(path, body: body, token: token);
    if (response.status == 401)
      throw const CardFailure('login_required', '一卡通会话已过期。');
    if (response.status == 429)
      throw const CardFailure('rate_limited', '学校请求较多，请稍后重试。');
    if (response.status != 200)
      throw const CardFailure('temporary_failure', '学校一卡通暂时不可用。');
    try {
      var data = cardMap(jsonDecode(utf8.decode(response.bytes)));
      if (data['data'] is String)
        data = cardMap(jsonDecode(await platform.unwrap(data['data'])));
      if (data['success'] != true) {
        final code = data['code']?.toString(), message = data['message'];
        if (code == '401' || message == 'token过期')
          throw const CardFailure('login_required', '一卡通会话已过期。');
        // Interpret only explicit failures. Ambiguous rejection never triggers
        // another password submission or gets counted as a CAPTCHA success.
        if (message is String) {
          if (RegExp('密码.*(错误|不正确)|密码已过期|账号.*锁定|账户.*锁定').hasMatch(message))
            throw const CardFailure(
              'credentials_rejected',
              '一卡通密码被拒绝或账号受限，请在学校页面检查后更新密码。',
            );
          if (RegExp('验证码.*(错误|不正确|失效|过期)').hasMatch(message))
            throw const CardFailure('captcha_rejected', '验证码未通过，正在更换。');
        }
        throw const CardFailure('rejected', '学校未接受此次操作，请检查一卡通状态。');
      }
      return data['resultData'];
    } on FormatException {
      throw const CardFailure('invalid_response', '学校一卡通返回格式异常。');
    }
  }

  Future<void> login(
    String input, {
    bool? remember,
    bool manual = true,
  }) => _track((version) async {
    if (_busy) throw const CardFailure('busy', '已有一卡通登录正在进行。');
    final password = cardLoginPassword(input);
    _busy = true;
    try {
      await _loadLoginState(version);
      final fingerprint = sha256
          .convert(utf8.encode('$account\u0000$password'))
          .toString();
      if (_rejected == fingerprint || (!manual && (_blocked || _failures >= 5)))
        throw const CardFailure('retry_stopped', '该密码已被拒绝，请更新一卡通密码。');
      if (manual && _attempted != fingerprint) {
        _failures = 0;
        _blocked = false;
        _rejected = null;
      }
      if (_failures >= 5)
        throw const CardFailure('retry_stopped', '登录累计失败五次，请更新一卡通密码后再试。');
      _attempted = fingerprint;
      await _saveLoginState();
      _check(version);
      while (_failures < 5) {
        _check(version);
        try {
          onStage?.call('正在获取验证码');
          final random = Random.secure();
          final id = List.generate(
            4,
            (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
          ).join();
          final challenge = await wire.send('home/imgCode?id=$id');
          _check(version);
          if (challenge.status != 200 || challenge.bytes.isEmpty)
            throw const CardFailure('temporary_failure', '验证码获取失败。');
          onStage?.call('正在识别验证码');
          final code = await platform.recognize(challenge.bytes);
          _check(version);
          if (!RegExp(r'^[A-Za-z0-9]{4}$').hasMatch(code))
            throw const CardFailure('recognition_failed', '验证码识别未通过，请稍后重试。');
          final encryption = cardMap(
            await _post('auth/getEncrypt', {'pc': true}),
          );
          _check(version);
          if (encryption['id'] is! String || encryption['publicKey'] is! String)
            throw const CardFailure('invalid_response', '学校登录上下文异常。');
          final params = await platform.seal(
            jsonEncode({
              'codeId': id,
              'code': code,
              'mer': 0,
              'userCode': account,
              'password': password,
            }),
            encryption['publicKey'],
          );
          _check(version);
          onStage?.call('正在登录一卡通');
          final session = CardSession.parse(
            await _post('auth/host/pcauth', {
              'id': encryption['id'],
              'params': params,
            }),
          );
          _check(version);
          await platform.save(_sessionKey, jsonEncode(session.json));
          _check(version);
          if (remember == true) {
            await platform.save(_passwordKey, password);
          } else {
            await platform.clear(_passwordKey);
          }
          _check(version);
          // Store only the explicit opt-out, separately from the encrypted PIN.
          // An automatic session renewal must not change this preference.
          if (manual && remember != null && remember != _rememberByDefault) {
            if (remember) {
              await platform.clear(_rememberKey);
            } else {
              await platform.save(_rememberKey, 'off');
            }
            _check(version);
            _rememberByDefault = remember;
          }
          _session = session;
          _failures = 0;
          _attempted = null;
          _rejected = null;
          await platform.clear(_blockedKey);
          _check(version);
          return;
        } on CardFailure catch (error) {
          _check(version);
          _failures++;
          if (error.code == 'credentials_rejected') {
            _blocked = true;
            _rejected = fingerprint;
            _session = null;
            await platform.clear(_passwordKey);
            await platform.clear(_sessionKey);
            await _saveLoginState();
            rethrow;
          }
          await _saveLoginState();
          if (![
                'captcha_rejected',
                'recognition_failed',
              ].contains(error.code) ||
              _failures >= 5)
            rethrow;
          await Future<void>.delayed(Duration(milliseconds: 300 * _failures));
        }
      }
      throw const CardFailure('retry_stopped', '连续识别失败，已暂停登录。');
    } finally {
      _busy = false;
    }
  });

  Future<void> _renew(int version) async {
    if (_refreshing != null) return _refreshing;
    late final Future<void> task;
    task =
        (() async {
          final previous = _session;
          if (previous == null)
            throw const CardFailure('login_required', '请输入一卡通密码。');
          try {
            onStage?.call('正在更新一卡通会话');
            final next = CardSession.parse(
              await _post('auth/updateToken', {
                'refreshToken': previous.refresh,
              }),
            );
            _check(version);
            await platform.save(_sessionKey, jsonEncode(next.json));
            _check(version);
            _session = next;
          } on CardFailure catch (error) {
            if (error.code == 'login_required') {
              _session = null;
              await platform.clear(_sessionKey);
              _check(version);
              if (await restoreRemembered()) return;
            }
            rethrow;
          }
        })().whenComplete(() {
          if (identical(_refreshing, task)) _refreshing = null;
        });
    return _refreshing = task;
  }

  Future<Object?> _query(String path, CardJson body) => _track((version) async {
    final before = _session;
    if (before == null) throw const CardFailure('login_required', '请输入一卡通密码。');
    try {
      final result = await _post(path, body, token: before.access);
      _check(version);
      return result;
    } on CardFailure catch (error) {
      _check(version);
      if (error.code != 'login_required') rethrow;
      if (identical(before, _session)) await _renew(version);
      _check(version);
      final renewed = _session;
      if (renewed == null)
        throw const CardFailure('login_required', '请输入一卡通密码。');
      try {
        final result = await _post(path, body, token: renewed.access);
        _check(version);
        return result;
      } on CardFailure catch (retryError) {
        _check(version);
        if (retryError.code == 'login_required' &&
            identical(_session, renewed)) {
          _session = null;
          await platform.clear(_sessionKey);
          _check(version);
        }
        rethrow;
      }
    }
  });

  Future<CardProfile> profile() async {
    try {
      return CardProfile.parse(await _query('user/info', {}), account);
    } on CardFailure catch (error) {
      if (error.code == 'identity_mismatch') await _clearIdentity();
      rethrow;
    }
  }

  Future<String?> balance() async => (await profile()).balance;
  Future<List<CardTradeType>> tradeTypes() async {
    return _types = CardTradeType.parse(await _query('user/tradeListType', {}));
  }

  Future<CardTradeConfig> tradeConfig() async {
    return _tradeConfig = CardTradeConfig.parse(
      await _query('user/tradeListConfig', {'balance': true}),
    );
  }

  Future<CardTransactionPage> transactions({
    required CardTradeType type,
    required DateTime from,
    required DateTime to,
    int pageNo = 0,
    int pageSize = 10,
    CardWallet? wallet,
  }) async {
    final start = DateTime.utc(from.year, from.month, from.day);
    final end = DateTime.utc(to.year, to.month, to.day);
    final types = wallet == null
        ? _types
        : _tradeConfig?.types ?? <CardTradeType>[];
    if (!types.contains(type) ||
        (wallet != null &&
            !(_tradeConfig?.wallets.contains(wallet) ?? false)) ||
        pageNo < 0 ||
        pageNo > 1000 ||
        !const [10, 20, 50].contains(pageSize) ||
        end.isBefore(start) ||
        end.difference(start).inDays > 366)
      throw const CardFailure('invalid_input', '请选择学校返回的交易类型和有效日期范围（最多一年）。');
    return CardTransactionPage.parse(
      await _query(
        wallet == null ? 'user/tradeListByPage' : 'user/balanceTradeList',
        {
          'pageSize': pageSize,
          'pageNo': pageNo,
          'tradeType': type.id,
          'fromDate': cardDate(from),
          'toDate': cardDate(to),
          if (wallet != null) 'accType': wallet.id,
        },
      ),
      pageNo,
      pageSize,
      ledger: wallet != null,
    );
  }

  Future<List<CardSpendGroup>> spending({
    required DateTime from,
    required DateTime to,
  }) async {
    checkSummaryDates(from, to);
    return CardSpendGroup.parse(
      await _query('bllt/queryConsumeGroupByType', {
        'startdate': cardDate(from).substring(0, 7),
        'enddate': cardDate(to).substring(0, 7),
      }),
    );
  }

  Future<void> checkElectricity() async {
    final types = await _query('utilities/typeList', {});
    if (types is! List ||
        !types.whereType<Map>().any(
          (e) => e['utilityType'] == 'electric' && e['enable'] == true,
        ))
      throw const CardFailure('service_disabled', '学校当前未开放电费查询。');
  }

  Future<CardLocation?> defaultLocation() async => CardLocation.fromConfig(
    cardMap(await _query('utilities/config', electricBody))['location'],
  );
  Future<List<CardLocation>> locations(CardLocation parent) async {
    if (parent.end || parent.next == null)
      throw const CardFailure('invalid_input', '已经选到末级电表。');
    return CardLocation.choices(
      parent,
      cardMap(
        await _query('utilities/location', {
          ...parent.body,
          'locationType': parent.next == 'subArea' ? 'subarea' : parent.next,
        }),
      ),
    );
  }

  Future<CardReading> reading(CardLocation room) async {
    if (!room.end || room.fields['room']!.isEmpty)
      throw const CardFailure('invalid_input', '请先选到具体电表。');
    return CardReading.parse(
      room,
      cardMap(await _query('utilities/account', room.body)),
    );
  }

  @override
  bool get canRemember => true;

  @override
  Future<CardReading?> currentReading() async {
    await checkElectricity();
    final room = await defaultLocation();
    return room == null ? null : reading(room);
  }

  @override
  Future<CardBills> bills(
    DateTime from,
    DateTime to,
    CardBillType type,
    int page,
  ) async {
    checkTradeDates(from, to, page);
    final result = await _query('bllt/queryCardSelfTradeList', {
      'starttime': cardDate(from),
      'endtime': cardDate(to),
      'tradetype': type.id,
      'pageNumber': page,
      'pageSize': 20,
    });
    return CardBills.parse(cardMap(result), page, viaWiki: false);
  }

  List<CardTradeType> _noticeTypes = const [];

  @override
  Future<List<CardTradeType>> noticeTypes() async =>
      _noticeTypes = readNoticeTypes(await _query('home/pcNoticeTypeList', {}));

  Future<CardJson> _noticeQuery(String path, CardJson body) async {
    final context = cardMap(await _query('auth/getEncrypt', {'pc': true}));
    final key = context['publicKey'], id = context['id'];
    if (key is! String || key.isEmpty || id is! String || id.isEmpty)
      invalidCardData();
    final params = await platform.seal(jsonEncode(body), key);
    return cardMap(await _query(path, {'id': id, 'params': params}));
  }

  @override
  Future<CardNotices> notices(CardTradeType? type, int page) async {
    if (page < 0 ||
        page > 1000 ||
        type != null && !_noticeTypes.contains(type)) {
      throw const CardFailure('invalid_notice_filter', '请重新选择通知分类。');
    }
    final data = await _noticeQuery('home/pcNoticePage', {
      'pageNo': page,
      'pageSize': 10,
      'typeId': type?.id ?? '',
    });
    return CardNotices.parse(data, page);
  }

  @override
  Future<CardNotice> notice(String id) async => CardNotice.parse(
    await _noticeQuery('home/pcNotice', {'id': cardId(id)}),
    expectedId: id,
  );

  @override
  Future<Map<String, String>> information(CardInfo kind) async {
    void verify(CardJson row) {
      if (row['idSerial'] != null && row['idSerial'].toString() != account) {
        throw const CardFailure('identity_mismatch', '一卡通身份与学校账号不匹配。');
      }
    }

    try {
      switch (kind) {
        case CardInfo.lost:
          final rows = await _query('card/lossList', {'idSerial': account});
          if (rows is! List || rows.length > 100) invalidCardData();
          for (final item in rows) {
            verify(cardMap(item));
          }
          return lostDetails(rows.isEmpty ? null : cardMap(rows.first));
        case CardInfo.limits:
          final user = cardMap(cardMap(await _query('user/info', {}))['user']);
          verify(user);
          return limitDetails(user);
        case CardInfo.water:
          return waterDetails(cardMap(await _query('water/config', {})));
      }
    } on CardFailure catch (error) {
      if (error.code == 'identity_mismatch') await _clearIdentity();
      rethrow;
    }
  }

  Future<void> _clearIdentity() async {
    _session = null;
    await platform.clear(_sessionKey);
    await platform.clear(_passwordKey);
  }

  @override
  void close() {
    _version++;
    _noticeTypes = const [];
    _closed = true;
    _session = null;
    _types = [];
    _tradeConfig = null;
    wire.close();
  }

  Future<void> logout() async {
    close();
    await Future.wait(
      _pending.toList().map((task) async {
        try {
          await task;
        } catch (_) {}
      }),
    );
    await platform.clear(_sessionKey);
    await platform.clear(_passwordKey);
    // Logging out of this service cannot make a rejected password eligible
    // again. Explicit school-account removal clears the entire namespace.
    if (_loginStateLoaded && !_blocked && _failures == 0)
      await platform.clear(_blockedKey);
  }
}
