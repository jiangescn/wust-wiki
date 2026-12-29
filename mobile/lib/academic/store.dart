import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../exam_schedule.dart';
import '../foundation/client.dart';
import '../foundation/flutter_platform.dart';
import '../foundation/progress.dart';
import '../foundation/transport.dart';
import '../home_layout.dart';
import '../laundry_follow.dart';
import '../personal_schedule.dart';
import 'exam_cache.dart';
import 'laundry_preferences.dart';
import 'models.dart';

const platform = MethodChannel('wiki/native');
const _academicHost = 'schedule.wiki.jianges.com';
const wikiAcademicOrigin = 'https://wiki.wustacm.com';
final campusCardEndpoint = Uri.https(_academicHost, '/api/campus-card');

Future<Json>? _loading;
Json _decodeData(String s) => jsonDecode(s) as Json;
Future<Json> get nativeData => _loading ??= rootBundle
    .loadString('assets/native.json')
    .then((s) => compute(_decodeData, s))
    .then((value) {
      _loading = SynchronousFuture(value);
      return value;
    });

class AcademicStore extends ChangeNotifier {
  AcademicStore({FoundationApi? foundation, DateTime Function()? now})
    : _now = now ?? DateTime.now,
      foundation =
          foundation ?? DartFoundationClient(AndroidFoundationPlatform());
  final FoundationApi foundation;
  final DateTime Function() _now;

  void cancelLocal() => foundation.cancel();

  // Foundation cancels all transports together. A departing page can detach
  // from a shared operation, but must not abort another page's authentication.
  void cancelServiceQuery() {
    final activity = switch (foundation) {
      FoundationProgressSource source =>
        source.currentProgress?.activeCount ?? 0,
      _ => 0,
    };
    if (_homeRefresh != null ||
        _sessionCheck != null ||
        _recovery != null ||
        _academicRequests.isNotEmpty ||
        activity > 1)
      return;
    cancelLocal();
  }

  late final _exams = ExamCache(_now);
  List<ScheduledExam>? get examSchedule => _exams.schedule;
  set examSchedule(List<ScheduledExam>? value) => _exams.schedule = value;
  List<ExamFilter> get examFilters =>
      hasLocalAccess ? _exams.filters : const [];
  int get examAccountRevision => _exams.revision;
  bool isDefaultExamQuery(Json options) => _exams.matches(options);
  DateTime? _homeStartedAt;
  DateTime? get examSyncStartedAt => _homeStartedAt ?? _exams.lastRequest;
  bool get examFailed => _exams.failed;
  Json? get currentExamResult =>
      hasLocalAccess && _restoredToken.isEmpty ? _exams.current : null;

  // These flags are deliberately separate from the presence of an encrypted
  // account. A cancelled login or a logout must never sign itself back in.
  bool _savedLoginPending = false;
  Future<void>? _recovery, _homeRefresh;
  String? _loginIssue;
  String? get loginIssue => _loginIssue;
  bool _retryStopped = false;
  bool _scheduleDue = false;
  DateTime? _lastScheduleAttempt;
  // The dashboard and login can request a timetable in the same frame.
  // Join an active fetch. After a fast failure, don't start it again immediately.
  bool _canFillSchedule({bool force = false}) {
    if (_scheduleCleared || schedule != null) return false;
    final last = _lastScheduleAttempt;
    if (force ||
        last == null ||
        _academicRequests.containsKey(('schedule', null))) {
      return true;
    }
    final elapsed = _now().difference(last);
    return elapsed.isNegative || elapsed >= const Duration(minutes: 1);
  }

  bool _scheduleCleared = false;

  int _autoFailures = 0;
  DateTime? _lastCheck, _lastSyncFailure;
  bool _syncCancelled = false;

  void _resetSyncBackoff() {
    _autoFailures = 0;
    _lastSyncFailure = null;
    _syncCancelled = false;
  }

  bool get hasLocalAccess => token == 'local' && _loginIssue == null;
  bool get canRecoverLocal => _savedLoginPending && token.isEmpty;
  bool get canSyncExams => hasLocalAccess || canRecoverLocal;
  bool get syncingExams =>
      _exams.loading ||
      (_homeRefresh != null && examSchedule == null && canSyncExams);
  bool get syncingSchedule =>
      _academicRequests.containsKey(('schedule', null)) ||
      (_homeRefresh != null && _scheduleDue && schedule == null);
  bool get needsLogin => !loggedIn || token == 'local' && _loginIssue != null;
  bool get needsVerification =>
      const {'mfa_required', 'otp_enrollment_required'}.contains(_loginIssue);

  static const loginIssues = {
    'login_required',
    'credentials_rejected',
    'password_expired',
    'account_locked',
    'interactive_login_required',
    'mfa_required',
    'otp_enrollment_required',
    'identity_expired',
  };

  Future<String> _storedOwner() async {
    final client = foundation;
    if (client is DartFoundationClient) {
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

  // The dashboard, countdown and foreground listener share one recovery.
  // A query page can join the same inspect and default exam requests.
  Future<void> ensureExamSchedule({bool resume = false, bool force = false}) {
    final current = _homeRefresh;
    if (current != null) return current;
    if (!initialized || !canSyncExams || _retryStopped) return Future.value();
    final now = _now();
    bool recent(DateTime? at, Duration duration) =>
        at != null && !now.isBefore(at) && now.difference(at) < duration;
    // A long outage must not leave the dashboard disabled for this process.
    // Only transient query failures can cool down. A user's cancellation and
    // a locked, rejected or exhausted login require explicit action.
    final delay = switch (_autoFailures) {
      < 2 => const Duration(minutes: 1),
      >= 3 when !resume => const Duration(minutes: 15),
      _ => const Duration(minutes: 2),
    };
    if (!force && (_syncCancelled || recent(_lastSyncFailure, delay))) {
      return Future.value();
    }
    final checkSession =
        resume &&
        token == 'local' &&
        !recent(_lastCheck, const Duration(minutes: 2));
    final checkExams = force || _exams.failed || !_exams.recent(now);
    bool checkSchedule() => _scheduleDue && _canFillSchedule(force: force);
    if (!checkSession && !checkExams && !checkSchedule()) return Future.value();
    _homeStartedAt = now;
    late final Future<void> task;
    task =
        Future<void>.microtask(() async {
          bool active() => identical(_homeRefresh, task) && hasLocalAccess;
          if (!identical(_homeRefresh, task)) return;
          notifyListeners();
          try {
            if (canRecoverLocal) await recoverSavedLogin();
            if (!active()) return;
            if (checkSession || _restoredToken == 'local') {
              await restoreLocalSession();
            }
            if (!active()) return;
            // Both operations await the same login, but one slow endpoint
            // shouldn't keep a completed result off the screen.
            await Future.wait([
              if (checkSchedule()) academicResult('schedule'),
              if (checkExams) queryService('exams'),
            ]);
            if (!active()) return;
            _resetSyncBackoff();
          } on Exception catch (error) {
            if (!identical(_homeRefresh, task) || !canSyncExams) return;
            if (checkExams) _exams.markMissing();
            _syncCancelled =
                error is AcademicApiException && error.code == 'cancelled';
            _autoFailures++;
            _lastSyncFailure = _now();
          }
        }).whenComplete(() {
          if (identical(_homeRefresh, task)) {
            _homeStartedAt = null;
            _homeRefresh = null;
            notifyListeners();
          }
        });
    return _homeRefresh = task;
  }

  Future<Json> queryService(String resource, {Json options = const {}}) {
    if (DartFoundationClient.requiresSchoolLogin(resource) && initialized) {
      if (canRecoverLocal) {
        return recoverSavedLogin().then((_) {
          if (!hasLocalAccess) throw _loginError();
          return queryService(resource, options: options);
        });
      }
      if (!hasLocalAccess) return Future.error(_loginError());
    }
    if (resource != 'exams' ||
        !isDefaultExamQuery(options) ||
        token != 'local') {
      return _queryService(resource, options);
    }
    return _exams.load(
      () => _queryService(resource, options),
      onComplete: (failed) {
        if (failed) {
          _lastSyncFailure = _now();
        } else if (_homeRefresh == null) {
          _resetSyncBackoff();
        }
        notifyListeners();
      },
    );
  }

  AcademicApiException _loginError() => AcademicApiException(
    needsVerification ? '请完成学校验证' : '请登录学校统一认证',
    401,
    code: _loginIssue ?? 'login_required',
  );

  Future<Json> _queryService(String resource, Json options) async {
    final account = _academicAccount;
    if (token == 'local' &&
        DartFoundationClient.academicResources.contains(resource) &&
        _restoredToken == token) {
      await _checkRestoredSession(token);
    }
    if (account != _academicAccount) {
      throw const AcademicApiException('学校账号已切换', 0, code: 'cancelled');
    }
    final response = await sendLocal({
      'action': 'query',
      'resource': resource,
      'options': options,
    });
    if (account != _academicAccount) {
      throw const AcademicApiException('学校账号已切换', 0, code: 'cancelled');
    }
    if (response['result'] is! Json || response['state'] != 'complete') {
      throw const FormatException('学校查询尚未完成');
    }
    return response['result'] as Json;
  }

  bool localAvailable = false, localSaved = false;
  bool localVerified = false, unifiedVerified = false;
  String token = '', campus = 'huangjiahu';
  HomeLayout homeLayout = const HomeLayout();
  late final _laundry = LaundryPreferences(
    (data) => platform.invokeMethod<void>('save', data),
    notifyListeners,
  );
  LaundryShop? get laundryShop => _laundry.shop;
  set laundryShop(LaundryShop? value) => _laundry.shop = value;
  List<LaundryFollow> get laundryFollows => _laundry.follows;

  int expires = 0, savedUntil = 0;
  Json? schedule;
  List<Json>? gradeCourses;
  final _academicRequests = <(String, String?), Future<Json>>{};
  int _academicAccount = 0;
  // A session generation, never an account name or reusable credential.
  int get accountRevision => _academicAccount;
  int _scheduleRevision = 0;
  int get scheduleRevision => _scheduleRevision;
  bool initialized = false;
  List<Lesson> lessons = [];
  List<PersonalCourse> _personalCourses = [];
  Map<String, DateTime> _termMondays = {};
  String? _lastScheduleTerm;
  String _courseOwner = '';
  bool _writingPersonalCourses = false;

  String get courseOwner => _courseOwner;

  String get courseTerm {
    if (_lastScheduleTerm case final term?) return term;
    final today = chinaDay();
    final startYear = today.month >= 8 ? today.year : today.year - 1;
    final semester = today.month >= 8 || today.month == 1 ? 1 : 2;
    return '$startYear-${startYear + 1}-$semester';
  }

  DateTime? get courseTermMonday =>
      _termMondays[courseTerm] ??
      (courseTerm == '2026-2027-1' ? autumnStart : null);

  DateTime? courseWeekStart(int week) =>
      courseTermMonday?.add(Duration(days: (week - 1) * 7));

  int? courseWeekOn(DateTime date) {
    final monday = courseTermMonday;
    return monday == null ? null : weekAt(monday, date);
  }

  List<Lesson> get displayedLessons => [
    ...lessons,
    for (final course in _personalCourses)
      if (course.term == courseTerm &&
          (course.owner.isEmpty || course.owner == _courseOwner))
        ...course.lessons(courseTermMonday),
  ];

  Future<void> _restorePersonalCourses() async {
    try {
      final saved = await platform.invokeMethod<String>('loadPersonalSchedule');
      if (saved == null) return;
      final data = jsonDecode(saved);
      if (data is! Json) return;
      if (data['courses'] case final List courses) {
        _personalCourses = courses
            .whereType<Json>()
            .map(PersonalCourse.read)
            .nonNulls
            .toList();
      }
      if (data['mondays'] case final Json mondays) {
        for (final entry in mondays.entries) {
          final day = DateTime.tryParse(entry.value.toString());
          if (day != null && day.weekday == DateTime.monday) {
            _termMondays[entry.key] = calendarDate(day);
          }
        }
      }
    } on Exception {
      return;
    }
  }

  String _ownerKey(String username) =>
      sha256.convert(utf8.encode(username)).toString();

  Future<void> savePersonalCourse(
    PersonalCourse course, {
    required DateTime monday,
  }) async {
    if (_writingPersonalCourses ||
        course.term != courseTerm ||
        (course.owner.isNotEmpty && course.owner != _courseOwner)) {
      throw const FormatException('课表已切换，请重新打开课程。');
    }
    final next = [..._personalCourses];
    final existing = next.indexWhere((item) => item.id == course.id);
    if (existing >= 0) next.removeAt(existing);
    if (course.times.isNotEmpty) {
      next.insert(existing < 0 ? next.length : existing, course);
    }
    final mondays = {..._termMondays, course.term: monday};
    _writingPersonalCourses = true;
    try {
      await platform.invokeMethod<void>(
        'savePersonalSchedule',
        jsonEncode({
          'version': 1,
          'courses': next.map((item) => item.toJson()).toList(),
          'mondays': mondays.map((term, day) => MapEntry(term, dateLabel(day))),
        }),
      );
      _personalCourses = next;
      _termMondays = mondays;
      notifyListeners();
    } finally {
      _writingPersonalCourses = false;
    }
  }

  bool get loggedIn => token.isNotEmpty;
  String _restoredToken = '';
  Future<void>? _sessionCheck;
  Future<void>? _initializing;
  Future<void> init() => _initializing ??= _restore();

  // Either the platform snapshot or its course owner can arrive after the
  // next login or logout. Keep the device preferences, discard the old session.
  Future<void> _restoreSession(Json raw, int account, int revision) async {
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
    _scheduleCleared =
        raw['scheduleCleared'] == true || revision != _scheduleRevision;
    _courseOwner = owner;
    _restoredToken = token;
    expires = raw['expires'] ?? 0;
  }

  Future<void> _restore() async {
    final account = _academicAccount;
    final revision = _scheduleRevision;
    final personal = _restorePersonalCourses();
    try {
      final raw = await platform.invokeMapMethod<String, dynamic>('restore');
      if (raw != null) {
        localAvailable = raw['localAvailable'] == true;
        await _restoreSession(raw, account, revision);
        if (raw['campus'] == 'qingshan' || raw['campus'] == 'huangjiahu') {
          campus = raw['campus'];
        }
        homeLayout = HomeLayout.restore(
          raw['homeLayout'],
          raw['pinnedHomeTools'],
        );
        _laundry.restore(raw);
        final cached = jsonDecode(raw['snapshot'] ?? 'null');
        final now = DateTime.now().millisecondsSinceEpoch;
        if (account == _academicAccount &&
            revision == _scheduleRevision &&
            cached is Json &&
            cached['result'] is Json &&
            cached['result']['lessons'] is List &&
            cached['expiresAt'] is int &&
            cached['fetchedAt'] is int &&
            cached['expiresAt'] ==
                cached['fetchedAt'] + const Duration(days: 7).inMilliseconds &&
            cached['fetchedAt'] <= now &&
            cached['expiresAt'] > now)
          acceptCache(cached['result'], cached['expiresAt']);
      }
    } on Exception {
      /* No usable previous cache. */
    }
    await personal;
    _scheduleDue = canSyncExams && schedule == null && !_scheduleCleared;
    initialized = true;
    notifyListeners();
  }

  void acceptCache(Json data, int until) {
    lessons = (data['lessons'] as List)
        .whereType<Json>()
        .map(Lesson.new)
        .toList();
    schedule = data;
    _scheduleDue = false;
    _scheduleCleared = false;
    final year = data['schoolYear']?.toString() ?? '';
    final semester = data['semester']?.toString();
    if (RegExp(r'^\d{4}-\d{4}$').hasMatch(year)) {
      _lastScheduleTerm = '$year-${semester == '2' ? '2' : '1'}';
    } else if (knownTerm(data)) {
      _lastScheduleTerm = '2026-2027-1';
    }
    savedUntil = until;
  }

  void expire() {
    if (schedule != null &&
        DateTime.now().millisecondsSinceEpoch >= savedUntil) {
      schedule = null;
      lessons = [];
      _scheduleDue = canSyncExams && !_scheduleCleared;
      notifyListeners();
    }
  }

  Future<void> saveCampus(String value) async {
    campus = value;
    notifyListeners();
    await platform.invokeMethod('save', {'campus': value});
  }

  Future<void> saveHomeLayout(HomeLayout value, {String? design}) async {
    await platform.invokeMethod<void>('save', {
      ...value.preferences,
      if (design != null) 'wikiDesign': design,
    });
    homeLayout = value;
    if (hasListeners) notifyListeners();
  }

  Future<void> rememberLaundryShop(
    String id,
    String name, {
    String filter = '',
  }) => _laundry.rememberLaundryShop(id, name, filter: filter);

  Future<List<Json>> rememberLaundryDevices(
    String shopId,
    List<Json> available, {
    List<Json>? all,
  }) => _laundry.rememberLaundryDevices(shopId, available, all: all);

  Future<void> addLaundryFollow(LaundryFollow follow) =>
      _laundry.addLaundryFollow(follow);

  Future<void> removeLaundryFollow(String id) =>
      _laundry.removeLaundryFollow(id);

  Future<void> saveSchedule(Json data) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    acceptCache(data, now + const Duration(days: 7).inMilliseconds);
    final write = platform.invokeMethod('save', {
      'scheduleCleared': false,
      'snapshot': jsonEncode({
        'version': 1,
        'fetchedAt': now,
        'expiresAt': savedUntil,
        'result': data,
      }),
    });
    notifyListeners();
    await write;
  }

  Future<void> clearSchedule() async {
    _scheduleRevision++;
    _scheduleDue = false;
    _scheduleCleared = true;
    _academicRequests.removeWhere((key, _) => key.$1 == 'schedule');
    schedule = null;
    lessons = [];
    savedUntil = 0;
    final write = platform.invokeMethod('save', {
      'snapshot': '',
      'scheduleCleared': true,
    });
    notifyListeners();
    await write;
  }

  Future<void> remember(String value, int until) async {
    final switched = token != value || value.isEmpty;
    final recovering = canRecoverLocal && _recovery != null && value == 'local';
    _savedLoginPending = false;
    _loginIssue = null;
    _retryStopped = false;
    _resetSyncBackoff();
    _lastCheck = value == 'local' ? _now() : null;
    _lastScheduleAttempt = null;
    if (!recovering) {
      _homeRefresh = null;
      _homeStartedAt = null;
      _recovery = null;
      _scheduleDue = false;
      if (switched) _scheduleCleared = false;
    }
    if (switched) {
      _academicAccount++;
      _sessionCheck = null;
      _academicRequests.clear();
      gradeCourses = null;
      schedule = null;
      _lastScheduleTerm = null;
      lessons = [];
      savedUntil = 0;
    }
    _restoredToken = '';
    token = value;
    if (value == 'local') {
      localSaved = true;
      // Login can succeed while the timetable endpoint alone is offline.
      // Only accepting a snapshot or explicitly clearing it settles this work.
      _scheduleDue = !_scheduleCleared && schedule == null;
    } else {
      _courseOwner = '';
      _exams.clear();
      localVerified = false;
      unifiedVerified = false;
    }
    expires = until;
    notifyListeners();
    await platform.invokeMethod('save', {
      'token': value,
      'expires': until,
      'pauseSchoolLogin': value != 'local',
      if (switched) 'snapshot': '',
      if (switched) 'scheduleCleared': _scheduleCleared,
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
    if (session['state'] != 'authenticated') throw _loginError();
    await ensureLocalOtp();
    final owner = await _storedOwner();
    if (account != _academicAccount) {
      throw const AcademicApiException('学校账号已切换', 0, code: 'cancelled');
    }
    _courseOwner = owner;
    localSaved = true;
    await remember('local', 0);
    if (schedule == null || gradeCourses == null)
      unawaited(loadAcademicOverview());
  }

  Future<void> loginLocal(String username, String password) async {
    await remember('', 0);
    await sendLocal({
      'action': 'login',
      'username': username,
      'password': password,
    });
    _courseOwner = _ownerKey(username.trim());
    localSaved = true;
    await ensureLocalOtp();
    await remember('local', 0);
    unawaited(loadAcademicOverview());
  }

  Future<void> loginWithKey(String account) async {
    await remember('', 0);
    await sendLocal({'action': 'passkey-login', 'account': account});
    _courseOwner = _ownerKey(account.trim());
    localSaved = true;
    await ensureLocalOtp();
    await remember('local', 0);
    unawaited(loadAcademicOverview());
  }

  Future<void> completeLocalOtp({
    String? smsCode,
    String? code,
    String? enrollmentUri,
  }) async {
    final result = await sendLocal({
      'action': 'mfa-complete',
      if (smsCode != null) 'smsCode': smsCode,
      if (code != null) 'code': code,
      if (enrollmentUri != null) 'enrollmentUri': enrollmentUri,
    });
    if (result['username'] case final String username
        when username.isNotEmpty) {
      _courseOwner = _ownerKey(username);
    }
    await ensureLocalOtp();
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
    final result = await sendLocal({
      'action': 'otp',
      'command': 'verify',
      'method': method,
      'code': code,
    });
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

  Future<void> loadAcademicOverview() async {
    final account = _academicAccount;
    for (final resource in ['schedule', 'grades']) {
      if (account != _academicAccount || needsLogin || _retryStopped) return;
      if (resource == 'schedule' && !_canFillSchedule()) continue;
      if (resource == 'grades' && gradeCourses != null) return;
      try {
        await academicResult(resource);
      } on Exception {
        // Each resource has its own retry entry.
      }
    }
  }

  Future<Json> academicResult(String resource, {String? scheduleTerm}) {
    assert(scheduleTerm == null || resource == 'schedule');
    if (canRecoverLocal) {
      return recoverSavedLogin().then((_) {
        if (!hasLocalAccess) throw _loginError();
        return academicResult(resource, scheduleTerm: scheduleTerm);
      });
    }
    if (token == 'local' && _loginIssue != null)
      return Future.error(_loginError());
    final key = (resource, scheduleTerm);
    final pending = _academicRequests[key];
    if (pending != null) return pending;
    if (resource == 'schedule' && scheduleTerm == null) {
      _lastScheduleAttempt = _now();
    }
    final account = _academicAccount;
    final bearer = token;
    late final Future<Json> request;
    request =
        _fetchAcademicResult(
          resource,
          bearer,
          account,
          scheduleTerm,
          _scheduleRevision,
        ).whenComplete(() {
          if (identical(_academicRequests[key], request)) {
            _academicRequests.remove(key);
            if (resource == 'schedule' &&
                scheduleTerm == null &&
                schedule == null) {
              notifyListeners();
            }
          }
        });
    _academicRequests[key] = request;
    if (resource == 'schedule' && scheduleTerm == null && schedule == null) {
      scheduleMicrotask(() {
        if (identical(_academicRequests[key], request)) notifyListeners();
      });
    }
    return request;
  }

  Future<Json> _fetchAcademicResult(
    String resource,
    String bearer,
    int account,
    String? scheduleTerm,
    int scheduleRevision,
  ) async {
    if (scheduleTerm != null && bearer.isNotEmpty && bearer == _restoredToken) {
      await _checkRestoredSession(bearer);
    }
    final response = scheduleTerm == null
        ? await api('query', bearer, resource: resource)
        : await sendAcademic({
            'action': 'query',
            'resource': 'schedule',
            if (bearer == 'local')
              'options': {'termID': scheduleTerm}
            else
              'term': scheduleTerm,
          }, bearer);
    if (account != _academicAccount) {
      throw const FormatException('学校账号已切换');
    }
    if (response['state'] != 'complete' || response['result'] is! Json) {
      throw FormatException(response['message'] ?? '教务查询尚未完成');
    }
    final data = response['result'] as Json;
    switch (resource) {
      case 'schedule':
        if (scheduleRevision != _scheduleRevision) {
          throw const FormatException('已清除课表，取消本次同步');
        }
        if (data['lessons'] is! List) throw const FormatException('课表读取失败');
        if (scheduleTerm == null) {
          await saveSchedule(data);
        } else if ('${data['schoolYear']}-${data['semester']}' !=
            scheduleTerm) {
          throw const FormatException('学校返回的课表学期与所选学期不一致');
        }
      case 'grades':
        if (data['courses'] is! List) throw const FormatException('成绩读取失败');
        gradeCourses = (data['courses'] as List).cast<Json>();
        notifyListeners();
    }
    return data;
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
          ? resource is String &&
                DartFoundationClient.requiresSchoolLogin(resource)
          : body['action'] != 'passkey';
      final needsReauth =
          error.code == 'authentication_required' &&
          DartFoundationClient.academicResources.contains(resource);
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
        if (!_retryStopped) _exams.clear();
        notifyListeners();
      }
      final campusQuery =
          body['action'] == 'query' &&
          DartFoundationClient.campusResources.contains(body['resource']);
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
    return _checkRestoredSession(token);
  }

  Future<void> _checkRestoredSession(String bearer) {
    final pending = _sessionCheck;
    if (pending != null) return pending;
    if (bearer == 'local' && _loginIssue != null)
      return Future.error(_loginError());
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
          _lastCheck = _now();
        })().whenComplete(() {
          if (identical(_sessionCheck, task)) _sessionCheck = null;
        });
    return _sessionCheck = task;
  }

  Future<Json> api(String action, String bearer, {String? resource}) async {
    if (action == 'query' && bearer.isNotEmpty && bearer == _restoredToken) {
      await _checkRestoredSession(bearer);
    }
    return sendAcademic({
      'action': action,
      if (resource != null) 'resource': resource,
    }, bearer);
  }

  Future<Json> sendAcademic(Json body, String bearer) async {
    if (bearer == 'local') return sendLocal(body);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    try {
      return await (() async {
        final req = await client.postUrl(
          Uri.https(_academicHost, '/api/academic'),
        );
        req.followRedirects = false;
        req.headers.contentType = ContentType.json;
        req.headers.set('Origin', wikiAcademicOrigin);
        if (bearer.isNotEmpty)
          req.headers.set('Authorization', 'Bearer $bearer');
        req.write(jsonEncode({...body, 'sessionPolicy': 'school'}));
        final response = await req.close();
        final raw = await utf8.decoder.bind(response).join();
        Object? data;
        try {
          data = jsonDecode(raw);
        } on FormatException {
          if (response.statusCode == 200) rethrow;
        }
        if (response.statusCode == 401 && bearer.isNotEmpty && bearer == token)
          await remember('', 0);
        if (response.statusCode != 200 || data is! Json)
          throw AcademicApiException(
            data is Json && data['message'] is String
                ? data['message'] as String
                : '教务服务暂不可用',
            response.statusCode,
            code: data is Json && data['code'] is String
                ? data['code'] as String
                : null,
            retryAfter: int.tryParse(
              response.headers.value(HttpHeaders.retryAfterHeader) ?? '',
            ),
          );
        return data;
      })().timeout(const Duration(seconds: 45));
    } finally {
      client.close(force: true);
    }
  }
}
