import '../../laundry_sort.dart';
import '../platform.dart';
import '../transport.dart';
import 'data.dart';
import 'laundry_parser.dart';
import 'response.dart';

class LaundryService {
  LaundryService(this.http, this.platform);

  final SchoolTransport http;
  final FoundationPlatform platform;

  final _orderSnapshots = <String, Map<String, dynamic>>{};
  final _pendingOrders = <String, Future<Map<String, dynamic>>>{};
  String? _snapshotOwner;

  static const _laundryOrigin = 'https://userapi.qiekj.com';
  static const _laundrySafari =
      'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/27.2 Safari/605.1.15';
  static const _laundryIOS =
      'QEUser/1.28.2 (com.qiekj.QEUser; build:2; iOS 16.5.0) Alamofire/5.6.4';

  Future<(Object?, DateTime, DateTime)> _laundryRequest(
    String path,
    Map<String, String> fields, {
    String method = 'POST',
    bool ios = false,
    bool authenticated = false,
  }) async {
    final ordered = {
      for (final key in (fields.keys.toList()..sort())) key: fields[key]!,
    };
    final uri = Uri.parse('$_laundryOrigin/$path')
        .replace(queryParameters: method == 'GET' ? ordered : null);
    final response = await http.send(
      uri,
      method: method,
      form: method == 'GET' ? null : ordered,
      headers: {
        'Content-Type': 'application/x-www-form-urlencoded',
        'Cookie': '',
        'User-Agent': ios ? _laundryIOS : _laundrySafari,
        if (ios) ...{'channel': 'ios_app', 'Version': '1.28.2'},
      },
      followRedirects: false,
    );
    final observed = DateTime.now().toUtc();
    if (response.uri != uri) campusFail('unexpected_redirect', '胖乖响应地址与请求不一致。');
    if (response.status != 200)
      throw FoundationException(
        'unexpected_status_code',
        '胖乖请求失败（HTTP ${response.status}）。',
        status: response.status,
      );
    return (
      laundryPayload(response.json, authenticated: authenticated),
      observed,
      laundryServerDate(response.headers['date'], observed),
    );
  }

  static void _phone(String phone) {
    if (!RegExp(r'^1[0-9]{10}$').hasMatch(phone))
      campusFail('invalid_phone_number', '手机号须为 1 开头的 11 位数字。');
  }

  static List<Map<String, dynamic>> _loginControls(
    Map<String, dynamic> options,
  ) => [
    textControl('phone', '胖乖手机号', options['phone']),
    textControl('smsCode', '短信验证码', ''),
  ];

  Future<Map<String, dynamic>> home(Map<String, dynamic> options) async {
    final hasSavedLogin = await platform.load('laundry') != null;
    return {
      'title': '胖乖登录',
      'rows': <Map<String, dynamic>>[],
      'controls': _loginControls(options),
      'actions': [
        campusAction('附近门店', 'laundry-shops'),
        campusAction('发送登录短信', 'laundry-sms', {'action': 'send'}),
        campusAction('使用验证码登录', 'laundry-login', {'action': 'login'}),
        if (hasSavedLogin) ...[
          campusAction('验证已保存登录', 'laundry-login', {'action': 'restore'}),
          campusAction('运行中洗衣订单', 'laundry-orders', {'running': true}),
          campusAction('全部订单', 'laundry-orders'),
          campusAction('清除胖乖本地登录', 'laundry-login', {'action': 'clear'}),
        ],
      ],
    };
  }

  Future<Map<String, dynamic>> sms(Map<String, dynamic> options) async {
    if (stringOption(options, 'action') != 'send')
      return {
        'title': '胖乖短信登录',
        'rows': <Map<String, dynamic>>[],
        'controls': _loginControls(options),
        'actions': [
          campusAction('发送登录短信', 'laundry-sms', {'action': 'send'}),
        ],
      };
    final phone = stringOption(options, 'phone');
    _phone(phone);
    final preflight = (await _laundryRequest('common/isNeedCaptcha', {
      'phone': phone,
    }, ios: true)).$1;
    if (preflight is! bool) campusFail('invalid_response', '胖乖人机验证预检响应无效。');
    if (preflight) campusFail('captcha_required', '胖乖要求在官方登录页完成人机验证，短信申请已停止。');
    await _laundryRequest('common/sms/sendCode', {
      'phone': phone,
      'template': 'reg',
    }, ios: true);
    return {
      'title': '胖乖短信登录',
      'message': '验证码已发送',
      'rows': <Map<String, dynamic>>[],
      'controls': _loginControls(options),
      'actions': [
        campusAction('使用验证码登录', 'laundry-login', {'action': 'login'}),
      ],
    };
  }

  Future<CampusLaundryCredential> _savedLaundry() async {
    final value = await platform.load('laundry');
    if (value == null)
      throw FoundationException(
        'laundry_login_required',
        '没有已保存的胖乖登录，请先使用短信验证码登录。',
      );
    final result = CampusLaundryCredential.decode(value);
    if (_snapshotOwner != result.token) {
      _orderSnapshots.clear();
      _pendingOrders.clear();
      _snapshotOwner = result.token;
    }
    return result;
  }

  Future<CampusLaundryCredential> _validateLaundry(
    String token, {
    CampusLaundryCredential? saved,
  }) async {
    if (token.isEmpty) campusFail('laundry_login_required', '胖乖凭据为空，请重新登录。');
    final payload = campusMap(
      (await _laundryRequest(
        'user/info',
        {'token': token},
        ios: true,
        authenticated: true,
      )).$1,
    );
    final id = campusID(payload['id']);
    if (saved != null && saved.userID != id)
      campusFail('account_mismatch', '胖乖返回的账号与保存的凭据不一致。');
    final now = DateTime.now().toUtc();
    return CampusLaundryCredential(
      id,
      token,
      saved?.firstVerifiedAt ?? now,
      now,
    );
  }

  Future<Map<String, dynamic>> login(Map<String, dynamic> options) async {
    final action = stringOption(options, 'action');
    if (action == 'clear') {
      await platform.clear('laundry');
      _orderSnapshots.clear();
      _pendingOrders.clear();
      _snapshotOwner = null;
      return {
        'title': '胖乖生活',
        'message': '已退出胖乖账号',
        'rows': <Map<String, dynamic>>[],
      };
    }
    CampusLaundryCredential result;
    if (action == 'restore') {
      final saved = await _savedLaundry();
      result = await _validateLaundry(saved.token, saved: saved);
    } else if (action == 'login') {
      final phone = stringOption(options, 'phone'),
          code = stringOption(options, 'smsCode');
      _phone(phone);
      if (!RegExp(r'^[0-9]+$').hasMatch(code))
        campusFail('invalid_sms_code', '短信验证码须为非空数字。');
      final payload = campusMap(
        (await _laundryRequest('user/reg', {
          'channel': 'ios_app',
          'phone': phone,
          'verify': code,
        }, ios: true)).$1,
      );
      if (payload['token'] is! String || (payload['token'] as String).isEmpty)
        campusFail('invalid_response', '胖乖登录未返回凭据。');
      result = await _validateLaundry(payload['token'] as String);
    } else if (action == 'web-token') {
      final origin = serviceUri(stringOption(options, 'origin'));
      if (!sameOrigin(origin, Uri.parse('https://h5.qiekj.com')))
        campusFail('unexpected_web_origin', '请在胖乖官方网页登录。');
      result = await _validateLaundry(stringOption(options, 'token'));
    } else {
      return home(options);
    }
    await platform.save('laundry', result.encode());
    _orderSnapshots.clear();
    _pendingOrders.clear();
    _snapshotOwner = result.token;
    return {
      'title': '胖乖登录',
      'rows': <Map<String, dynamic>>[],
      'actions': [
        campusAction('运行中洗衣订单', 'laundry-orders', {'running': true}),
        campusAction('全部订单', 'laundry-orders'),
      ],
    };
  }

  Future<Map<String, dynamic>> shops(Map<String, dynamic> options) async {
    final page = pageOption(options);
    final latitude = double.tryParse('${options['latitude'] ?? 30.439405}'),
        longitude = double.tryParse('${options['longitude'] ?? 114.268024}');
    if (latitude == null ||
        longitude == null ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180)
      campusFail('invalid_query', '附近门店坐标无效。');
    final payload = campusMap(
      (await _laundryRequest('shop/nearby/list', {
        'latitude': '$latitude',
        'longitude': '$longitude',
        'type': '7',
        'page': '$page',
        'pageSize': '10',
      })).$1,
    );
    final total = campusInt(payload['total']),
        shops = campusRecords(payload['items']);
    if (total < 0) campusFail('invalid_response', '胖乖门店总数无效。');
    for (final shop in shops) {
      if (shop['id'] is! String || shop['name'] is! String)
        campusFail('invalid_response', '胖乖门店结构无效。');
      for (final key in ['distance', 'machineCount', 'freeMachine']) {
        if (shop[key] != null && shop[key] is! int)
          campusFail('invalid_response', '胖乖门店数量无效。');
      }
    }
    return {
      'title': '附近洗衣门店',
      'shops': shops,
      if (latitude == 30.439405 && longitude == 114.268024)
        'shopQueryArea': '黄家湖校区附近',
      'message': '共 $total 家门店，本页 ${shops.length} 家。',
      'rows': [
        for (final shop in shops)
          campusRow(
            shop['name'] as String,
            {
              '门店 ID': shop['id'],
              '距离': shop['distance'],
              '设备总数': shop['machineCount'],
              '空闲设备': shop['freeMachine'],
            },
            resource: 'laundry-devices',
            options: {
              'shopId': shop['id'],
              'shopName': shop['name'],
              'machineCount': shop['machineCount'],
            },
          ),
      ],
      'controls': [
        textControl('latitude', '纬度（默认黄家湖校区）', latitude),
        textControl('longitude', '经度', longitude),
        textControl('page', '页码', page),
      ],
      'actions': [
        campusAction('查询', 'laundry-shops'),
        if (page > 1)
          campusAction('上一页', 'laundry-shops', {...options, 'page': page - 1}),
        if (shops.isNotEmpty && page * 10 < total)
          campusAction('下一页', 'laundry-shops', {...options, 'page': page + 1}),
      ],
    };
  }

  Future<Map<String, dynamic>> devices(Map<String, dynamic> options) async {
    final id = stringOption(options, 'shopId');
    if (id.isEmpty) campusFail('invalid_query', '门店 ID 不能为空。');
    final devices = <Map<String, dynamic>>[], seen = <String>{};
    var page = 1;
    while (true) {
      final data = campusMap(
        (await _laundryRequest('machineModel/near/machines', {
          'shopId': id,
          'machineTypeId': laundryWasherType,
          'goodsPage': '$page',
          'pageSize': '100',
        })).$1,
      );
      final items = campusRecords(data['items']),
          next = campusInt(data['goodsPage']);
      var added = 0;
      for (final item in items) {
        if (item['id'] is! String || item['name'] is! String)
          campusFail('invalid_response', '胖乖设备结构无效。');
        if (seen.add(item['id'] as String)) {
          devices.add(item);
          added++;
        }
      }
      if (added == 0 || next <= page) break;
      page = next;
    }
    devices.sort(compareLaundryWashers);
    final all =
        options['machineCount'] != null &&
        campusInt(options['machineCount']) == devices.length;
    return {
      'title': stringOption(options, 'shopName', '门店空闲洗衣机'),
      'message': all ? '全部设备均为空闲，以下名单覆盖全部设备。' : '本次仅返回空闲设备明细，不能据此认定全部设备名单。',
      'rows': [
        for (final device in devices)
          campusRow(device['name'] as String, {
            '设备 ID': device['id'],
            '状态': '空闲',
          }),
      ],
      'availableDevices': devices,
      'allDevices': all ? devices : null,
      'actions': [campusAction('刷新设备', 'laundry-devices', options)],
    };
  }

  Future<Map<String, dynamic>> _orderPage(
    CampusLaundryCredential account,
    int page,
  ) async {
    final payload = campusMap(
      (await _laundryRequest(
        'order/list',
        {'page': '$page', 'pageSize': '10', 'token': account.token},
        method: 'GET',
        authenticated: true,
      )).$1,
    );
    if (_snapshotOwner != account.token)
      throw FoundationException('account_changed', '胖乖账号已变化，请重新查询。');
    final total = campusInt(payload['total']);
    if (total < 0) campusFail('invalid_response', '胖乖订单总数无效。');
    final items = campusRecords(payload['items'])
        .map(parseLaundryOrder)
        .toList();
    return {
      'items': items,
      'total': total,
      'nextPage': items.isNotEmpty && page * 10 < total ? page + 1 : null,
    };
  }

  Future<Map<String, dynamic>> _snapshot(
    String id,
    CampusLaundryCredential account, {
    bool refresh = false,
  }) async {
    final now = DateTime.now().toUtc(), cached = _orderSnapshots[id];
    if (!refresh && cached != null && laundrySnapshotIsFresh(cached, now))
      return cached;
    final pending = _pendingOrders[id];
    if (pending != null) return pending;
    Future<Map<String, dynamic>> fetch() async {
      final response = await _laundryRequest('order/detail', {
        'orderId': id,
        'token': account.token,
      }, authenticated: true);
      final result = laundrySnapshot(
        response.$1,
        observedAt: response.$2,
        serverDate: response.$3,
      );
      if (campusMap(result['order'])['id'] != id)
        campusFail('invalid_response', '胖乖返回的订单与请求不一致。');
      if (_snapshotOwner != account.token)
        throw FoundationException('account_changed', '胖乖账号已变化，请重新查询。');
      _orderSnapshots[id] = result;
      return result;
    }

    final operation = fetch();
    _pendingOrders[id] = operation;
    try {
      return await operation;
    } finally {
      if (identical(_pendingOrders[id], operation)) _pendingOrders.remove(id);
    }
  }

  Map<String, dynamic> _orderRow(
    Map<String, dynamic> order, {
    Map<String, dynamic>? snapshot,
  }) {
    final seconds = snapshot == null
        ? null
        : laundryRemaining(snapshot, DateTime.now().toUtc());
    final name = stringOption(order, 'machineName').trim();
    final shop = stringOption(order, 'shopName').trim();
    final program = stringOption(order, 'machineFunctionName').trim();
    final created = _orderTime(order['createTime']);
    final completed = _orderTime(order['completeTime']);
    final status = order['orderStatus'];
    return campusRow(
      name.isEmpty ? '洗衣订单' : name,
      {
        '状态': switch (status) {
          2 => '进行中',
          3 => '已完成',
          _ => '状态待确认',
        },
        if (shop.isNotEmpty) '门店': shop,
        if (program.isNotEmpty) '程序': program,
        if (created != null) '下单时间': created,
        if (completed != null && status == 3) '完成时间': completed,
        if (completed != null && status == 2) '预计完成': completed,
        if (seconds != null && seconds > 0)
          '剩余时间': '${(seconds + 59) ~/ 60} 分钟',
      },
      resource: 'laundry-order',
      options: {'orderId': order['id']},
    );
  }

  String? _orderTime(Object? value) {
    if (value is! String ||
        !RegExp(r'^\d{4}-\d{2}-\d{2}[ T]\d{2}:\d{2}').hasMatch(value))
      return null;
    return value.substring(0, 16).replaceFirst('T', ' ');
  }

  Future<Map<String, dynamic>> orders(Map<String, dynamic> options) async {
    final account = await _savedLaundry();
    final running = options['running'] == true || options['running'] == 'true';
    final page = pageOption(options);
    if (running) {
      final seen = <String>{}, orders = <Map<String, dynamic>>[];
      int? current = 1;
      while (current != null) {
        final result = await _orderPage(account, current);
        var added = 0;
        for (final order in campusRecords(result['items'])) {
          if (seen.add(order['id'] as String)) {
            added++;
            if (isRunningWasher(order)) orders.add(order);
          }
        }
        current = added == 0 ? null : result['nextPage'] as int?;
      }
      final snapshots = <Map<String, dynamic>>[];
      for (final order in orders) {
        final snapshot = await _snapshot(
          order['id'] as String,
          account,
          refresh: true,
        );
        if (isRunningWasher(campusMap(snapshot['order'])))
          snapshots.add(snapshot);
      }
      return {
        'title': '运行中洗衣订单',
        'rows': [
          for (final snapshot in snapshots)
            _orderRow(campusMap(snapshot['order']), snapshot: snapshot),
        ],
        'snapshots': snapshots,
      };
    }
    final result = await _orderPage(account, page);
    return {
      'title': '胖乖订单',
      'rows': [
        for (final order in campusRecords(result['items'])) _orderRow(order),
      ],
      'actions': [
        if (page > 1) campusAction('上一页', 'laundry-orders', {'page': page - 1}),
        if (result['nextPage'] != null)
          campusAction('下一页', 'laundry-orders', {'page': result['nextPage']}),
      ],
    };
  }

  Future<Map<String, dynamic>> order(Map<String, dynamic> options) async {
    final id = stringOption(options, 'orderId');
    if (id.trim().isEmpty) campusFail('invalid_query', '订单 ID 不能为空。');
    final account = await _savedLaundry();
    final snapshot = await _snapshot(
      id,
      account,
      refresh: options['refresh'] == true,
    );
    return {
      'title': '洗衣订单详情',
      'rows': [_orderRow(campusMap(snapshot['order']), snapshot: snapshot)],
      'snapshot': snapshot,
    };
  }
}
