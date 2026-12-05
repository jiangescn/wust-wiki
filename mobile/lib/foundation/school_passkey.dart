import 'dart:convert' hide json;
import 'school_security.dart';
import 'school_key_reminder_time.dart';
import 'package:html/parser.dart' as html;
import 'platform.dart';
import 'transport.dart';
import 'auth_response.dart';

final schoolKeyLogin = Uri.https('auth.wust.edu.cn', '/authserver/login');

// Necessary Dart adaptation of WUSTFoundation's AuthServerPasskeyService and
// AuthServerPasskeyRegistration, revision 9d5451f7, AGPL-3.0.
class SchoolPasskey {
  SchoolPasskey(this.platform, this.account);
  final FoundationPlatform platform;
  final String account;
  String get storage => 'school-key:$account';
  String get pendingStorage => 'school-key-pending:$account';

  Future<Map<String, dynamic>?> binding() async {
    final encoded = await platform.load(storage);
    if (encoded == null) return null;
    final data = jsonDecode(encoded);
    if (data is! Map<String, dynamic> ||
        !['userId', 'deviceId', 'credentialId', 'label'].every(
          (key) => data[key] is String && (data[key] as String).isNotEmpty,
        )) {
      throw const FoundationException('passkey_invalid', '本机密钥信息损坏，请重新登记');
    }
    return data;
  }

  Future<Map<String, dynamic>> status() async {
    final saved = await binding();
    final exists =
        saved != null &&
        (await platform.invoke('passkeyExists', {
              'account': account,
              'credentialId': saved['credentialId'],
            }))['exists'] ==
            true;
    return {
      'registered': exists,
      'enabled': exists && saved['enabled'] == true,
      'pending': await platform.load(pendingStorage) != null,
      if (saved != null) 'label': saved['label'],
      'account': account,
    };
  }

  Future<void> setEnabled(bool enabled) async {
    final saved = await binding();
    if (saved == null)
      throw const FoundationException('passkey_missing', '请先登记本机密钥');
    await platform.save(storage, jsonEncode({...saved, 'enabled': enabled}));
  }

  Future<SchoolResponse> login(
    SchoolTransport http,
    Map<String, dynamic> saved,
  ) async {
    final login = schoolKeyLogin.replace(
      queryParameters: {'service': schoolServices['academic']!},
    );
    final headers = {'User-Agent': schoolKeyAgent};
    final page = await http.send(
      login,
      headers: headers,
      followRedirects: false,
    );
    if (page.status >= 300 && page.status < 400) return page;
    final form = html.parse(page.text).querySelector('#fidoLoginDiv form');
    final action = login.resolve(form?.attributes['action'] ?? '');
    if (page.status != 200 ||
        form == null ||
        action.origin != login.origin ||
        action.path != login.path ||
        form.attributes['method']?.toLowerCase() != 'post') {
      throw const FoundationException('passkey_unavailable', '学校暂未提供密钥登录');
    }
    final fields = <String, String>{
      for (final input in form.querySelectorAll('input[type=hidden][name]'))
        input.attributes['name']!: input.attributes['value'] ?? '',
    };
    if (fields['cllt'] != 'fidoLogin' ||
        fields['_eventId'] != 'submit' ||
        (fields['execution'] ?? '').isEmpty) {
      throw const FoundationException('passkey_unavailable', '学校密钥登录表单发生变化');
    }
    final start = await http.send(
      Uri.https('auth.wust.edu.cn', '/authserver/startAssertion'),
      method: 'POST',
      jsonBody: {'userId': saved['userId'], 'id': saved['deviceId']},
      headers: {
        ...headers,
        'Referer': login.toString(),
        'X-Requested-With': 'XMLHttpRequest',
      },
      followRedirects: false,
    );
    if (start.status >= 500) {
      throw const FoundationException(
        'passkey_service_unavailable',
        '学校密钥服务暂不可用，请稍后重试',
      );
    }
    if (start.status != 200) {
      throw const FoundationException('passkey_unavailable', '学校密钥服务暂不可用');
    }
    final root = start.json;
    final result = root is Map ? root['result'] : null;
    final request = result is Map ? result['request'] : null;
    if (request is! Map ||
        request['publicKeyCredentialRequestOptions'] is! Map ||
        request['requestId'] is! String) {
      throw const FoundationException(
        'passkey_rejected',
        '学校未接受本机密钥，请使用账号密码登录',
      );
    }
    final signed = await platform.invoke('passkeySign', {
      'account': account,
      'credentialId': saved['credentialId'],
      'options': request['publicKeyCredentialRequestOptions'],
    });
    fields['username'] = saved['userId'];
    fields['responseJson'] = jsonEncode({
      'requestId': request['requestId'],
      'credential': signed['credential'],
      'sessionToken': request['sessionToken'],
    });
    return http.send(
      login,
      method: 'POST',
      form: fields,
      headers: {
        ...headers,
        'Referer': login.toString(),
        'Origin': login.origin,
      },
      followRedirects: false,
    );
  }
}

class SchoolKeyEnrollment extends SchoolSecurityEnrollment {
  SchoolKeyEnrollment(this.key, SchoolTransport http, void Function() check)
    : super(
        http,
        check,
        onSmsSent: SchoolKeyReminderTime(key.platform, key.account).smsSent,
      );
  final SchoolPasskey key;
  bool uncertain = false;

  Future<Map<String, dynamic>> run(String operation) async {
    if (uncertain) {
      throw const FoundationException('passkey_uncertain', '登记结果待确认，请查看学校设备记录');
    }
    if (goal != null && goal != operation) {
      throw const FoundationException('operation_in_progress', '请先完成当前密钥操作');
    }
    goal = operation;
    await prepare();
    if (operation == 'recover') return _recover();
    if (operation == 'register' && (await key.status())['registered'] == true) {
      return {'state': 'registered', ...await key.status()};
    }
    if (!await verifyIdentity()) return prompt!;
    if (operation == 'remove') return _remove();
    if (await key.platform.load(key.pendingStorage) != null) {
      throw const FoundationException(
        'passkey_uncertain',
        '已有待确认的登记，请先查看学校设备记录',
      );
    }
    final start = (await json('/accountSecurity/startRegister'))['datas'];
    final request = start is Map ? start['request'] : null;
    if (request is! Map ||
        request['requestId'] is! String ||
        request['publicKeyCredentialCreationOptions'] is! Map) {
      throw const FoundationException('passkey_response', '学校密钥登记参数无效');
    }
    final created = await key.platform.invoke('passkeyCreate', {
      'account': key.account,
      'options': request['publicKeyCredentialCreationOptions'],
    });
    final credential = created['credential'] as Map;
    final label = 'Wiki ${credential['id'].toString().substring(0, 8)}';
    final candidate = {'credentialId': credential['id'], 'label': label};
    var submitted = false;
    try {
      await key.platform.save(key.pendingStorage, jsonEncode(candidate));
      check();
      submitted = true;
      final finish = await json(
        '/accountSecurity/finishRegister',
        fields: {
          'deviceName': label,
          'anonbiometricsd': null,
          'response': jsonEncode({
            'requestId': request['requestId'],
            'sessionToken': request['sessionToken'],
            'credential': credential,
          }),
        },
        requireSuccess: false,
      );
      if (finish['code'].toString() != '0') {
        submitted = false;
        throw FoundationException(
          'passkey_rejected',
          '学校未接受密钥登记，请重新验证',
          details: {
            'schoolCode': finish['code'].toString(),
            'schoolReason': RegExp(r'[\u4e00-\u9fff，。；：、]')
                .allMatches(finish['message']?.toString() ?? '')
                .map((m) => m.group(0)!)
                .join(),
          },
        );
      }
      final data = finish['datas'];
      if (data is! Map ||
          data['result'] is! String ||
          data['anonbiometricsd'] is! String ||
          (data['result'] as String).isEmpty ||
          (data['anonbiometricsd'] as String).isEmpty) {
        throw const FoundationException('passkey_response', '学校登记结果不完整');
      }
      await key.platform.save(
        key.storage,
        jsonEncode({
          ...candidate,
          'userId': data['result'],
          'deviceId': data['anonbiometricsd'],
          'enabled': true,
        }),
      );
      await key.platform.save('school-key-account', key.account);
      await key.platform.clear(key.pendingStorage);
      return {'state': 'registered', ...await key.status()};
    } catch (error) {
      if (submitted) {
        uncertain = true;
        throw const FoundationException(
          'passkey_uncertain',
          '登记结果待确认，请查看学校设备记录',
        );
      }
      await key.platform.invoke('passkeyDelete', {
        'account': key.account,
        'credentialId': credential['id'],
      });
      await key.platform.clear(key.pendingStorage);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _remove() async {
    final saved = await key.binding();
    if (saved == null) return {'state': 'removed'};
    var complete = false;
    Map? target;
    for (var page = 1; page <= 20; page++) {
      final rows = (await json(
        '/accountSecurity/queryAllDevices',
        fields: {'pageNumber': page, 'pageSize': 10},
      ))['datas'];
      if (rows is! List)
        throw const FoundationException('passkey_response', '学校设备列表发生变化');
      final matches = rows
          .whereType<Map>()
          .where((row) => row['id'] == saved['deviceId'])
          .toList();
      if (matches.length > 1)
        throw const FoundationException('passkey_response', '学校设备记录重复');
      if (matches.length == 1) {
        target = matches.single;
        complete = true;
        break;
      }
      if (rows.length < 10) {
        complete = true;
        break;
      }
    }
    if (!complete)
      throw const FoundationException('passkey_response', '学校设备列表暂未读取完整');
    if (target != null) {
      if (target['userId'] is! String)
        throw const FoundationException('passkey_response', '学校设备记录不完整');
      await json(
        '/accountSecurity/deleteDevice',
        fields: {'id': saved['deviceId'], 'response': target['userId']},
      );
    }
    await key.platform.invoke('passkeyDelete', {
      'account': key.account,
      'credentialId': saved['credentialId'],
    });
    await key.platform.clear(key.storage);
    if (await key.platform.load('school-key-account') == key.account)
      await key.platform.clear('school-key-account');
    return {'state': 'removed'};
  }

  Future<Map<String, dynamic>> _recover() async {
    final encoded = await key.platform.load(key.pendingStorage);
    if (encoded == null) return {'state': 'ready', ...await key.status()};
    final candidate = jsonDecode(encoded) as Map<String, dynamic>;
    for (var page = 1; page <= 20; page++) {
      final rows = (await json(
        '/accountSecurity/queryAllDevices',
        fields: {'pageNumber': page, 'pageSize': 10},
      ))['datas'];
      if (rows is! List)
        throw const FoundationException('passkey_response', '学校设备列表发生变化');
      final matches = rows
          .whereType<Map>()
          .where((row) => row['deviceName'] == candidate['label'])
          .toList();
      if (matches.length > 1)
        throw const FoundationException('passkey_uncertain', '请在学校个人中心核对同名设备');
      if (matches.length == 1) {
        final row = matches.single;
        if (row['id'] is! String || row['userId'] is! String)
          throw const FoundationException('passkey_response', '学校设备记录不完整');
        await key.platform.save(
          key.storage,
          jsonEncode({
            ...candidate,
            'userId': row['userId'],
            'deviceId': row['id'],
            'enabled': true,
          }),
        );
        await key.platform.save('school-key-account', key.account);
        await key.platform.clear(key.pendingStorage);
        return {'state': 'registered', ...await key.status()};
      }
      if (rows.length < 10) {
        await key.platform.invoke('passkeyDelete', {
          'account': key.account,
          'credentialId': candidate['credentialId'],
        });
        await key.platform.clear(key.pendingStorage);
        return {'state': 'ready', ...await key.status()};
      }
    }
    throw const FoundationException('passkey_uncertain', '学校设备记录较多，请在个人中心核对');
  }
}
