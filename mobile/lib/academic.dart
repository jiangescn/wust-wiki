import 'responsive_layout.dart';
import 'home_layout.dart';
import 'school_operation_status.dart';
import 'wiki_page.dart';
import 'blog_surface.dart';
import 'archive_motion.dart';

import 'dart:async';

import 'grade_results.dart';
import 'grade_statistics_page.dart';
import 'grade_selection.dart';
import 'laundry_follow.dart';
import 'laundry_inventory.dart';
import 'exam_schedule.dart';
import 'local_academic.dart';
import 'personal_schedule.dart';
import 'foundation/client.dart';
import 'foundation/schedule_ranges.dart';
import 'foundation/progress.dart';
import 'foundation/flutter_platform.dart';
import 'foundation/transport.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart';

export 'foundation/schedule_ranges.dart' show rangeList;

typedef Json = Map<String, dynamic>;
const platform = MethodChannel('wiki/native');
const _academicHost = 'schedule.wiki.jianges.com';
const wikiAcademicOrigin = 'https://wiki.wustacm.com';
final campusCardEndpoint = Uri.https(_academicHost, '/api/campus-card');

class AcademicApiException extends FormatException {
  const AcademicApiException(
    super.message,
    this.status, {
    this.code,
    this.retryAfter,
    this.details,
  });
  final int status;
  final String? code;
  final int? retryAfter;
  final Json? details;
}

Future<Json>? _loading;
Json _decodeData(String s) => jsonDecode(s) as Json;
Future<Json> get nativeData => _loading ??= rootBundle
    .loadString('assets/native.json')
    .then((s) => compute(_decodeData, s))
    .then((value) {
      _loading = SynchronousFuture(value);
      return value;
    });
DateTime chinaDay([DateTime? time]) {
  final d = (time ?? DateTime.now()).toUtc().add(const Duration(hours: 8));
  return DateTime.utc(d.year, d.month, d.day);
}

final autumnStart = DateTime.utc(2026, 8, 31);
bool knownTerm(Json r) =>
    (r['schoolYear'] == null ||
        r['schoolYear'] == '' ||
        r['schoolYear'] == '2026-2027') &&
    (r['semester'] == null || r['semester'] == 1);
int? teachingWeek(Json r, DateTime day) =>
    !knownTerm(r) ||
        day.isBefore(autumnStart) ||
        !day.isBefore(DateTime.utc(2027, 8, 31))
    ? null
    : day.difference(autumnStart).inDays ~/ 7 + 1;

/// Split school section lists at gaps. The agenda and the day sheet must
/// not imply that an unoccupied period between two classes is booked.
Iterable<({int start, int end})> consecutiveRanges(List<int> values) sync* {
  for (var index = 0; index < values.length;) {
    final first = values[index++];
    while (index < values.length && values[index] == values[index - 1] + 1) {
      index++;
    }
    yield (start: first, end: values[index - 1]);
  }
}

String formatNumberRanges(List<int> values) =>
    consecutiveRanges(values)
        .map((r) => r.start == r.end ? '${r.start}' : '${r.start}–${r.end}')
        .join('、');

class Lesson {
  final Json data;
  final List<int>? weeks, sections;
  Lesson(this.data)
    : weeks = parseWeeks(data['weeks']?.toString() ?? ''),
      sections = parseSections(data);
  String get name => data['name'] ?? '';
  String get place => data['location'] ?? '';
  // Keep the imported location intact for editing and syncing.
  static final _campusSuffix = RegExp(r'\s*[（(]\s*黄家湖(?:校区)?\s*[）)]\s*$');
  String get timetablePlace => place.replaceFirst(_campusSuffix, '').trim();
  int get day => data['day'] is int ? data['day'] : 0;
  bool get placed =>
      day >= 1 &&
      day <= 7 &&
      sections != null &&
      weeks != null &&
      weeks!.isNotEmpty;
  static List<int>? parseWeeks(String s) => scheduleWeeks(s);

  static List<int>? parseSections(Json d) {
    final s = d['sections'];
    if (s is String)
      return rangeList(
        s
            .replaceAll(RegExp(r'\s'), '')
            .replaceAll(RegExp('[，、]'), ',')
            .replaceAll(RegExp('[–—~～至]'), '-')
            .replaceFirst(RegExp(r'^第'), '')
            .replaceFirst(RegExp(r'节$'), ''),
        30,
      );
    if (d['start'] is! int) return null;
    final start = d['start'] as int,
        end = d['end'] ?? (start + (d['length'] ?? 1) - 1);
    return rangeList('$start-$end', 30);
  }
}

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

  List<ScheduledExam>? examSchedule;
  Future<Json>? _examRequest;
  List<ExamFilter> _examFilters = const [];
  List<ExamFilter> get examFilters => hasLocalAccess ? _examFilters : const [];
  int get examAccountRevision => _examAccount;

  bool isDefaultExamQuery(Json options) =>
      options.isEmpty ||
      (options.length == _examFilters.length &&
          _examFilters.every((item) => options[item.key] == item.value));
  DateTime? _lastExamRequest, _homeStartedAt;
  DateTime? get examSyncStartedAt => _homeStartedAt ?? _lastExamRequest;
  int _examAccount = 0;
  // These flags are deliberately separate from the presence of an encrypted
  // account. A cancelled login or a logout must never sign itself back in.
  bool _savedLoginPending = false;
  Future<void>? _recovery, _homeRefresh;
  Future<bool>? _loginRoute;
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
  bool _examFailed = false;
  bool get examFailed => _examFailed;
  Json? _defaultExamResult;
  Json? get currentExamResult {
    final last = _lastExamRequest;
    if (last == null ||
        !hasLocalAccess ||
        _restoredToken.isNotEmpty ||
        _examFailed ||
        _examRequest != null)
      return null;
    final elapsed = _now().difference(last);
    return !elapsed.isNegative && elapsed < const Duration(minutes: 15)
        ? _defaultExamResult
        : null;
  }

  void _forgetExams() {
    _examAccount++;
    _examRequest = null;
    _defaultExamResult = null;
    _lastExamRequest = null;
    _examFilters = const [];
    examSchedule = null;
    _examFailed = false;
  }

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
      _examRequest != null ||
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
    final checkExams =
        force ||
        _examFailed ||
        !recent(_lastExamRequest, const Duration(minutes: 15));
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
            if (checkExams && examSchedule == null) _examFailed = true;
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
    final pending = _examRequest;
    if (pending != null) return pending;
    final account = _examAccount;
    _lastExamRequest = _now();
    _examFailed = false;
    final request = _queryService(resource, options)
        .then((result) {
          if (result['rows'] is! List) throw const FormatException('考试安排读取失败');
          if (account == _examAccount) {
            final exams = readScheduledExams(result['rows']);
            if ((result['rows'] as List).isNotEmpty && exams.isEmpty) {
              throw const FormatException('考试安排缺少课程信息');
            }
            examSchedule = exams;
            _examFailed = false;
            _defaultExamResult = result;
            _lastExamRequest = _now();
            if (_homeRefresh == null) {
              _resetSyncBackoff();
            }
            _examFilters = ExamFilter.read(result['controls']);
          }
          return result;
        })
        .onError<Object>((error, trace) {
          if (account == _examAccount) {
            _examFailed = true;
            _lastSyncFailure = _now();
          }
          Error.throwWithStackTrace(error, trace);
        })
        .whenComplete(() {
          if (account == _examAccount) {
            _examRequest = null;
            notifyListeners();
          }
        });
    _examRequest = request;
    return request;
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
    if (response['result'] is! Json || response['state'] != 'complete') {
      throw const FormatException('学校查询尚未完成');
    }
    return response['result'] as Json;
  }

  bool localAvailable = false, localSaved = false;
  bool localVerified = false, unifiedVerified = false;
  String token = '', campus = 'huangjiahu';
  HomeLayout homeLayout = const HomeLayout();
  ({String id, String name, String filter})? laundryShop;
  List<LaundryFollow> _laundryFollows = [];
  List<LaundryFollow> get laundryFollows => List.unmodifiable(_laundryFollows);
  Future<void> _laundryFollowWrite = Future.value();
  final _laundryInventory = LaundryInventory();
  Future<void> _laundryInventoryWrite = Future.value();
  int expires = 0, savedUntil = 0;
  Json? schedule;
  List<Json>? gradeCourses;
  final _academicRequests = <(String, String?), Future<Json>>{};
  int _academicAccount = 0;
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
  Future<void> _restore() async {
    final revision = _scheduleRevision;
    final personal = _restorePersonalCourses();
    try {
      final raw = await platform.invokeMapMethod<String, dynamic>('restore');
      if (raw != null) {
        localAvailable = raw['localAvailable'] == true;
        localSaved = raw['localSaved'] == true;
        token = raw['token'] ?? '';
        if (token == 'local' && !localSaved) token = '';
        _savedLoginPending =
            localAvailable &&
            (localSaved ||
                raw['token'] == 'local' && raw['localReadFailed'] == true) &&
            token.isEmpty &&
            raw['pauseSchoolLogin'] != true;
        _scheduleCleared =
            raw['scheduleCleared'] == true || revision != _scheduleRevision;
        if (token == 'local') _courseOwner = await _storedOwner();
        _restoredToken = token;
        expires = raw['expires'] ?? 0;
        if (raw['campus'] == 'qingshan' || raw['campus'] == 'huangjiahu') {
          campus = raw['campus'];
        }
        homeLayout = HomeLayout.restore(
          raw['homeLayout'],
          raw['pinnedHomeTools'],
        );
        if (raw['laundryShopId'] case final String id when id.isNotEmpty) {
          if (raw['laundryShopName'] case final String name
              when name.isNotEmpty) {
            final filter = raw['laundryShopFilter'];
            laundryShop = (
              id: id,
              name: name,
              filter: filter is String ? filter : '',
            );
          }
        }
        if (raw['laundryFollows'] case final String encoded) {
          try {
            final values = jsonDecode(encoded);
            final seen = <String>{};
            if (values is List) {
              _laundryFollows = [
                for (final value in values)
                  if (LaundryFollow.fromJson(value) case final follow?)
                    if (seen.add(follow.id)) follow,
              ];
            }
          } on FormatException {
            // Other settings remain usable when this preference is malformed.
          }
        }
        if (raw['laundryInventory'] case final String encoded) {
          try {
            _laundryInventory.restore(jsonDecode(encoded));
          } on FormatException {
            // A damaged device catalog does not affect login or other settings.
          }
        }
        final cached = jsonDecode(raw['snapshot'] ?? 'null');
        final now = DateTime.now().millisecondsSinceEpoch;
        if (revision == _scheduleRevision &&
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
  }) async {
    laundryShop = (id: id, name: name, filter: filter);
    try {
      await platform.invokeMethod<void>('save', {
        'laundryShopId': id,
        'laundryShopName': name,
        'laundryShopFilter': filter,
      });
    } on Exception {
      return;
    }
  }

  Future<List<Json>> rememberLaundryDevices(
    String shopId,
    List<Json> available, {
    List<Json>? all,
  }) {
    final task = _laundryInventoryWrite.catchError((Object _) {}).then((
      _,
    ) async {
      final devices = _laundryInventory.observe(shopId, available, all: all);
      try {
        await platform.invokeMethod<void>('save', {
          'laundryInventory': jsonEncode(_laundryInventory.toJson()),
        });
      } on Exception {
        // Keep the fresh query usable; the in-memory catalog still survives refreshes.
      }
      return devices;
    });
    _laundryInventoryWrite = task.then((_) {});
    return task;
  }

  Future<void> addLaundryFollow(LaundryFollow follow) => _writeLaundryFollows(
    (items) =>
        items.any((item) => item.id == follow.id) ? items : [...items, follow],
  );

  Future<void> removeLaundryFollow(String id) => _writeLaundryFollows(
    (items) => items.where((item) => item.id != id).toList(),
  );

  Future<void> _writeLaundryFollows(
    List<LaundryFollow> Function(List<LaundryFollow>) change,
  ) {
    final task = _laundryFollowWrite.catchError((Object _) {}).then((_) async {
      final next = change(_laundryFollows);
      await platform.invokeMethod<void>('save', {
        'laundryFollows': jsonEncode(
          next.map((item) => item.toJson()).toList(),
        ),
      });
      _laundryFollows = next;
      notifyListeners();
    });
    _laundryFollowWrite = task;
    return task;
  }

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
      _forgetExams();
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
        if (!_retryStopped) _forgetExams();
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

/// Both timetable buttons resume a user-initiated sync once after sign-in.
/// The first query can discover an expired session even with a saved account.
Future<void> syncAcademicSchedule(
  BuildContext context,
  AcademicStore store,
) async {
  final previous = store.schedule;
  final revision = store.scheduleRevision;
  if (!store.needsLogin) {
    try {
      await store.academicResult('schedule');
      return;
    } on AcademicApiException catch (error) {
      if (error.code == 'cancelled') return;
      if (!store.needsLogin || !store.localAvailable) rethrow;
    }
  }
  if (!context.mounted ||
      !await requestAcademicLogin(context, store) ||
      !context.mounted ||
      revision != store.scheduleRevision) {
    return;
  }
  // Login may already have filled the timetable. Avoid a second fetch, and
  // allow an explicit sync following an intentional cache clear.
  if (store.schedule == null || identical(previous, store.schedule)) {
    await store.academicResult('schedule');
  }
}

/// Opens login above the caller so back and successful sign-in resume the task.
Future<bool> requestAcademicLogin(
  BuildContext context,
  AcademicStore store, {
  bool localOnly = false,
}) {
  bool ready() => localOnly ? store.hasLocalAccess : !store.needsLogin;
  final existing = store._loginRoute;
  if (existing != null) return existing.then((_) => ready());
  late final Future<bool> task;
  task =
      (() async {
        await store.init();
        if (store.canRecoverLocal) {
          try {
            await store.recoverSavedLogin();
          } on Exception {
            if (store.canRecoverLocal) {
              if (context.mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('暂时无法连接学校，请稍后重试')));
              }
              return false;
            }
          }
        }
        if (ready()) return true;
        if (!context.mounted || ModalRoute.of(context)?.isCurrent == false) {
          return false;
        }
        await Navigator.of(context).push(
          WikiRoute(
            AcademicQuery(store, 'login'),
            MediaQuery.disableAnimationsOf(context),
          ),
        );
        return ready();
      })().whenComplete(() {
        if (identical(store._loginRoute, task)) store._loginRoute = null;
      });
  return store._loginRoute = task;
}

class AcademicQuery extends StatefulWidget {
  final AcademicStore store;
  final String resource;
  final VoidCallback? onClose;
  final WidgetBuilder? manualGpa;
  final WikiPageMark? mark;
  const AcademicQuery(
    this.store,
    this.resource, {
    this.onClose,
    this.manualGpa,
    this.mark,
    super.key,
  });
  @override
  State<AcademicQuery> createState() => _QueryState();
}

class _QueryState extends State<AcademicQuery> with WidgetsBindingObserver {
  bool localForm = false, remoteMode = false;
  String pending = '', qr = '', message = '正在连接学校教务服务…';
  Uri? schoolLogin;
  bool schoolPortalOpen = false;
  DateTime? lastPoll;
  int until = 0, run = 0;
  bool busy = false, foreground = true, failed = false;
  bool loginRequired = false, promptedForLogin = false;
  FoundationProgress? waiting;
  List<Json>? grades;
  Timer? timer;
  AcademicStore get store => widget.store;

  void openManualGpa() => Navigator.of(context).push(
    WikiRoute(
      widget.manualGpa!(context),
      MediaQuery.disableAnimationsOf(context),
    ),
  );

  FoundationProgress phase(String label, {String? resource}) =>
      FoundationProgress(
        message: label,
        startedAt: waiting?.startedAt ?? DateTime.now(),
        activeCount: 1,
        resource: resource,
      );
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    begin();
  }

  void discard(String t) {
    if (t.isNotEmpty)
      unawaited(store.api('logout', t).then<void>((_) {}).catchError((_) {}));
  }

  Future<void> begin() async {
    final n = ++run;
    timer?.cancel();
    discard(pending);
    pending = '';
    lastPoll = null;
    setState(() {
      qr = '';
      schoolLogin = null;
      schoolPortalOpen = false;
      message = '正在连接学校教务服务…';
      failed = false;
      loginRequired = false;
      waiting = null;
      waiting = phase('正在恢复会话');
    });
    try {
      await store.init();
      if (!mounted || run != n) return;
      if (widget.resource == 'login' && store.localAvailable && !remoteMode) {
        setState(() => localForm = true);
        return;
      }
      if (widget.resource != 'login' && store.canRecoverLocal) {
        await store.recoverSavedLogin();
        if (!mounted || run != n) return;
      }
      if (!store.needsLogin && !(remoteMode && widget.resource == 'login')) {
        await query(n);
        return;
      }
      if (widget.resource != 'login') {
        setState(() {
          waiting = null;
          loginRequired = true;
          message = widget.resource == 'gpa' ? '登录后可使用已有成绩' : '登录学校账号后查看课程成绩。';
        });
        return;
      }
      setState(() => waiting = phase('正在登录统一认证', resource: 'login'));
      final d = await store.api('start', '');
      final t = d['sessionToken'] as String;
      if (!mounted || n != run) {
        discard(t);
        return;
      }
      pending = t;
      until = d['expiresAt'];
      if (d['state'] != 'waiting' && d['state'] != 'scanned') {
        throw FormatException(d['message'] ?? '请重新开始登录。');
      }
      final link = d['schoolLoginUrl'];
      final uri = link is String ? Uri.tryParse(link) : null;
      setState(() {
        waiting = null;
        qr = d['qr'] as String? ?? '';
        if (uri != null &&
            uri.scheme == 'https' &&
            uri.host == 'auth.wust.edu.cn' &&
            uri.path == '/authserver/qrCode/qrCodeLogin.do' &&
            uri.userInfo.isEmpty &&
            uri.port == 443) {
          schoolLogin = uri;
        }
        message = schoolLogin != null
            ? '请在学校认证页面完成登录。'
            : d['message'] ?? '使用另一台设备扫码，在学校页面确认登录。';
      });
      schedulePoll();
    } catch (e) {
      error(n, e);
      if (!mounted ||
          n != run ||
          promptedForLogin ||
          !loginRequired ||
          !store.localAvailable ||
          widget.resource == 'login' ||
          widget.resource == 'gpa' ||
          !store.needsLogin)
        return;
      promptedForLogin = true;
      if (await requestAcademicLogin(context, store) && mounted && n == run) {
        await begin();
      }
    }
  }

  bool hasCurrentLogin() {
    if (pending.isEmpty) return false;
    if (DateTime.now().millisecondsSinceEpoch >= until) {
      error(run, const FormatException('登录链接已过期，请重新生成。'));
      return false;
    }
    return true;
  }

  void openSchoolLogin() {
    if (schoolLogin == null || !hasCurrentLogin()) return;
    setState(() => schoolPortalOpen = true);
  }

  Future<void> openSchoolInBrowser() async {
    final uri = schoolLogin;
    if (uri == null || !hasCurrentLogin()) return;
    final n = run;
    var opened = false;
    try {
      opened =
          await platform.invokeMethod<bool>('external', uri.toString()) == true;
    } on PlatformException {
      opened = false;
    }
    if (!mounted || run != n || pending.isEmpty) return;
    setState(() {
      schoolPortalOpen = false;
      message = opened ? '在学校页面完成验证后切回应用。' : '无法打开浏览器，可使用二维码登录。';
    });
  }

  Future<void> openWechat() async {
    if (qr.isEmpty || !hasCurrentLogin()) return;
    await platform.invokeMethod<void>('wechat', {'qr': qr, 'mode': 'confirm'});
  }

  void error(int n, Object e) {
    if (!mounted || n != run) return;
    timer?.cancel();
    discard(pending);
    pending = '';
    setState(() {
      failed = true;
      waiting = null;
      final code = e is AcademicApiException ? e.code : null;
      loginRequired =
          AcademicStore.loginIssues.contains(code) ||
          e is AcademicApiException && e.status == 401 ||
          store.loginIssue != null;
      qr = '';
      schoolLogin = null;
      schoolPortalOpen = false;
      message = switch (code) {
        'credentials_rejected' => '账号或密码错误，请修改后重新登录',
        'password_expired' => '统一认证密码已过期，请修改后重新登录',
        _ => e is FormatException ? e.message : '无法连接教务服务，请重试。',
      };
    });
  }

  void schedulePoll([Duration delay = const Duration(milliseconds: 3100)]) {
    timer?.cancel();
    if (foreground && pending.isNotEmpty) timer = Timer(delay, poll);
  }

  Future<void> poll() async {
    if (busy || pending.isEmpty || !foreground) return;
    final now = DateTime.now();
    final previous = lastPoll;
    if (previous != null) {
      final wait =
          const Duration(milliseconds: 3100) - now.difference(previous);
      if (wait > Duration.zero) {
        schedulePoll(wait);
        return;
      }
    }
    final n = run;
    busy = true;
    try {
      if (DateTime.now().millisecondsSinceEpoch >= until)
        throw const FormatException('登录已过期，请重新生成。');
      lastPoll = now;
      final d = await store.api('poll', pending);
      if (!mounted || run != n) return;
      if (d['state'] == 'authenticated') {
        final t = pending;
        pending = '';
        setState(() {
          qr = '';
          schoolLogin = null;
          schoolPortalOpen = false;
          message = '已确认登录';
          waiting = null;
        });
        await store.remember(t, d['expiresAt']);
        unawaited(store.loadAcademicOverview());
        if (mounted && run == n) await query(n);
      } else if (d['state'] == 'waiting' || d['state'] == 'scanned') {
        final status = d['message'];
        if (d['state'] == 'scanned') {
          setState(() {
            if (status is String && status.isNotEmpty) message = status;
            waiting = phase('正在验证登录', resource: 'login');
          });
        }
        schedulePoll();
      } else {
        throw FormatException(d['message'] ?? '请重新登录。');
      }
    } catch (e) {
      error(n, e);
    } finally {
      busy = false;
    }
  }

  Future<void> query(int n, {bool refresh = false}) async {
    if (widget.resource == 'login') {
      if (mounted && run == n) {
        if (widget.onClose != null) {
          widget.onClose!();
        } else {
          Navigator.pop(context);
        }
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('教务登录成功')));
      }
      return;
    }
    final resource = widget.resource == 'gpa' ? 'grades' : widget.resource;
    final cached = store.gradeCourses;
    if (resource == 'grades' && cached != null && !refresh) {
      setState(() {
        grades = cached;
        message = '';
        waiting = null;
      });
      return;
    }
    setState(
      () => waiting = phase(
        '正在查询${schoolResourceLabel(resource)}',
        resource: resource,
      ),
    );
    final data = await store.academicResult(resource);
    if (!mounted || n != run) return;
    if (widget.resource == 'schedule') {
      Navigator.pop(context);
    } else {
      setState(() {
        grades = (data['courses'] as List).cast<Json>();
        message = '';
        waiting = null;
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    if (foreground) {
      timer?.cancel();
      poll();
    } else {
      timer?.cancel();
    }
  }

  @override
  void dispose() {
    run++;
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    discard(pending);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (localForm)
      return LocalAcademicLogin(
        store,
        mark: widget.mark,
        onClose: widget.onClose,
        onLegacy: () {
          setState(() {
            localForm = false;
            remoteMode = true;
          });
          begin();
        },
      );
    final portal = schoolPortalOpen ? schoolLogin : null;
    final entries = grades;
    if (entries != null && widget.resource == 'gpa') {
      return GradeSelection(
        entries,
        mark: widget.mark,
        onManual: widget.manualGpa == null ? null : openManualGpa,
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: WikiPageTitle(
          portal != null
              ? '学校统一认证'
              : widget.resource == 'login'
              ? '教务登录'
              : widget.resource == 'schedule'
              ? '同步课表'
              : widget.resource == 'gpa'
              ? '绩点计算'
              : '成绩查询',
          mark: widget.mark,
        ),
        leading: widget.onClose != null
            ? BackButton(onPressed: widget.onClose)
            : null,
        actions: [
          if (entries != null && widget.resource == 'grades') ...[
            IconButton(
              tooltip: '图表统计',
              icon: const Icon(Icons.bar_chart_rounded),
              onPressed: () {
                FocusScope.of(context).unfocus();
                Navigator.of(context).push(
                  WikiRoute(
                    GradeStatisticsPage(entries),
                    MediaQuery.disableAnimationsOf(context),
                  ),
                );
              },
            ),
            IconButton(
              tooltip: '刷新成绩',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: waiting == null
                  ? () async {
                      final n = run;
                      try {
                        await query(n, refresh: true);
                      } on Exception {
                        if (!mounted || n != run) return;
                        setState(() => waiting = null);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('成绩刷新失败，请重试')),
                        );
                      }
                    }
                  : null,
            ),
          ],
          if (portal != null)
            IconButton(
              tooltip: '用系统浏览器打开',
              onPressed: openSchoolInBrowser,
              icon: const Icon(Icons.open_in_browser),
            ),
          if (portal != null && qr.isNotEmpty)
            TextButton(
              onPressed: () => setState(() => schoolPortalOpen = false),
              child: const Text('使用二维码'),
            ),
        ],
      ),
      bottomNavigationBar: widget.manualGpa == null
          ? null
          : ManualGpaFooter(onPressed: openManualGpa),
      body: SafeArea(
        child: WikiPageWidth(
          maxWidth: portal != null
              ? double.infinity
              : entries == null
              ? WikiPageWidth.form
              : WikiPageWidth.results(context),
          child: portal != null
              ? Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SchoolOperationStatus(
                        store.foundation,
                        fallback: waiting,
                        resources: waiting == null ? const {} : null,
                      ),
                    ),
                    Expanded(
                      child: AndroidView(
                        viewType: 'wiki/school-portal',
                        creationParams: portal.toString(),
                        creationParamsCodec: const StandardMessageCodec(),
                      ),
                    ),
                  ],
                )
              : entries == null
              ? ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    SchoolOperationStatus(
                      store.foundation,
                      fallback: waiting,
                      resources: waiting == null ? const {} : null,
                      reserveSpace:
                          widget.resource == 'grades' ||
                          widget.resource == 'gpa',
                    ),
                    if (widget.resource == 'login' &&
                        store.localAvailable &&
                        remoteMode)
                      TextButton(
                        onPressed: () {
                          remoteMode = false;
                          begin();
                        },
                        child: const Text('账号密码自动登录'),
                      ),
                    if (schoolLogin != null) ...[
                      ContentReveal.grouped(
                        FilledButton.icon(
                          onPressed: openSchoolLogin,
                          icon: const Icon(Icons.lock_outline),
                          label: const ArchiveText('打开学校认证'),
                        ),
                      ),
                      TextButton(
                        onPressed: openSchoolInBrowser,
                        child: const Text('用系统浏览器打开'),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (qr.isNotEmpty) ...[
                      ContentReveal.grouped(
                        Center(
                          child: Image.memory(
                            base64Decode(qr.split(',').last),
                            width: 235,
                            height: 235,
                            semanticLabel: '学校统一认证登录二维码',
                          ),
                        ),
                        revision: qr,
                      ),
                      const SizedBox(height: 16),
                      const Center(child: Text('也可用另一台设备扫码')),
                      Center(
                        child: TextButton(
                          onPressed: openWechat,
                          child: const Text('用微信扫码'),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (waiting == null && message.isNotEmpty)
                      ContentReveal.grouped(
                        BlogPanel(
                          Row(
                            children: [
                              BlogIcon(
                                widget.resource == 'login'
                                    ? Icons.lock_outline
                                    : Icons.school_outlined,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ArchivePart(
                                  travel: const Offset(-5, 0),
                                  child: Text(message),
                                ),
                              ),
                            ],
                          ),
                        ),
                        revision: message,
                      ),
                    if (loginRequired && widget.resource != 'login')
                      FilledButton(
                        onPressed: () async {
                          if (await requestAcademicLogin(context, store) &&
                              mounted) {
                            await begin();
                          }
                        },
                        child: Text(failed ? '更新学校账号' : '学校统一认证'),
                      )
                    else if (failed)
                      TextButton(
                        onPressed: begin,
                        child: Text(
                          widget.resource == 'login' ? '重新开始登录' : '重新查询',
                        ),
                      ),
                  ],
                )
              : Column(
                  children: [
                    if (waiting != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: SchoolOperationStatus(
                          store.foundation,
                          fallback: waiting,
                          resources: waiting == null ? const {} : null,
                        ),
                      ),
                    Expanded(
                      child: GradeResults(
                        entries,
                        currentTerm: store.courseTerm,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
