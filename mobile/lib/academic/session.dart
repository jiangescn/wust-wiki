import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../foundation/api.dart';
import '../foundation/exception.dart';
import '../native_channel.dart';
import 'models.dart';
import 'remote.dart';

/// Owns one school session. Account changes invalidate work even when
/// the new account uses the same local marker as the previous one.
abstract class SchoolSession extends ChangeNotifier {
  SchoolSession({required this.foundation, DateTime Function()? now})
    : clock = now ?? DateTime.now;

  final FoundationApi foundation;
  @protected
  final DateTime Function() clock;

  @protected
  void clearPrivateResults();

  @protected
  Json sessionPreferences({required bool switched, required bool recovering});

  Future<void> init();
  Future<void> loadAcademicOverview();

  void cancelLocal() => foundation.cancel();

  // These flags are deliberately separate from the presence of an encrypted
  // account. A cancelled login or a logout must never sign itself back in.
  bool _savedLoginPending = false;
  Future<void>? _recovery;
  String? _loginIssue;
  String? get loginIssue => _loginIssue;
  bool _retryStopped = false;
  bool get hasLocalAccess => token == 'local' && _loginIssue == null;
  bool get canRecoverLocal => _savedLoginPending && token.isEmpty;
  bool get needsLogin => !loggedIn || token == 'local' && _loginIssue != null;
  bool get needsVerification =>
      const {'mfa_required', 'otp_enrollment_required'}.contains(_loginIssue);

  static const loginIssues = SchoolResources.loginIssues;

  Future<String> _storedOwner() async {
    final client = foundation;
    if (client is DeviceFoundationApi) {
      try {
        final user = await client.platform.load('active-account');
        if (user != null && user.isNotEmpty) return _ownerKey(user);
      } on Exception {
        // Courses that don't belong to a school account are still available.
      }
    }
    return '';
  }

  // Only an already bound account can resume without the user. The status
  // command is local and never enrolls a token or sends a verification code.
  Future<void> recoverSavedLogin() {
    final pending = _recovery;
    if (pending != null) return pending;
    if (!canRecoverLocal || _loginIssue != null || _retryStopped) {
      return Future.value();
    }
    final account = _academicAccount;
    void check() {
      if (account != _academicAccount || !canRecoverLocal) {
        throw const AcademicApiException('学校账号已切换', 0, code: 'cancelled');
      }
    }

    late final Future<void> task;
    task =
        Future<void>.microtask(() async {
          check();
          final otp = await sendLocal({'action': 'otp', 'command': 'status'});
          check();
          if (otp['state'] != 'bound') {
            _loginIssue = 'otp_enrollment_required';
            _savedLoginPending = false;
            return;
          }
          final session = await sendLocal({'action': 'inspect'});
          check();
          if (session['state'] != 'authenticated') {
            _loginIssue = 'login_required';
            _savedLoginPending = false;
            return;
          }
          final owner = await _storedOwner();
          check();
          _courseOwner = owner;
          await remember('local', 0);
        }).whenComplete(() {
          if (identical(_recovery, task)) {
            _recovery = null;
            notifyListeners();
          }
        });
    return _recovery = task;
  }

  @protected
  AcademicApiException loginError() => AcademicApiException(
    needsVerification ? '请完成学校验证' : '请登录学校统一认证',
    401,
    code: _loginIssue ?? 'login_required',
  );

  bool localAvailable = false, localSaved = false;
  bool localVerified = false, unifiedVerified = false;
  String token = '';
  int expires = 0;
  int _academicAccount = 0;
  // A session generation, never an account name or reusable credential.
  int get accountRevision => _academicAccount;
  bool initialized = false;
  bool get loggedIn => token.isNotEmpty;
  String _restoredToken = '';
  Future<void>? _sessionCheck;
  String _courseOwner = '';
  String get courseOwner => _courseOwner;
  DateTime? _lastCheck;
  DateTime? get lastSessionCheck => _lastCheck;
  bool get sessionBusy => _sessionCheck != null || _recovery != null;
  bool get retryStopped => _retryStopped;
  bool get sessionNeedsCheck =>
      _restoredToken.isNotEmpty && _restoredToken == token;

  String _ownerKey(String username) =>
      sha256.convert(utf8.encode(username)).toString();

  // Either the platform snapshot or its course owner can arrive after the
  // next login or logout. Keep the device preferences, discard the old session.
  @protected
  Future<void> restoreSession(Json raw, int account) async {
    if (account != _academicAccount) return;
    final saved = raw['localSaved'] == true;
    final marker = raw['token'];
    final restored = marker is String && (marker != 'local' || saved)
        ? marker
        : '';
    final owner = restored == 'local' ? await _storedOwner() : '';
    if (account != _academicAccount) return;
    localSaved = saved;
    token = restored;
    _savedLoginPending =
        localAvailable &&
        (localSaved || marker == 'local' && raw['localReadFailed'] == true) &&
        token.isEmpty &&
        raw['pauseSchoolLogin'] != true;
    _courseOwner = owner;
    _restoredToken = token;
    expires = raw['expires'] ?? 0;
  }

  Future<void> remember(String value, int until) async {
    final switched = token != value || value.isEmpty;
    final recovering = canRecoverLocal && _recovery != null && value == 'local';
    _savedLoginPending = false;
    _loginIssue = null;
    _retryStopped = false;
    _lastCheck = value == 'local' ? clock() : null;
    if (!recovering) _recovery = null;
    if (switched) {
      _academicAccount++;
      _sessionCheck = null;
    }
    _restoredToken = '';
    token = value;
    if (value == 'local') {
      localSaved = true;
    } else {
      _courseOwner = '';
      clearPrivateResults();
      localVerified = false;
      unifiedVerified = false;
    }
    expires = until;
    final preferences = sessionPreferences(
      switched: switched,
      recovering: recovering,
    );
    notifyListeners();
    await platform.invokeMethod('save', {
      'token': value,
      'expires': until,
      'pauseSchoolLogin': value != 'local',
      ...preferences,
    });
  }

  Future<void> logout() async {
    final old = token.isEmpty && localSaved ? 'local' : token;
    localSaved = false;
    await remember('', 0);
    if (old.isNotEmpty) await api('logout', old);
  }

  Future<void> resumeLocalLogin() async {
    final account = _academicAccount;
    final session = await api('inspect', 'local');
    if (session['state'] != 'authenticated') throw loginError();
    await ensureLocalOtp();
    final owner = await _storedOwner();
    if (account != _academicAccount) {
      throw const AcademicApiException('学校账号已切换', 0, code: 'cancelled');
    }
    _courseOwner = owner;
    localSaved = true;
    await remember('local', 0);
    unawaited(loadAcademicOverview());
  }

  Future<void> loginLocal(String username, String password) => _startLogin(
    username,
    {'action': 'login', 'username': username, 'password': password},
  );

  Future<void> loginWithKey(String account) =>
      _startLogin(account, {'action': 'passkey-login', 'account': account});

  Future<void> _startLogin(String username, Json request) async {
    final clearing = remember('', 0);
    final account = accountRevision;
    await clearing;
    _checkAccount(account);
    await sendLocal(request);
    _checkAccount(account);
    _courseOwner = _ownerKey(username.trim());
    localSaved = true;
    await ensureLocalOtp();
    _checkAccount(account);
    await remember('local', 0);
    unawaited(loadAcademicOverview());
  }

  void _checkAccount(int revision) {
    if (revision != accountRevision) {
      throw const AcademicApiException('学校账号已切换', 0, code: 'cancelled');
    }
  }

  Future<void> completeLocalOtp({
    String? smsCode,
    String? code,
    String? enrollmentUri,
  }) async {
    final account = accountRevision;
    final result = await sendLocal({
      'action': 'mfa-complete',
      if (smsCode != null) 'smsCode': smsCode,
      if (code != null) 'code': code,
      if (enrollmentUri != null) 'enrollmentUri': enrollmentUri,
    });
    _checkAccount(account);
    if (result['username'] case final String username
        when username.isNotEmpty) {
      _courseOwner = _ownerKey(username);
    }
    await ensureLocalOtp();
    _checkAccount(account);
    await remember('local', 0);
    unawaited(loadAcademicOverview());
  }

  Future<void> ensureLocalOtp() async {
    final result = await sendLocal({'action': 'otp', 'command': 'begin'});
    if (result['state'] != 'bound') {
      throw AcademicApiException(
        '请绑定安全令牌后完成首次登录',
        0,
        code: 'otp_enrollment_required',
        details: {
          ...result,
          'setup': true,
          'enrollment': true,
          'hasToken': false,
          'automatic': false,
        },
      );
    }
  }

  Future<void> completeLocalOtpSetup(String method, String code) async {
    final account = accountRevision;
    final result = await sendLocal({
      'action': 'otp',
      'command': 'verify',
      'method': method,
      'code': code,
    });
    _checkAccount(account);
    if (result['state'] != 'bound') {
      throw const AcademicApiException(
        '安全令牌尚未绑定，请重试',
        0,
        code: 'otp_enrollment_failed',
      );
    }
    await remember('local', 0);
    unawaited(loadAcademicOverview());
  }

  Future<Json> sendLocal(Json body) async {
    final account = _academicAccount;
    try {
      final data = await foundation.request(body);
      if (account != _academicAccount) {
        throw const FoundationException('cancelled', '学校账号已切换');
      }
      final unified = data['unifiedVerified'] == true;
      final academic = data['academicVerified'] == true;
      final changed = unified && !unifiedVerified || academic && !localVerified;
      if (unified) unifiedVerified = true;
      if (academic) localVerified = true;
      if (changed) notifyListeners();
      return data;
    } on FoundationException catch (error) {
      if (account != _academicAccount) {
        throw const AcademicApiException('学校账号已切换', 0, code: 'cancelled');
      }
      final resource = body['resource'];
      final protected = body['action'] == 'query'
          ? resource is String && SchoolResources.requiresSchoolLogin(resource)
          : body['action'] != 'passkey';
      final needsReauth =
          error.code == 'authentication_required' &&
          SchoolResources.academicResources.contains(resource);
      if (protected &&
          (needsReauth ||
              loginIssues.contains(error.code) ||
              error.details?['retryStopped'] == true)) {
        _retryStopped = error.details?['retryStopped'] == true;
        _loginIssue = _retryStopped
            ? 'retry_stopped'
            : needsReauth
            ? 'login_required'
            : error.code;
        _savedLoginPending = false;
        unifiedVerified = false;
        localVerified = false;
        if (!_retryStopped) clearPrivateResults();
        notifyListeners();
      }
      final campusQuery =
          body['action'] == 'query' &&
          SchoolResources.campusResources.contains(body['resource']);
      if (!campusQuery &&
          body['action'] != 'passkey' &&
          body['action'] != 'otp') {
        if (localVerified) {
          localVerified = false;
          notifyListeners();
        }
      }
      throw AcademicApiException(
        error.message,
        {
              'login_required',
              'credentials_rejected',
              'password_expired',
              'account_locked',
            }.contains(error.code)
            ? 401
            : 502,
        code: error.code,
        details: error.details,
      );
    }
  }

  Future<void> restoreLocalSession() {
    if (!initialized || !hasLocalAccess) return Future<void>.value();
    _restoredToken = token;
    return checkRestoredSession(token);
  }

  @protected
  Future<void> checkRestoredSession(String bearer) {
    final pending = _sessionCheck;
    if (pending != null) return pending;
    if (bearer == 'local' && _loginIssue != null)
      return Future.error(loginError());
    final account = _academicAccount;
    late final Future<void> task;
    task =
        (() async {
          final session = await sendAcademic({'action': 'inspect'}, bearer);
          if (account != _academicAccount || token != bearer) {
            throw const AcademicApiException('学校账号已切换', 0, code: 'cancelled');
          }
          if (session['state'] != 'authenticated') {
            await remember('', 0);
            throw const AcademicApiException('请重新登录教务。', 401);
          }
          _restoredToken = '';
          _lastCheck = clock();
        })().whenComplete(() {
          if (identical(_sessionCheck, task)) _sessionCheck = null;
        });
    return _sessionCheck = task;
  }

  Future<Json> api(String action, String bearer, {String? resource}) async {
    if (action == 'query' && bearer.isNotEmpty && bearer == _restoredToken) {
      final account = accountRevision;
      await checkRestoredSession(bearer);
      _checkAccount(account);
    }
    return sendAcademic({
      'action': action,
      if (resource != null) 'resource': resource,
    }, bearer);
  }

  Future<Json> sendAcademic(Json body, String bearer) async {
    if (bearer == 'local') return sendLocal(body);
    final account = _academicAccount;
    return sendRemoteAcademic(
      body,
      bearer,
      onUnauthorized: () async {
        if (account == _academicAccount && bearer == token)
          await remember('', 0);
      },
    );
  }
}
