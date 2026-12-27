import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../academic.dart' show campusCardEndpoint, wikiAcademicOrigin;
import 'access.dart';
import 'details.dart';
import 'models.dart';
import 'transactions.dart';

/// Used only for a Wiki web/WeChat academic session. A local session has no
/// Bearer and must stay with the on-device client.
class WikiCardClient implements CardAccess {
  WikiCardClient._(this._bearer, this._http);
  final String _bearer;
  final HttpClient _http;
  HttpClientRequest? _pending;
  bool _closed = false, _busy = false, _ready = false;
  @override
  late final String account;
  @override
  bool get authenticated => _ready && !_closed;
  @override
  bool get canRemember => false;

  static Future<WikiCardClient> connect(
    String token, {
    HttpClient Function()? createClient,
  }) async {
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(token)) {
      throw const CardFailure('school_login_required', '请先完成学校登录。');
    }
    final api = WikiCardClient._(
      token,
      (createClient ?? HttpClient.new)()
        ..connectionTimeout = const Duration(seconds: 12),
    );
    try {
      final status = await api._request('status');
      if (!validCardIdentity(status['studentId']) ||
          status['apiVersion'] != 1 ||
          !const {'ready', 'password_required'}.contains(status['state']))
        invalidCardData();
      api.account = status['studentId'];
      api._ready = status['state'] == 'ready';
      return api;
    } catch (_) {
      api.close();
      rethrow;
    }
  }

  @override
  Future<bool> restore() async => authenticated;

  @override
  Future<void> login(String input, {bool remember = false}) async {
    final password = cardLoginPassword(input);
    final data = await _request('login', {'password': password});
    if (data['studentId'] != account) {
      _ready = false;
      throw const CardFailure('identity_mismatch', '一卡通返回的身份与当前学校账号不一致。');
    }
    if (data['apiVersion'] != 1 || data['state'] != 'ready') invalidCardData();
    _ready = true;
  }

  @override
  Future<void> logout() async {
    final result = await _request('logout');
    if (result['state'] != 'idle') invalidCardData();
    close();
  }

  @override
  void close() {
    _closed = true;
    _ready = false;
    _http.close(force: true);
  }

  static const _cancelled = CardFailure('cancelled', '本次查询已取消。');
  static const _disabled = CardFailure('disabled', '网页登录的一卡通服务尚未开通，请使用本机学校登录。');
  Future<CardJson> _request(String action, [CardJson fields = const {}]) async {
    if (_closed) throw _cancelled;
    if (_busy) throw const CardFailure('busy', '请等当前查询完成。');
    if (!_ready && !const {'status', 'login', 'logout'}.contains(action)) {
      throw const CardFailure('card_login_required', '请重新输入一卡通密码。');
    }
    _busy = true;
    try {
      final data = await _send({'action': action, ...fields})
          .timeout(const Duration(seconds: 90));
      if (_closed) throw _cancelled;
      return data;
    } on CardFailure catch (e) {
      if (_closed) throw _cancelled;
      if (const {
        'school_login_required',
        'card_login_required',
        'identity_mismatch',
        'identity_unavailable',
        'credentials_rejected',
      }.contains(e.code))
        _ready = false;
      rethrow;
    } on TimeoutException {
      _pending?.abort();
      throw const CardFailure('school_timeout', '一卡通请求超时，请稍后重试。');
    } on IOException {
      if (_closed) throw _cancelled;
      throw const CardFailure('school_unavailable', '暂时无法连接一卡通服务。');
    } on FormatException {
      invalidCardData();
    } finally {
      _pending = null;
      _busy = false;
    }
  }

  Future<CardJson> _send(CardJson body) async {
    final req = await _http.postUrl(campusCardEndpoint);
    if (_closed) {
      req.abort();
      throw _cancelled;
    }
    _pending = req;
    req.followRedirects = false;
    req.headers.contentType = ContentType.json;
    req.headers.set('Origin', wikiAcademicOrigin);
    req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $_bearer');
    final payload = utf8.encode(jsonEncode(body));
    req.contentLength = payload.length;
    req.add(payload);
    final res = await req.close();
    if (res.headers.value('X-Campus-Card-API-Version') != '1' ||
        res.headers.contentType?.mimeType != 'application/json') {
      await res.listen((_) {}).cancel();
      if (res.statusCode == 429) throw _error('rate_limited', null);
      if (res.statusCode >= 500) throw _error('school_unavailable', null);
      throw _disabled;
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in res) {
      if (bytes.length + chunk.length > 1024 * 1024) invalidCardData();
      bytes.add(chunk);
    }
    final data = cardMap(jsonDecode(utf8.decode(bytes.takeBytes())));
    if (res.statusCode != 200 || data['state'] == 'error') {
      final code = data['code'];
      final wait =
          data['retryAfterSeconds'] ??
          res.headers.value(HttpHeaders.retryAfterHeader);
      throw _error(
        res.statusCode == 429
            ? 'rate_limited'
            : code is String
            ? code
            : 'school_unavailable',
        int.tryParse('$wait'),
      );
    }
    return data;
  }

  // Only known messages are shown. Never echo a response body or a request exception.
  CardFailure _error(
    String code,
    int? wait,
  ) => CardFailure(code, switch (code) {
    'disabled' || 'forbidden_origin' || 'forbidden_host' => _disabled.message,
    'school_login_required' => '学校登录已过期，请重新登录学校账号。',
    'identity_unavailable' || 'identity_mismatch' => '无法确认当前学号，请重新登录学校账号。',
    'credentials_rejected' => '一卡通密码被拒绝或账号受限，请核对后更新密码。',
    'card_login_required' => '一卡通会话已过期，请重新输入一卡通密码。',
    'login_rejected' || 'invalid_password' => '登录未通过，请核对一卡通密码。',
    'captcha_rejected' || 'captcha_unrecognized' => '学校验证未通过，请稍后重试。',
    'rate_limited' =>
      wait != null && wait > 0 && wait <= 86400
          ? '请求过于频繁，请在 $wait 秒后重试。'
          : '请求过于频繁，请稍后重试。',
    'busy' => '学校账号正在进行其他操作，请稍后重试。',
    'room_missing' => '请选择电表。',
    'electricity_disabled' => '学校暂未开放电量查询。',
    'reading_missing' => '学校未返回电表读数。',
    'location_changed' || 'room_mismatch' || 'invalid_path' => '房间信息已变化，请重新选房。',
    'invalid_summary_filter' => '一次最多统计 12 个月。',
    'invalid_transaction_filter' || 'invalid_notice_filter' => '请重新选择查询条件。',
    'school_timeout' => '学校响应超时，请稍后再试。',
    _ => '一卡通服务暂时不可用，请稍后重试。',
  });

  @override
  Future<CardProfile> profile() async {
    final result = await _request('profile');
    final profile = cardMap(result['profile']);
    if (profile['idSerial'] != null && profile['idSerial'] != account) {
      _ready = false;
      throw _error('identity_mismatch', null);
    }
    if (result['unit'] != '元' || result['accounts'] is! List) invalidCardData();
    return CardProfile.parse({
      'user': {
        ...profile,
        'balance': result['balance'],
        'accTypes': [
          for (final item in result['accounts'])
            {
              'typeName': cardMap(item)['name'],
              'balance': cardMap(item)['balance'],
            },
        ],
      },
    }, account);
  }

  List<CardTradeType> _types = const [], _noticeTypes = const [];
  CardTradeConfig? _config;
  List<CardTradeType> _parseTypes(Object? raw) {
    if (raw is! List) invalidCardData();
    return CardTradeType.parse([
      for (final item in raw)
        {'type': cardMap(item)['id'], 'name': cardMap(item)['name']},
    ]);
  }

  @override
  Future<List<CardTradeType>> tradeTypes() async =>
      _types = _parseTypes((await _request('trade-types'))['types']);

  @override
  Future<CardTradeConfig> tradeConfig() async {
    final result = await _request('accounts');
    if (result['accounts'] is! List) invalidCardData();
    final wallets = <CardWallet>[];
    final ids = <String>{};
    for (final item in result['accounts']) {
      final row = cardMap(item), id = cardId(row['id']);
      if (!ids.add(id)) invalidCardData();
      wallets.add(
        CardWallet(
          id,
          cardLabel(row['name']) ?? invalidCardData(),
          cardDecimal(row['balance']),
        ),
      );
    }
    return _config = CardTradeConfig(wallets, _parseTypes(result['types']));
  }

  @override
  Future<CardTransactionPage> transactions({
    required CardTradeType type,
    required DateTime from,
    required DateTime to,
    int pageNo = 0,
    int pageSize = 10,
    CardWallet? wallet,
  }) async {
    checkTradeDates(from, to, pageNo);
    if (!const [10, 20, 50].contains(pageSize) ||
        (wallet == null
            ? !_types.contains(type)
            : _config?.wallets.contains(wallet) != true ||
                  _config?.types.contains(type) != true)) {
      throw _error('invalid_transaction_filter', null);
    }
    final result = await _request(
      wallet == null ? 'transactions' : 'account-transactions',
      {
        'fromDate': cardDate(from),
        'toDate': cardDate(to),
        'tradeType': type.id.toString(),
        if (wallet != null) 'accType': wallet.id.toString(),
        'pageNo': pageNo,
        'pageSize': pageSize,
      },
    );
    if (result['pageNo'] != pageNo || result['pageSize'] != pageSize)
      invalidCardData();
    return CardTransactionPage.parse(
      result,
      pageNo,
      pageSize,
      ledger: wallet != null,
      viaWiki: true,
    );
  }

  @override
  Future<List<CardSpendGroup>> spending({
    required DateTime from,
    required DateTime to,
  }) async {
    checkSummaryDates(from, to);
    final result = await _request('consume-summary', {
      'startMonth': cardDate(from).substring(0, 7),
      'endMonth': cardDate(to).substring(0, 7),
    });
    final rows = result['list'];
    if (rows is! List) invalidCardData();
    return rows.map((item) {
      final row = cardMap(item);
      if (row['unit'] != '元') invalidCardData();
      return CardSpendGroup(
        cardLabel(row['name']) ?? '未分类',
        row['count'] == null ? null : cardCount(row['count']),
        cardDecimal(row['amount']),
      );
    }).toList();
  }

  @override
  Future<CardBills> bills(
    DateTime from,
    DateTime to,
    CardBillType type,
    int page,
  ) async {
    checkTradeDates(from, to, page);
    return CardBills.parse(
      await _request('bill-transactions', {
        'fromDate': cardDate(from),
        'toDate': cardDate(to),
        'tradeType': type.id,
        'pageNo': page,
        'pageSize': 20,
      }),
      page,
      viaWiki: true,
    );
  }

  @override
  Future<CardReading?> currentReading() async {
    try {
      return CardReading.fromApi(await _request('current'));
    } on CardFailure catch (e) {
      if (e.code == 'room_missing') return null;
      rethrow;
    }
  }

  @override
  Future<List<CardLocation>> locations(CardLocation parent) async {
    if (parent.end) throw _error('invalid_path', null);
    final data = await _request('locations', {'path': parent.steps});
    return CardLocation.choices(parent, {
      'locationType': data['type'],
      'nextLocationType': data['next'],
      'end': data['end'],
      'locationList': data['items'],
    });
  }

  @override
  Future<CardReading> reading(CardLocation room) async {
    if (!room.end || room.steps.isEmpty) throw _error('invalid_path', null);
    return CardReading.fromApi(await _request('reading', {'path': room.steps}));
  }

  @override
  Future<List<CardTradeType>> noticeTypes() async =>
      _noticeTypes = readNoticeTypes((await _request('notice-types'))['types']);

  @override
  Future<CardNotices> notices(CardTradeType? type, int page) async {
    if (page < 0 ||
        page > 1000 ||
        type != null && !_noticeTypes.contains(type)) {
      throw _error('invalid_notice_filter', null);
    }
    return CardNotices.parse(
      await _request('notices', {
        'typeId': type?.id.toString() ?? '',
        'pageNo': page,
        'pageSize': 10,
      }),
      page,
    );
  }

  @override
  Future<CardNotice> notice(String id) async => CardNotice.parse(
    (await _request('notice-detail', {'id': cardId(id)}))['notice'],
    expectedId: id,
    viaWiki: true,
  );

  @override
  Future<Map<String, String>> information(CardInfo kind) async {
    switch (kind) {
      case CardInfo.water:
        return waterDetails(await _request('water-capabilities'));
      case CardInfo.limits:
        final data = await _request('payment-settings');
        final limits = cardMap(data['limits']);
        if (limits['unit'] != '元') invalidCardData();
        return limitDetails(limits);
      case CardInfo.lost:
        final data = await _request('lost-card');
        if (data['found'] == false && data['record'] == null) return const {};
        if (data['found'] != true) invalidCardData();
        return lostDetails(cardMap(data['record']));
    }
  }
}
