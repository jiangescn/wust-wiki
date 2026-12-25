import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:html/parser.dart' as html;

import 'platform.dart';
import 'auth_response.dart';
import 'auth_diagnostics.dart';
import 'school_otp.dart';
import 'school_passkey.dart';
import 'school_otp_enrollment.dart';
import 'school_key_reminder_time.dart';
import 'slider.dart';
import 'transport.dart';

typedef TransportFactory = SchoolTransport Function();

class SchoolAuthentication {
  SchoolAuthentication(
    this.platform, {
    TransportFactory? transportFactory,
    this.observer,
  }) : _factory = transportFactory ?? SchoolTransport.new;
  final FoundationPlatform platform;
  final TransportFactory _factory;
  final Future<void> Function(Map<String, dynamic>)? observer;
  void Function(Map<String, dynamic>)? progressObserver;
  final Set<SchoolTransport> _transports = {};
  final Map<String, SchoolTransport> _business = {};
  final Map<String, Future<SchoolTransport>> _businessLoads = {};
  SchoolTransport? _session, _identity;
  SchoolOtpSession? _pendingOtp;
  SchoolKeyEnrollment? _keyEnrollment;
  SchoolOtpEnrollment? _otpEnrollment;
  bool _otpOperation = false;
  int _otpGeneration = 0;
  bool _keyOperation = false;
  int _keyGeneration = 0;
  String? _username;
  bool _loaded = false,
      _valid = false,
      _identityValid = false,
      _loggingOut = false;
  int _version = 0;
  Future<SchoolTransport>? _operation, _identityOperation;
  Completer<void> _cancelled = Completer<void>();
  bool restoredWithPassword = false;
  String? get username => _username;
  bool get identityVerified => _identityValid;
  bool get academicVerified => _valid;
  static final _authURL = Uri.parse(
    'https://auth.wust.edu.cn/authserver/login',
  );
  Future<void> _observe(Map<String, dynamic> event) async {
    schoolAuthTrace('stage', {
      for (final key in ['stage', 'attempt', 'code', 'service', 'verified'])
        if (event.containsKey(key)) key: event[key],
    });
    progressObserver?.call(event);
    await observer?.call(event);
  }

  void _check(int version) {
    if (version != _version || _loggingOut)
      throw const FoundationException('cancelled', '操作已取消。');
  }

  SchoolTransport _make() {
    final http = _factory();
    _transports.add(http);
    return http;
  }

  void _discard(SchoolTransport http) {
    if (_transports.remove(http)) http.close();
  }

  Future<void> _pause(Duration duration, int version) async {
    _check(version);
    await Future.any([Future<void>.delayed(duration), _cancelled.future]);
    _check(version);
  }

  void cancel() {
    _version++;
    if (!_cancelled.isCompleted) _cancelled.complete();
    _cancelled = Completer<void>();
    for (final http in _transports) {
      http.close();
    }
    _transports.clear();
    _business.clear();
    _businessLoads.clear();
    _session = null;
    _identity = null;
    _pendingOtp = null;
    _keyEnrollment = null;
    _otpEnrollment = null;
    _otpGeneration++;
    _keyGeneration++;
    _valid = false;
    _identityValid = false;
  }

  Future<SchoolTransport> _share(Future<SchoolTransport> Function() body) {
    if (_loggingOut)
      return Future.error(
        const FoundationException('operation_in_progress', '正在退出登录。'),
      );
    if (_operation != null) return _operation!;
    late final Future<SchoolTransport> task;
    task = body().whenComplete(() {
      if (identical(_operation, task)) _operation = null;
    });
    return _operation = task;
  }

  Future<String> _account(int version) async {
    if (!_loaded) {
      _username = await platform.load('active-account');
      _check(version);
      _loaded = true;
    }
    if (_username == null || _username!.isEmpty)
      throw const FoundationException('login_required', '请先登录学校统一认证。');
    return _username!;
  }

  Future<SchoolTransport> login(String username, String password) {
    if (_operation != null ||
        _identityOperation != null ||
        _keyOperation ||
        _otpOperation)
      throw const FoundationException('operation_in_progress', '已有登录操作正在进行。');
    if (username.trim().isEmpty || password.isEmpty)
      throw const FoundationException('invalid_input', '请填写学号和密码。');
    cancel();
    _username = username.trim();
    _loaded = true;
    restoredWithPassword = false;
    final version = _version;
    late final Future<SchoolTransport> task;
    task =
        (() async {
          await platform.invoke('saveAccount', {
            'username': _username!,
            'password': password,
          });
          _check(version);
          for (final prefix in [
            'auth-blocked:',
            'union-session:',
            'dart-session:',
            'session:',
            'tgt:',
            for (final key in schoolServices.keys.where((k) => k != 'academic'))
              'business-session:$key:',
          ]) {
            await platform.clear('$prefix${_username!}');
            _check(version);
          }
          return _passwordLogin(password, version);
        })().whenComplete(() {
          if (identical(_identityOperation, task)) _identityOperation = null;
        });
    return _identityOperation = task;
  }

  bool get _hasLiveIdentity =>
      _identityValid &&
      _identity != null &&
      !_identity!.closed &&
      _identity!.cookies.header(_authURL).isNotEmpty;

  // A cold restore already verifies a ticket with the school. Only a warm
  // session needs another round trip for an explicit foreground check.
  Future<void> inspectIdentity() async {
    if (_hasLiveIdentity) {
      await serviceTicket(schoolServices['academic']!);
    } else {
      await ensureIdentity();
    }
  }

  Future<SchoolTransport> ensureIdentity() {
    if (_loggingOut)
      return Future.error(
        const FoundationException('operation_in_progress', '正在退出登录。'),
      );
    if (_identityOperation != null) return _identityOperation!;
    late final Future<SchoolTransport> task;
    task = _restoreIdentity().whenComplete(() {
      if (identical(_identityOperation, task)) _identityOperation = null;
    });
    return _identityOperation = task;
  }

  Future<SchoolTransport> _restoreIdentity() async {
    final version = _version, account = await _account(_version);
    _check(version);
    if (_pendingOtp != null) throw _pendingOtp!.required();
    await _observe({'stage': 'restoring-identity'});
    final blocked = await platform.load('auth-blocked:$account');
    _check(version);
    if (blocked != null &&
        (await SchoolPasskey(platform, account).binding())?['enabled'] != true)
      throw _blocked(blocked);
    if (_hasLiveIdentity) return _identity!;
    if (_identity == null) {
      final encoded =
          await platform.load('union-session:$account') ??
          await platform.load('dart-session:$account') ??
          await platform.load('session:$account');
      _check(version);
      if (encoded != null) {
        final http = _make();
        try {
          final decoded = jsonDecode(utf8.decode(base64Decode(encoded)));
          final values = decoded is List
              ? decoded
              : decoded is Map
              ? decoded['cookies']
              : null;
          if (values is! List) throw const FormatException();
          http.cookies.import(
            values.where((v) {
              if (v is! Map) return false;
              final cookie = SessionCookie.fromJson(
                Map<String, dynamic>.from(v),
                swiftDate: decoded is List,
              );
              return cookie?.matches(_authURL) == true;
            }).toList(),
            swiftDate: decoded is List,
          );
          if (http.cookies.header(_authURL).isEmpty)
            throw const FoundationException('identity_expired', '统一认证会话已失效。');
          await _ticketResponse(
            http,
            Uri.parse(schoolServices['academic']!),
            version,
          );
          return await _acceptIdentity(http, version);
        } on FormatException {
          // A malformed snapshot can be replaced by a fresh login.
        } on FoundationException catch (error) {
          if (identical(_pendingOtp?.http, http)) {
            throw _otpFailure(error, version);
          }
          if (error.code != 'identity_expired') rethrow;
        } finally {
          if (!identical(_identity, http) &&
              !identical(_pendingOtp?.http, http)) {
            _discard(http);
          }
        }
        await platform.clear('union-session:$account');
        _check(version);
      }
    }
    final key = SchoolPasskey(platform, account);
    final savedKey = await key.binding();
    _check(version);
    schoolAuthTrace('stored-key', {
      'present': savedKey != null,
      'enabled': savedKey?['enabled'] == true,
      'passwordBlocked': blocked != null,
    });
    if (savedKey?['enabled'] == true) {
      try {
        return await _keyLogin(key, savedKey!, version);
      } on FoundationException catch (error) {
        if (!{
          'passkey_rejected',
          'passkey_unavailable',
          'identity_expired',
          'invalid_arguments',
          'platform_failed',
        }.contains(error.code))
          rethrow;
        if (error.code == 'passkey_rejected') await key.setEnabled(false);
        _check(version);
        await _observe({'stage': 'passkey-fallback'});
      }
    }
    if (blocked != null) throw _blocked(blocked);
    final password = await platform.load('password:$account');
    _check(version);
    if (password == null || password.isEmpty)
      throw const FoundationException('login_required', '请填写统一认证密码后重新登录。');
    restoredWithPassword = true;
    return _passwordLogin(password, version);
  }

  Future<SchoolTransport> _keyLogin(
    SchoolPasskey key,
    Map<String, dynamic> saved,
    int version,
  ) async {
    restoredWithPassword = false;
    final http = _make();
    try {
      await _observe({'stage': 'passkey-login'});
      final response = await key.login(http, saved);
      _check(version);
      await _ticketResponse(
        http,
        Uri.parse(schoolServices['academic']!),
        version,
        initial: response,
      );
      return await _acceptIdentity(http, version);
    } catch (error) {
      if (identical(_pendingOtp?.http, http)) throw _otpFailure(error, version);
      _discard(http);
      if (error is FoundationException && error.code == 'identity_expired') {
        throw const FoundationException('passkey_rejected', '学校未接受本机密钥');
      }
      rethrow;
    }
  }

  Future<SchoolTransport> loginWithKey(String account) {
    if (_operation != null ||
        _identityOperation != null ||
        _keyOperation ||
        _otpOperation) {
      throw const FoundationException('operation_in_progress', '已有登录操作正在进行');
    }
    cancel();
    _username = account.trim();
    _loaded = true;
    final version = _version;
    late final Future<SchoolTransport> task;
    task =
        (() async {
          final key = SchoolPasskey(platform, _username!);
          final saved = await key.binding();
          _check(version);
          if (saved == null)
            throw const FoundationException('passkey_missing', '请先登记本机密钥');
          SchoolTransport identity;
          try {
            identity = await _keyLogin(key, saved, version);
          } on FoundationException catch (error) {
            if (!{
              'passkey_rejected',
              'passkey_unavailable',
              'invalid_arguments',
              'platform_failed',
            }.contains(error.code))
              rethrow;
            if (error.code == 'passkey_rejected') await key.setEnabled(false);
            _check(version);
            final blocked = await platform.load('auth-blocked:$account');
            if (blocked != null) throw _blocked(blocked);
            final password = await platform.load('password:$account');
            _check(version);
            if (password == null || password.isEmpty) rethrow;
            await _observe({'stage': 'passkey-fallback'});
            restoredWithPassword = true;
            identity = await _passwordLogin(password, version);
          }
          _check(version);
          await platform.save('active-account', _username!);
          _check(version);
          return identity;
        })().whenComplete(() {
          if (identical(_identityOperation, task)) _identityOperation = null;
        });
    return _identityOperation = task;
  }

  Future<Map<String, dynamic>> manageKey(
    String command, {
    String? method,
    String? code,
  }) async {
    if (command == 'cancel') {
      _keyGeneration++;
      _keyEnrollment?.http.close();
      _keyEnrollment = null;
      return {'state': 'cancelled'};
    }
    if (_keyOperation || _otpOperation)
      throw const FoundationException('operation_in_progress', '密钥操作正在进行');
    _keyOperation = true;
    final version = _version;
    try {
      final account =
          _username ??
          await platform.load('active-account') ??
          await platform.load('school-key-account');
      _check(version);
      if (account == null)
        return {'state': 'unregistered', 'registered': false};
      final key = SchoolPasskey(platform, account);
      if (command == 'status') return {'state': 'ready', ...await key.status()};
      if (command == 'reminder') {
        final status = await key.status();
        return {
          'state': 'ready',
          ...status,
          if (status['registered'] != true && status['pending'] != true)
            'remindAt': await SchoolKeyReminderTime(platform, account).read(),
        };
      }
      if (command == 'disable' || command == 'enable') {
        await key.setEnabled(command == 'enable');
        return {'state': 'ready', ...await key.status()};
      }
      if (!{
        'register',
        'remove',
        'recover',
        'send',
        'verify',
      }.contains(command)) {
        throw const FoundationException('invalid_input', '密钥操作无效');
      }
      if (command == 'recover') {
        _keyEnrollment?.http.close();
        _keyEnrollment = null;
        _keyGeneration++;
      }
      if (_keyEnrollment == null) {
        final identity = await ensureIdentity();
        _check(version);
        final http = _make()..cookies.import(identity.cookies.export());
        final keyGeneration = ++_keyGeneration;
        _keyEnrollment = SchoolKeyEnrollment(key, http, () {
          _check(version);
          if (keyGeneration != _keyGeneration)
            throw const FoundationException('cancelled', '操作已取消');
        });
      }
      await _observe({'stage': 'passkey-register'});
      final result = switch (command) {
        'send' => await _keyEnrollment!.sendCode(method ?? ''),
        'verify' => await _keyEnrollment!.verify(method ?? '', code ?? ''),
        _ => await _keyEnrollment!.run(command),
      };
      _check(version);
      if (result['state'] != 'verification') {
        _keyEnrollment!.http.close();
        _keyEnrollment = null;
      }
      return result;
    } finally {
      _keyOperation = false;
    }
  }

  Future<Map<String, dynamic>> manageOtp(
    String command, {
    String? method,
    String? code,
  }) async {
    if (command == 'cancel') {
      _otpGeneration++;
      _otpEnrollment?.http.close();
      _otpEnrollment = null;
      return {'state': 'cancelled'};
    }
    if (_otpOperation || _keyOperation) {
      throw const FoundationException('operation_in_progress', '学校验证正在进行');
    }
    if (!{'status', 'begin', 'send', 'verify'}.contains(command)) {
      throw const FoundationException('invalid_input', '令牌操作无效');
    }
    _otpOperation = true;
    final version = _version;
    try {
      final account = await _account(version);
      if (await SchoolOtpEnrollment.isSaved(platform, account)) {
        _check(version);
        return {'state': 'bound', 'registered': true};
      }
      if (command == 'status')
        return {'state': 'unregistered', 'registered': false};
      if (_otpEnrollment == null) {
        final identity = await ensureIdentity();
        _check(version);
        final http = _make()..cookies.import(identity.cookies.export());
        final generation = ++_otpGeneration;
        _otpEnrollment = SchoolOtpEnrollment(
          platform,
          account,
          http,
          () {
            _check(version);
            if (generation != _otpGeneration)
              throw const FoundationException('cancelled', '操作已取消');
          },
          (duration) => _pause(duration, version),
          _observe,
        );
      }
      await _observe({
        'stage': command == 'send'
            ? 'mfa-sms-send'
            : command == 'verify'
            ? 'mfa-sms-check'
            : 'otp-setup',
      });
      final result = switch (command) {
        'send' => await _otpEnrollment!.sendCode(method ?? ''),
        'verify' => await _otpEnrollment!.verify(method ?? '', code ?? ''),
        _ => await _otpEnrollment!.run('bind'),
      };
      _check(version);
      if (result['state'] == 'bound') {
        _otpEnrollment!.http.close();
        _otpEnrollment = null;
      }
      return result['state'] == 'verification'
          ? {
              'setup': true,
              'enrollment': true,
              'hasToken': false,
              'automatic': false,
              ...result,
            }
          : result;
    } finally {
      _otpOperation = false;
    }
  }

  FoundationException _blocked(String code) => switch (code) {
    'account_locked' => const FoundationException(
      'account_locked',
      '学校账号已锁定，请在学校页面处理后重新登录。',
    ),
    'password_expired' => const FoundationException(
      'password_expired',
      '统一认证密码已过期，请修改密码后重新登录。',
    ),
    'interactive_login_required' => const FoundationException(
      'interactive_login_required',
      '学校要求额外身份验证，请使用学校网页登录。',
    ),
    _ => const FoundationException(
      'credentials_rejected',
      '账号或密码错误，请检查并修改后重新登录。',
    ),
  };
  // A storage failure after school verification must not trigger key
  // fallback, another password attempt or deletion of a valid snapshot.
  Future<void> _saveSession(
    String key,
    int format,
    SchoolTransport http,
    int version,
  ) async {
    _check(version);
    final data = jsonEncode({
      'version': format,
      'cookies': http.cookies.export(),
    });
    try {
      await platform.save(key, base64Encode(utf8.encode(data)));
    } on FoundationException catch (error) {
      _check(version);
      if (error.code == 'cancelled') rethrow;
      throw const FoundationException(
        'session_save_failed',
        '本机未能保存登录会话，请稍后重试。',
      );
    }
    _check(version);
  }

  Future<SchoolTransport> _acceptIdentity(
    SchoolTransport http,
    int version,
  ) async {
    _check(version);
    if (http.cookies.header(_authURL).isEmpty)
      throw const FoundationException('invalid_session', '学校没有建立统一认证会话。');
    await _saveSession('union-session:${_username!}', 1, http, version);
    _identity = http;
    _identityValid = true;
    if (identical(_pendingOtp?.http, http) && _pendingOtp!.verified) {
      _pendingOtp = null;
    }
    await _observe({'stage': 'identity', 'verified': true});
    return http;
  }

  bool _retryable(FoundationException error) =>
      {
        'slider_no_match',
        'slider_rejected',
        'captcha_rejected',
        'network_error',
        'network_timeout',
        'login_not_completed',
      }.contains(error.code) ||
      error.code == 'http_error' && (error.status ?? 0) >= 500;
  Future<SchoolTransport> _passwordLogin(String password, int version) async {
    for (var attempt = 0; attempt < 5; attempt++) {
      _check(version);
      final candidate = _make();
      try {
        await _observe({'stage': 'login', 'attempt': attempt + 1});
        await _authenticate(candidate, _username!, password, version);
        return await _acceptIdentity(candidate, version);
      } catch (error) {
        if (identical(_pendingOtp?.http, candidate)) {
          throw _otpFailure(error, version);
        }
        _discard(candidate);
        _check(version);
        if (error is FoundationException) {
          if ({
            'credentials_rejected',
            'account_locked',
            'password_expired',
            'interactive_login_required',
          }.contains(error.code)) {
            await platform.save('auth-blocked:${_username!}', error.code);
            _check(version);
            if (error.code == 'credentials_rejected') {
              await platform.clear('password:${_username!}');
              _check(version);
            }
            rethrow;
          }
          if (!_retryable(error)) rethrow;
          if (attempt == 4)
            throw FoundationException(
              error.code,
              '登录累计 5 次仍失败，已停止重试。${error.message}',
              status: error.status,
              details: const {'retryStopped': true},
            );
        } else {
          rethrow;
        }
        await _observe({'stage': 'login-retry', 'attempt': attempt + 1});
        await _pause(const Duration(seconds: 1), version);
      }
    }
    throw const FoundationException('login_failed', '统一认证登录失败。');
  }

  void _status(SchoolResponse response) {
    if (response.status != 200)
      throw FoundationException(
        'http_error',
        '学校服务请求失败（HTTP ${response.status}）。',
        status: response.status,
      );
  }

  Future<Uri> _ticketResponse(
    SchoolTransport http,
    Uri service,
    int version, {
    SchoolResponse? initial,
  }) async {
    var response =
        initial ??
        await http.send(
          _authURL.replace(
            queryParameters: {
              'service': schoolServices.values.firstWhere(
                (value) => Uri.parse(value) == service,
              ),
            },
          ),
          followRedirects: false,
        );
    for (var i = 0; i < 10; i++) {
      _check(version);
      if ({301, 302, 303, 307, 308}.contains(response.status)) {
        final location = response.headers['location'];
        if (location == null || location.contains('@'))
          throw const FoundationException('unsafe_redirect', '统一认证回调地址无效。');
        final next = response.uri.resolve(location);
        if (next.host != 'auth.wust.edu.cn') {
          checkedServiceTicket(next, service);
          return next;
        }
        if (next.scheme != 'https' ||
            next.port != 443 ||
            next.authority.contains('@') ||
            !next.path.startsWith('/authserver/'))
          throw const FoundationException('unsafe_redirect', '统一认证跳转地址无效。');
        response = await http.send(next, followRedirects: false);
        continue;
      }
      _status(response);
      if (response.bytes.length >= 12000000)
        throw const FoundationException('invalid_response', '统一认证响应过大。');
      if (response.uri.path == '/authserver/reAuthCheck/reAuthLoginView.do') {
        if (_pendingOtp?.verified == true) {
          throw const FoundationException(
            'mfa_session_expired',
            '学校要求重新验证，请重新登录',
          );
        }
        final multifactor = SchoolOtpSession.parseMultifactor(
          response.text,
          service,
        );
        if (multifactor == null) {
          throw const FoundationException(
            'interactive_login_required',
            '请使用学校网页完成此次验证',
          );
        }
        final otp = SchoolOtpSession(
          http: http,
          platform: platform,
          account: _username!,
          service: service,
          multifactor: multifactor,
          check: () => _check(version),
          pause: (duration) => _pause(duration, version),
          observe: _observe,
        );
        _pendingOtp = otp;
        await otp.begin();
        if (!otp.canSubmitAutomatically) throw otp.required();
        await otp.submit();
        await _observe({'stage': 'mfa-continue'});
        response = await http.send(
          _authURL.replace(queryParameters: {'service': service.toString()}),
          followRedirects: false,
        );
        continue;
      }
      final rejection = authenticationRejection(response.text);
      if (rejection != null) throw rejection;
      if (html.parse(response.text).querySelector('#pwdFromId') != null)
        throw const FoundationException('identity_expired', '统一认证会话已过期。');
      await _observe({
        'stage': 'authorization-error',
        'service': schoolServices.entries
            .firstWhere((e) => Uri.parse(e.value) == service)
            .key,
        'knownReasons': [
          for (final term in [
            '未认证授权的服务',
            '未注册',
            '未授权',
            'not authorized',
            'not allowed',
            'not registered',
            'Unauthorized Service',
          ])
            if (response.text.contains(term)) term,
        ],
      });
      throw const FoundationException(
        'service_authorization_failed',
        '学校未向此业务签发授权，请使用学校页面确认访问权限。',
      );
    }
    throw const FoundationException('redirect_limit', '统一认证重定向次数过多。');
  }

  Future<Map<String, dynamic>> sendOtpEnrollmentCode({
    bool recover = false,
  }) async {
    final otp = _pendingOtp;
    if (otp == null)
      throw const FoundationException('mfa_session_expired', '请重新登录');
    if (!otp.initialized) await otp.begin();
    await otp.sendCode(recover: recover);
    return otp.prompt;
  }

  FoundationException _otpFailure(Object error, int version) {
    _check(version);
    final failure = error is FoundationException
        ? error
        : const FoundationException('mfa_failed', '验证未完成，请重试');
    if ({
      'mfa_session_expired',
      'interactive_login_required',
    }.contains(failure.code)) {
      _pendingOtp?.http.close();
      _pendingOtp = null;
      return failure;
    }
    return FoundationException(
      failure.code,
      failure.message,
      status: failure.status,
      details: _pendingOtp?.prompt,
    );
  }

  Future<SchoolTransport> completeOtp({
    String? smsCode,
    String? code,
    String? enrollmentUri,
  }) {
    if (_identityOperation != null) {
      throw const FoundationException('operation_in_progress', '正在验证，请稍候');
    }
    final otp = _pendingOtp, version = _version;
    if (otp == null)
      throw const FoundationException('mfa_session_expired', '请重新登录');
    late final Future<SchoolTransport> operation;
    operation =
        (() async {
              if (!otp.initialized) await otp.begin();
              if (smsCode != null &&
                  !otp.canSubmitAutomatically &&
                  !otp.verified)
                await otp.enroll(smsCode);
              await otp.submit(code: code, enrollmentUri: enrollmentUri);
              await _observe({'stage': 'mfa-continue'});
              await _ticketResponse(otp.http, otp.service, version);
              final result = await _acceptIdentity(otp.http, version);
              if (identical(_pendingOtp, otp)) _pendingOtp = null;
              return result;
            })()
            .catchError((Object error) {
              throw _otpFailure(error, version);
            })
            .whenComplete(() {
              if (identical(_identityOperation, operation))
                _identityOperation = null;
            });
    return _identityOperation = operation;
  }

  Future<String> serviceTicket(String value) async {
    final service = checkedSchoolService(value), version = _version;
    await _observe({
      'stage': 'authorizing',
      'service': schoolServices.entries
          .firstWhere((e) => Uri.parse(e.value) == service)
          .key,
    });
    final original = await ensureIdentity();
    _check(version);
    try {
      final callback = await _ticketResponse(original, service, version);
      await _acceptIdentity(original, version);
      return checkedServiceTicket(callback, service);
    } on FoundationException catch (error) {
      if (error.code != 'identity_expired') rethrow;
      final refreshed = await _refreshIdentity(original, version);
      _check(version);
      final callback = await _ticketResponse(refreshed, service, version);
      await _acceptIdentity(refreshed, version);
      return checkedServiceTicket(callback, service);
    }
  }

  Future<SchoolTransport> _refreshIdentity(
    SchoolTransport old,
    int version,
  ) async {
    _check(version);
    if (identical(_identity, old)) {
      _identity = null;
      _identityValid = false;
      _discard(old);
      await platform.clear('union-session:${_username!}');
      _check(version);
    }
    return ensureIdentity();
  }

  Future<void> _authenticate(
    SchoolTransport session,
    String username,
    String password,
    int version,
  ) async {
    final service = Uri.parse(schoolServices['academic']!);
    final login = _authURL.replace(
      queryParameters: {'service': service.toString()},
    );
    await _observe({'stage': 'form'});
    final response = await session.send(login, followRedirects: false);
    _check(version);
    _status(response);
    if (response.bytes.length >= 12000000)
      throw const FoundationException('invalid_response', '统一认证页面无效。');
    final form = html.parse(response.text).querySelector('#pwdFromId');
    final salt = form
        ?.querySelector('input[id=pwdEncryptSalt]')
        ?.attributes['value'];
    if (form == null ||
        form.attributes['method']?.toLowerCase() != 'post' ||
        salt == null ||
        ![16, 24, 32].contains(utf8.encode(salt).length))
      throw const FoundationException('invalid_login_form', '学校登录表单发生变化。');
    final target = login.resolve(form.attributes['action'] ?? '');
    if (target.scheme != 'https' ||
        target.host != login.host ||
        target.port != login.port ||
        target.path != login.path ||
        target.authority.contains('@'))
      throw const FoundationException('unsafe_form', '学校登录表单目标无效。');
    final fields = <String, String>{
      for (final input in form.querySelectorAll('input[type=hidden][name]'))
        input.attributes['name']!: input.attributes['value'] ?? '',
    };
    if ((fields['execution'] ?? '').isEmpty || fields['_eventId'] != 'submit')
      throw const FoundationException('invalid_login_form', '学校登录表单缺少认证字段。');
    fields['username'] = username;
    fields['password'] = await _encrypt(utf8.encode(password), salt);
    _check(version);
    fields['captcha'] = '';
    fields.remove('passwordText');
    await _solveCaptcha(session, version);
    await _observe({'stage': 'password-submit'});
    final completed = await session.send(
      login,
      method: 'POST',
      form: fields,
      headers: {'Referer': login.toString(), 'Origin': _authURL.origin},
      followRedirects: false,
    );
    _check(version);
    if (completed.status == 200) {
      final rejection = authenticationRejection(completed.text);
      if (rejection != null) throw rejection;
    }
    await _ticketResponse(session, service, version, initial: completed);
  }

  Future<SchoolTransport> ensureSession() => _share(_restoreSession);
  Future<SchoolTransport> _restoreSession() async {
    final version = _version, account = await _account(_version);
    _check(version);
    final blocked = await platform.load('auth-blocked:$account');
    _check(version);
    if (blocked != null &&
        (await SchoolPasskey(platform, account).binding())?['enabled'] != true)
      throw _blocked(blocked);
    if (_valid &&
        _session != null &&
        !_session!.closed &&
        _session!.cookies
            .header(Uri.parse(schoolServices['academic']!))
            .isNotEmpty)
      return _session!;
    final candidate = _make();
    try {
      return await _openAcademicSession(candidate, account, version);
    } finally {
      if (!identical(_session, candidate)) _discard(candidate);
    }
  }

  Future<SchoolTransport> _openAcademicSession(
    SchoolTransport candidate,
    String account,
    int version,
  ) async {
    final encoded =
        await platform.load('dart-session:$account') ??
        await platform.load('session:$account');
    _check(version);
    if (encoded != null) {
      try {
        final decoded = jsonDecode(utf8.decode(base64Decode(encoded)));
        final values = decoded is List
            ? decoded
            : decoded is Map
            ? decoded['cookies']
            : null;
        if (values is! List) throw const FormatException();
        candidate.cookies.import(
          values
              .where(
                (v) =>
                    v is Map &&
                    (v['domain'] as String?)?.replaceFirst(
                          RegExp(r'^\.'),
                          '',
                        ) ==
                        'bkjx.wust.edu.cn',
              )
              .toList(),
          swiftDate: decoded is List,
        );
        await _validate(candidate, account, version);
        return await _accept(candidate, version);
      } on FormatException {
        /* Discard only this malformed business snapshot. */
      } on FoundationException catch (error) {
        if (!{
          'invalid_session',
          'cookie_missing',
          'student_id_mismatch',
        }.contains(error.code))
          rethrow;
      }
    }
    if (encoded != null) {
      // Preserve any legacy SSO cookies before discarding an expired business snapshot.
      if (await platform.load('union-session:$account') == null) {
        try {
          final old = jsonDecode(utf8.decode(base64Decode(encoded)));
          final values = old is List
              ? old
              : old is Map
              ? old['cookies']
              : null;
          if (values is List) {
            final jar = SchoolCookieJar();
            jar.import(values, swiftDate: old is List);
            final identity = jar
                .export()
                .where(
                  (v) => SessionCookie.fromJson(v)?.matches(_authURL) == true,
                )
                .toList();
            if (identity.isNotEmpty)
              await platform.save(
                'union-session:$account',
                base64Encode(
                  utf8.encode(jsonEncode({'version': 1, 'cookies': identity})),
                ),
              );
          }
        } on FormatException {
          /* Only malformed legacy data is discarded. */
        }
      }
      _check(version);
      await platform.clear('dart-session:$account');
      await platform.clear('session:$account');
      _check(version);
    }
    final ticket = await serviceTicket(schoolServices['academic']!);
    _check(version);
    final response = await candidate.send(
      Uri.parse(schoolServices['academic']!)
          .replace(queryParameters: {'ticket': ticket}),
    );
    _check(version);
    _status(response);
    await _validate(candidate, account, version);
    return _accept(candidate, version);
  }

  Future<SchoolTransport> _accept(SchoolTransport session, int version) async {
    await _saveSession('dart-session:${_username!}', 2, session, version);
    _session = session;
    _valid = true;
    return session;
  }

  Future<SchoolTransport> businessSession(String key) {
    if (!schoolServices.containsKey(key) || key == 'academic')
      throw const FoundationException('unsupported_resource', '未知学校业务会话。');
    return _businessLoads.putIfAbsent(
      key,
      () => _loadBusiness(key).whenComplete(() {
        _businessLoads.remove(key);
      }),
    );
  }

  Future<SchoolTransport> _loadBusiness(String key) async {
    await _observe({'stage': 'restoring-business', 'service': key});
    final version = _version, account = await _account(_version);
    _check(version);
    final blocked = await platform.load('auth-blocked:$account');
    _check(version);
    if (blocked != null) {
      // A rejected password remains blocked even after passkey login.
      // Require a verified identity before using any business cookies.
      if (blocked != 'credentials_rejected') throw _blocked(blocked);
      await ensureIdentity();
      _check(version);
    }
    final existing = _business[key];
    if (existing != null && !existing.closed) return existing;
    final encoded = await platform.load('business-session:$key:$account');
    _check(version);
    final candidate = _make();
    if (encoded != null) {
      try {
        final decoded = jsonDecode(utf8.decode(base64Decode(encoded)));
        if (decoded is Map && decoded['cookies'] is List)
          candidate.cookies.import(decoded['cookies']);
      } on FormatException {
        /* A missing business session is rebuilt with SSO. */
      }
    }
    _business[key] = candidate;
    return candidate;
  }

  Future<void> saveBusinessSession(String key, SchoolTransport http) async {
    final version = _version, account = await _account(_version);
    _check(version);
    if (!identical(_business[key], http))
      throw const FoundationException('cancelled', '业务会话已取消。');
    await platform.save(
      'business-session:$key:$account',
      base64Encode(
        utf8.encode(
          jsonEncode({'version': 1, 'cookies': http.cookies.export()}),
        ),
      ),
    );
    _check(version);
  }

  Future<void> _validate(
    SchoolTransport session,
    String account,
    int version,
  ) async {
    await _observe({'stage': 'verifying-identity'});
    final url = Uri.parse(
      'https://bkjx.wust.edu.cn/jsxsd/framework/blankPage.jsp',
    );
    if (session.cookies.header(url).isEmpty)
      throw const FoundationException('cookie_missing', '教务 Cookie 缺失。');
    final response = await session.send(url);
    _check(version);
    _status(response);
    if (response.uri.origin != url.origin || response.uri.path != url.path)
      throw const FoundationException('invalid_session', '教务会话已失效。');
    final text = response.text.trim();
    if (text.contains('禁用'))
      throw const FoundationException('system_unavailable', '学校教务服务暂时禁用。');
    if (text.contains('不存在'))
      throw const FoundationException('student_record_missing', '学校未返回学生记录。');
    if (text.contains('500'))
      throw const FoundationException('remote_system_error', '学校系统暂时出错。');
    if (text.toLowerCase().contains('script'))
      throw const FoundationException('invalid_session', '教务会话已失效。');
    if (text.isNotEmpty)
      throw const FoundationException('invalid_response', '教务会话校验响应无效。');
    final student = await session.send(
      Uri.parse('https://bkjx.wust.edu.cn/jsxsd/grxx/xsxx'),
    );
    _check(version);
    _status(student);
    final table = html.parse(student.text).querySelector('#xjkpTable');
    final rows = table?.querySelectorAll('tbody > tr') ?? [];
    final cell =
        rows.length >= 3 &&
            rows[2].children.length >= 5 &&
            rows[2].children[4].localName == 'td'
        ? rows[2].children[4]
        : null;
    final value = cell?.text.trim() ?? '';
    if (!value.startsWith('学号：'))
      throw const FoundationException('invalid_session', '无法确认学生身份，请重新登录。');
    if (value.substring('学号：'.length).trim() != account)
      throw const FoundationException(
        'student_id_mismatch',
        '学校返回的学号与登录账号不一致。',
      );
  }

  Future<String> _encrypt(List<int> payload, String salt) async {
    const alphabet = 'ABCDEFGHJKMNPQRSTWXYZabcdefhijkmnprstwxyz2345678';
    final random = Random.secure();
    List<int> randomBytes(int size) => List.generate(
      size,
      (_) => alphabet.codeUnitAt(random.nextInt(alphabet.length)),
    );
    final result = await platform.invoke('aes', {
      'data': base64Encode([...randomBytes(64), ...payload]),
      'key': base64Encode(utf8.encode(salt.trim())),
      'iv': base64Encode(randomBytes(16)),
    });
    if (result['data'] is! String)
      throw const FoundationException('encryption_failed', '本机加密未完成。');
    return result['data'] as String;
  }

  Future<SliderRaster> _raster(String encoded, {int height = 0}) async {
    final result = await platform.invoke('raster', {
      'data': encoded,
      'height': height,
    });
    return SliderRaster(
      result['width'] as int,
      result['height'] as int,
      base64Decode(result['pixels'] as String),
    );
  }

  /// Standalone challenge verification, without sending account credentials.
  Future<void> verifyCaptcha({bool withService = false}) async {
    final version = _version;
    final http = _make();
    try {
      final business = Uri.parse('https://bkjx.wust.edu.cn/jsxsd/');
      if (withService) _status(await http.send(business));
      _status(
        await http.send(
          Uri.https(
            'auth.wust.edu.cn',
            '/authserver/login',
            withService ? {'service': business.toString()} : null,
          ),
        ),
      );
      await _solveCaptcha(http, version);
    } finally {
      http.close();
    }
  }

  Future<void> _solveCaptcha(SchoolTransport session, int version) async {
    const headers = {
      'X-Requested-With': 'XMLHttpRequest',
      'Accept': 'application/json',
    };
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final elapsed = Stopwatch()..start();
        final cookieURL = Uri.parse(
          'https://auth.wust.edu.cn/authserver/common/openSliderCaptcha.htl',
        );
        final cookieBefore = session.cookies.header(cookieURL);
        await _observe({'stage': 'challenge-loading'});
        final response = await session.send(
          Uri.parse(
            'https://auth.wust.edu.cn/authserver/common/openSliderCaptcha.htl',
          ),
          headers: headers,
        );
        _check(version);
        _status(response);
        await _observe({
          'stage': 'challenge-session',
          'cookiePresent': cookieBefore.isNotEmpty,
          'cookieStable': cookieBefore == session.cookies.header(cookieURL),
          'cookies': session.cookies
              .export()
              .map(
                (c) => {
                  'name': c['name'],
                  'domain': c['domain'],
                  'path': c['path'],
                },
              )
              .toList(),
        });
        final challenge = response.json;
        if (challenge is! Map ||
            challenge['bigImage'] is! String ||
            challenge['smallImage'] is! String ||
            challenge['tagWidth'] is! int ||
            challenge['yHeight'] is! int) {
          throw const FoundationException(
            'invalid_slider_response',
            '学校滑块数据无效。',
          );
        }
        final pieceBytes = base64Decode(challenge['smallImage'] as String);
        final backgroundBytes = base64Decode(challenge['bigImage'] as String);
        if (pieceBytes.length <= 16 ||
            pieceBytes.length > 8000000 ||
            backgroundBytes.isEmpty ||
            backgroundBytes.length > 8000000)
          throw const FoundationException('invalid_slider_image', '滑块图片无效。');
        final key = pieceBytes.sublist(pieceBytes.length - 16);
        if (!key.every((value) => value >= 33 && value <= 126))
          throw const FoundationException('invalid_slider_image', '滑块密钥无效。');
        final background = await _raster(challenge['bigImage']);
        _check(version);
        var piece = await _raster(challenge['smallImage']);
        _check(version);
        if ((piece.height - background.height).abs() <= 2 &&
            piece.height != background.height)
          piece = await _raster(
            challenge['smallImage'],
            height: background.height,
          );
        final tag = challenge['tagWidth'] as int,
            y = challenge['yHeight'] as int;
        final solution = await solveSliderAsync(background, piece, tag, y);
        _check(version);
        await _observe({
          'stage': 'slider',
          'offset': solution.pixelOffset,
          'score': solution.confidence,
          'elapsedMs': elapsed.elapsedMilliseconds,
          'width': background.width,
          'height': background.height,
        });
        final payload = solution.payload();
        final movementClock = Stopwatch()..start();
        var previousElapsed = 0;
        for (final point in (payload['tracks'] as List).skip(1)) {
          await _pause(Duration(milliseconds: point['c'] as int), version);
          final now = movementClock.elapsedMilliseconds;
          point['c'] = now - previousElapsed;
          previousElapsed = now;
        }
        await _observe({
          'stage': 'slider-movement',
          'steps': (payload['tracks'] as List).length,
          'elapsedMs': previousElapsed,
        });
        final sign = await _encrypt(
          utf8.encode(jsonEncode(payload)),
          ascii.decode(key),
        );
        _check(version);
        final verified = await session.send(
          Uri.parse(
            'https://auth.wust.edu.cn/authserver/common/verifySliderCaptcha.htl',
          ),
          method: 'POST',
          form: {'sign': sign},
          headers: headers,
        );
        _check(version);
        _status(verified);
        final object = verified.json;
        final value = object is Map ? object['errorCode'] : null;
        final code =
            value is num && value.isFinite && value == value.roundToDouble()
            ? value.toInt()
            : value is String
            ? int.tryParse(value)
            : null;
        if (code == null)
          throw const FoundationException(
            'invalid_slider_response',
            '学校滑块校验响应无效。',
          );
        await _observe({
          'stage': 'slider-result',
          'code': code,
          'elapsedMs': elapsed.elapsedMilliseconds,
        });
        if (code != 1)
          throw FoundationException('slider_rejected', '学校拒绝滑块校验（业务码 $code）。');
        return;
      } on FoundationException catch (error) {
        await _observe({'stage': 'slider-error', 'code': error.code});
        if (attempt == 2 ||
            !{'slider_no_match', 'slider_rejected'}.contains(error.code))
          rethrow;
        await _observe({'stage': 'slider-retry'});
      }
    }
  }

  Future<T> withSession<T>(
    Future<T> Function(SchoolTransport) operation,
  ) async {
    final version = _version, session = await ensureSession();
    _check(version);
    try {
      final result = await operation(session);
      _check(version);
      if (identical(_session, session)) await _accept(session, version);
      return result;
    } on FoundationException catch (error) {
      if (error.code != 'authentication_required') rethrow;
      _check(version);
      final refreshed = await _share(() async {
        if (identical(_session, session)) {
          _session = null;
          _valid = false;
          await platform.clear('dart-session:${_username!}');
          await platform.clear('session:${_username!}');
          _check(version);
        }
        return _restoreSession();
      });
      final result = await operation(refreshed);
      _check(version);
      if (identical(_session, refreshed)) await _accept(refreshed, version);
      return result;
    }
  }

  Future<void> logout() async {
    final pending = [
      if (_operation != null) _operation!,
      if (_identityOperation != null) _identityOperation!,
      ..._businessLoads.values,
    ];
    cancel();
    _loggingOut = true;
    try {
      for (final task in pending) {
        try {
          await task;
        } catch (_) {}
      }
      final account = _username ?? await platform.load('active-account');
      if (account != null)
        await platform.invoke('clearAccount', {'username': account});
      _username = null;
      _loaded = true;
    } finally {
      _loggingOut = false;
    }
  }
}
