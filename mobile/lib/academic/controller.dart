import 'dart:async';

import '../exam_schedule.dart';
import '../foundation/api.dart';
import '../foundation/progress.dart';
import '../home_layout.dart';
import '../laundry_follow.dart';
import '../native_channel.dart';
import '../personal_schedule.dart';
import 'campus_source.dart';
import 'dashboard_source.dart';
import 'exam_cache.dart';
import 'exam_query_source.dart';
import 'laundry_preferences.dart';
import 'lesson_source.dart';
import 'models.dart';
import 'personal_timetable.dart';
import 'results.dart';
import 'schedule_cache.dart';
import 'session.dart';

class AcademicController extends SchoolSession
    implements
        WeekSource,
        GradesSource,
        ExamQuerySource,
        LaundrySource,
        ProfileSource,
        HomeSource {
  AcademicController({required super.foundation, super.now});

  // Foundation cancels all transports together. A departing page can detach
  // from a shared operation, but must not abort another page's authentication.
  @override
  void cancelServiceQuery() {
    final activity = switch (foundation) {
      FoundationProgressSource source =>
        source.currentProgress?.activeCount ?? 0,
      _ => 0,
    };
    if (_homeRefresh != null || sessionBusy || _results.busy || activity > 1)
      return;
    cancelLocal();
  }

  late final _exams = ExamCache(clock);
  @override
  List<ScheduledExam>? get examSchedule => _exams.schedule;
  set examSchedule(List<ScheduledExam>? value) => _exams.schedule = value;
  @override
  List<ExamFilter> get examFilters =>
      hasLocalAccess ? _exams.filters : const [];
  @override
  int get examAccountRevision => _exams.revision;
  @override
  bool isDefaultExamQuery(Json options) => _exams.matches(options);
  DateTime? _homeStartedAt;
  @override
  DateTime? get examSyncStartedAt => _homeStartedAt ?? _exams.lastRequest;
  @override
  bool get examFailed => _exams.failed;
  Json? get currentExamResult =>
      hasLocalAccess && !sessionNeedsCheck ? _exams.current : null;

  Future<void>? _homeRefresh;
  late final _schedule = ScheduleCache(clock);

  bool _canFillSchedule({bool force = false}) =>
      _schedule.canFill(pending: _results.syncingSchedule, force: force);

  int _autoFailures = 0;
  DateTime? _lastSyncFailure;
  bool _syncCancelled = false;

  void _resetSyncBackoff() {
    _autoFailures = 0;
    _lastSyncFailure = null;
    _syncCancelled = false;
  }

  @override
  bool get canSyncExams => hasLocalAccess || canRecoverLocal;
  @override
  bool get syncingExams =>
      _exams.loading ||
      (_homeRefresh != null && examSchedule == null && canSyncExams);
  @override
  bool get syncingSchedule =>
      _results.syncingSchedule ||
      (_homeRefresh != null && _schedule.due && schedule == null);
  // The dashboard, countdown and foreground listener share one recovery.
  // A query page can join the same inspect and default exam requests.
  @override
  Future<void> ensureExamSchedule({bool resume = false, bool force = false}) {
    final current = _homeRefresh;
    if (current != null) return current;
    if (!initialized || !canSyncExams || retryStopped) return Future.value();
    final now = clock();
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
        !recent(lastSessionCheck, const Duration(minutes: 2));
    final checkExams = force || _exams.failed || !_exams.recent(now);
    bool checkSchedule() => _schedule.due && _canFillSchedule(force: force);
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
            if (checkSession || sessionNeedsCheck) {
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
            _lastSyncFailure = clock();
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

  @override
  Future<Json> queryService(String resource, {Json options = const {}}) {
    if (SchoolResources.requiresSchoolLogin(resource) && initialized) {
      if (canRecoverLocal) {
        return recoverSavedLogin().then((_) {
          if (!hasLocalAccess) throw loginError();
          return queryService(resource, options: options);
        });
      }
      if (!hasLocalAccess) return Future.error(loginError());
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
          _lastSyncFailure = clock();
        } else if (_homeRefresh == null) {
          _resetSyncBackoff();
        }
        notifyListeners();
      },
    );
  }

  Future<Json> _queryService(String resource, Json options) async {
    final account = accountRevision;
    if (token == 'local' &&
        SchoolResources.academicResources.contains(resource) &&
        sessionNeedsCheck) {
      await checkRestoredSession(token);
    }
    if (account != accountRevision) {
      throw const AcademicApiException('学校账号已切换', 0, code: 'cancelled');
    }
    final response = await sendLocal({
      'action': 'query',
      'resource': resource,
      'options': options,
    });
    if (account != accountRevision) {
      throw const AcademicApiException('学校账号已切换', 0, code: 'cancelled');
    }
    if (response['result'] is! Json || response['state'] != 'complete') {
      throw const FormatException('学校查询尚未完成');
    }
    return response['result'] as Json;
  }

  @override
  String campus = 'huangjiahu';
  @override
  HomeLayout homeLayout = const HomeLayout();
  late final _laundry = LaundryPreferences(
    (data) => platform.invokeMethod<void>('save', data),
    notifyListeners,
  );
  @override
  LaundryPreferences get laundryPreferences => _laundry;
  @override
  LaundryShop? get laundryShop => _laundry.shop;
  set laundryShop(LaundryShop? value) => _laundry.shop = value;
  @override
  List<LaundryFollow> get laundryFollows => _laundry.follows;

  int get savedUntil => _schedule.savedUntil;
  set savedUntil(int value) => _schedule.savedUntil = value;
  @override
  Json? get schedule => _schedule.schedule;
  set schedule(Json? value) => _schedule.schedule = value;
  late final _results = AcademicResults(_schedule, clock, notifyListeners);
  @override
  List<Json>? get gradeCourses => _results.grades;
  set gradeCourses(List<Json>? value) => _results.grades = value;
  @override
  int get scheduleRevision => _schedule.revision;
  @override
  List<Lesson> get lessons => _schedule.lessons;
  set lessons(List<Lesson> value) => _schedule.lessons = value;
  late final _personal = PersonalTimetable(
    () => platform.invokeMethod<String>('loadPersonalSchedule'),
    (encoded) => platform.invokeMethod<void>('savePersonalSchedule', encoded),
    notifyListeners,
  );

  @override
  String get courseTerm => _personal.courseTerm;
  @override
  DateTime? mondayForTerm(String term) => _personal.mondayFor(term);
  @override
  List<Lesson> personalLessonsForTerm(String term) =>
      _personal.lessonsFor(courseOwner, term: term);
  @override
  DateTime? get courseTermMonday => _personal.courseTermMonday;
  @override
  DateTime? courseWeekStart(int week) => _personal.courseWeekStart(week);
  @override
  int? courseWeekOn(DateTime date) => _personal.courseWeekOn(date);
  @override
  List<Lesson> get displayedLessons => [
    ...lessons,
    ..._personal.lessonsFor(courseOwner),
  ];

  @override
  Future<void> savePersonalCourse(
    PersonalCourse course, {
    required DateTime monday,
  }) => _personal.savePersonalCourse(
    course,
    monday: monday,
    courseOwner: courseOwner,
  );

  Future<void>? _initializing;
  @override
  Future<void> init() => _initializing ??= _restore();

  Future<void> _restore() async {
    final account = accountRevision;
    final revision = scheduleRevision;
    final personal = _personal.restore();
    try {
      final raw = await platform.invokeMapMethod<String, dynamic>('restore');
      if (raw != null) {
        localAvailable = raw['localAvailable'] == true;
        await restoreSession(raw, account);
        if (account == accountRevision) {
          _schedule.cleared =
              raw['scheduleCleared'] == true || revision != scheduleRevision;
        }
        if (raw['campus'] == 'qingshan' || raw['campus'] == 'huangjiahu') {
          campus = raw['campus'];
        }
        homeLayout = HomeLayout.restore(
          raw['homeLayout'],
          raw['pinnedHomeTools'],
        );
        _laundry.restore(raw);
        if (account == accountRevision &&
            revision == scheduleRevision &&
            _schedule.restore(
              raw['snapshot'],
              DateTime.now().millisecondsSinceEpoch,
            )) {
          _personal.useTerm(schedule!);
        }
      }
    } on Exception {
      /* No usable previous cache. */
    }
    await personal;
    _schedule.due = canSyncExams && schedule == null && !_schedule.cleared;
    initialized = true;
    notifyListeners();
  }

  void acceptCache(Json data, int until) {
    _schedule.accept(data, until);
    _personal.useTerm(data);
  }

  void expire() {
    if (schedule != null &&
        DateTime.now().millisecondsSinceEpoch >= savedUntil) {
      schedule = null;
      lessons = [];
      _schedule.due = canSyncExams && !_schedule.cleared;
      notifyListeners();
    }
  }

  @override
  Future<void> saveCampus(String value) async {
    campus = value;
    notifyListeners();
    await platform.invokeMethod('save', {'campus': value});
  }

  @override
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

  @override
  Future<List<Json>> rememberLaundryDevices(
    String shopId,
    List<Json> available, {
    List<Json>? all,
  }) => _laundry.rememberLaundryDevices(shopId, available, all: all);

  @override
  Future<void> addLaundryFollow(LaundryFollow follow) =>
      _laundry.addLaundryFollow(follow);

  @override
  Future<void> removeLaundryFollow(String id) =>
      _laundry.removeLaundryFollow(id);

  Future<void> saveSchedule(Json data) async {
    final payload = _schedule.save(data, DateTime.now().millisecondsSinceEpoch);
    _personal.useTerm(data);
    final write = platform.invokeMethod('save', payload);
    notifyListeners();
    await write;
  }

  @override
  Future<void> clearSchedule() async {
    _results.clearScheduleRequests();
    final write = platform.invokeMethod('save', _schedule.clear());
    notifyListeners();
    await write;
  }

  @override
  void clearPrivateResults() => _exams.clear();

  @override
  Json sessionPreferences({required bool switched, required bool recovering}) {
    _resetSyncBackoff();
    _schedule.lastAttempt = null;
    if (!recovering) {
      _homeRefresh = null;
      _homeStartedAt = null;
      _schedule.due = false;
      if (switched) _schedule.cleared = false;
    }
    if (switched) {
      _results.switchAccount();
      _schedule.reset();
      _personal.forgetTerm();
    }
    if (token == 'local') {
      // A successful login does not imply that the timetable is available.
      _schedule.due = !_schedule.cleared && schedule == null;
    }
    return {
      if (switched) 'snapshot': '',
      if (switched) 'scheduleCleared': _schedule.cleared,
    };
  }

  @override
  Future<void> loadAcademicOverview() async {
    final account = accountRevision;
    for (final resource in ['schedule', 'grades']) {
      if (account != accountRevision || needsLogin || retryStopped) return;
      if (resource == 'schedule' && !_canFillSchedule()) continue;
      if (resource == 'grades' && gradeCourses != null) return;
      try {
        await academicResult(resource);
      } on Exception {
        // Each resource has its own retry entry.
      }
    }
  }

  @override
  Future<Json> academicResult(String resource, {String? scheduleTerm}) {
    assert(scheduleTerm == null || resource == 'schedule');
    if (canRecoverLocal) {
      return recoverSavedLogin().then((_) {
        if (!hasLocalAccess) throw loginError();
        return academicResult(resource, scheduleTerm: scheduleTerm);
      });
    }
    if (token == 'local' && loginIssue != null)
      return Future.error(loginError());
    final bearer = token;
    final account = accountRevision;
    return _results.load(
      resource,
      term: scheduleTerm,
      saveSchedule: saveSchedule,
      query: () async {
        if (scheduleTerm == null)
          return api('query', bearer, resource: resource);
        if (sessionNeedsCheck) {
          await checkRestoredSession(bearer);
          if (account != accountRevision)
            throw const FormatException('学校账号已切换');
        }
        return sendAcademic({
          'action': 'query',
          'resource': 'schedule',
          if (bearer == 'local')
            'options': {'termID': scheduleTerm}
          else
            'term': scheduleTerm,
        }, bearer);
      },
    );
  }
}
