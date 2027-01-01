import 'package:flutter/material.dart';

import 'academic/campus_source.dart';
import 'academic/login.dart' show requestAcademicLogin;
import 'academic/models.dart';
import 'archive_motion.dart';
import 'balanced_text.dart';
import 'blog_surface.dart';
import 'delayed_loading.dart';
import 'foundation/api.dart';
import 'foundation/progress.dart';
import 'responsive_layout.dart';
import 'school_operation_status.dart';
import 'school_service_privacy.dart' as privacy;
import 'school_service_result.dart' as service;
import 'services/device_actions.dart';
import 'services/form.dart';
import 'services/issue.dart';
import 'services/laundry_sections.dart';
import 'services/library.dart';
import 'services/plan_body.dart';
import 'services/plan_refresh.dart';
import 'services/records.dart';
import 'services/result_panel.dart';
import 'services/student_sections.dart';
import 'training_plan.dart';
import 'training_plan_cache.dart';
import 'wiki_motion.dart';

/// Renders the inner result returned by CampusServiceSource.queryService.
///
/// The store's cancellation is global. Only an in-flight query owned by this
/// page is cancelled on dispose; an idle parent never cancels its child page.
class FoundationServicePage extends StatefulWidget {
  const FoundationServicePage({
    required this.store,
    required this.resource,
    required this.title,
    this.options = const {},
    this.allPlans,
    this.mark,
    this.onLaundryShopSelected,
    this.returnAfterLaundryLogin = false,
    super.key,
  });

  final CampusServiceSource store;
  final String resource, title;
  final WidgetBuilder? allPlans;
  final WikiPageMark? mark;
  final ValueChanged<Json>? onLaundryShopSelected;
  final bool returnAfterLaundryLogin;
  final Map<String, dynamic> options;

  @override
  State<FoundationServicePage> createState() => _FoundationServicePageState();
}

class _FoundationServicePageState extends State<FoundationServicePage> {
  late String _resource = widget.resource, _title = widget.title;
  late Json _options = privacy.withoutSecrets(widget.options);
  service.ServiceResult? _result;
  TrainingPlan? _plan;
  final _form = ServiceForm();
  String? _error, _fileError;
  bool _requiresSchoolLogin = false, _promptedForLogin = false;
  SchoolPortal? _schoolLink;
  Uri? _noticeLogin;
  (String, Json)? _retry;
  bool _busy = false, _confirming = false, _childOpen = false;
  FoundationProgress? _waiting;
  String? _fileBusy;
  int _run = 0, _revision = 0;

  bool get _personalPlan =>
      widget.resource == 'training-plan' &&
      widget.allPlans != null &&
      widget.options.isEmpty;
  TrainingPlanCache? _boundCache;
  int? _resultAccount;
  bool _restoringPlan = false;

  void _accountChanged() {
    if (_personalPlan) {
      final current = widget.store.trainingPlanCache;
      if (identical(_boundCache, current)) return;
      final hadAccount = _boundCache != null;
      _boundCache = current;
      if (!hadAccount) return;
    } else if (_resultAccount == null ||
        _resultAccount == widget.store.accountRevision) {
      return;
    }
    // A different owner must not inherit the old page, even for one frame.
    ++_run;
    _form.clear();
    setState(() {
      _title = widget.title;
      _resultAccount = null;
      _fileBusy = null;
      _fileError = null;
      _schoolLink = null;
      _noticeLogin = null;
      _restoringPlan = false;
      _busy = false;
      _waiting = null;
      _result = null;
      _plan = null;
      _retry = null;
      _options = {};
      _requiresSchoolLogin = !widget.store.hasLocalAccess;
      _error = _requiresSchoolLogin
          ? '请登录学校统一认证'
          : _personalPlan
          ? null
          : '学校账号已切换，请重新查询。';
    });
    if (_personalPlan && _boundCache != null) _openPlan();
  }

  Future<void> _openPlan() async {
    final attempt = _run;
    _restoringPlan = true;
    if (!widget.store.initialized) await widget.store.init();
    if (!mounted || _run != attempt) return;
    final cache = _boundCache = widget.store.trainingPlanCache;
    if (cache != null && _plan == null) {
      final saved = await cache.restore();
      if (!mounted ||
          _run != attempt ||
          cache != widget.store.trainingPlanCache)
        return;
      if (saved != null) setState(() => _plan = saved);
    }
    _restoringPlan = false;
    await _query('training-plan', {});
  }

  Future<void> _refreshPlan() async {
    if (_locked) return;
    if (_requiresSchoolLogin &&
        (!await requestAcademicLogin(context, widget.store, localOnly: true) ||
            !mounted))
      return;
    await _query('training-plan', {});
  }

  bool get _locked =>
      _restoringPlan ||
      _busy ||
      _confirming ||
      _childOpen ||
      _fileBusy != null ||
      (_laundryHome && !widget.store.initialized && widget.options.isEmpty);
  bool get _laundryHome => widget.resource == 'laundry-shops';
  bool get _laundryAccountRoute =>
      const {'laundry-orders', 'laundry-order'}.contains(widget.resource);
  bool get _showLaundryLogin =>
      _laundryAccountRoute &&
      const {'laundry', 'laundry-sms', 'laundry-login'}.contains(_resource);

  @override
  void initState() {
    super.initState();
    if (_personalPlan) {
      _boundCache = widget.store.trainingPlanCache;
      _plan = _boundCache?.current;
    }
    if (SchoolResources.requiresSchoolLogin(widget.resource)) {
      widget.store.addListener(_accountChanged);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (_personalPlan) {
        await _openPlan();
        return;
      }
      if (_laundryHome &&
          widget.options.isEmpty &&
          widget.onLaundryShopSelected == null) {
        await widget.store.init();
        if (!mounted) return;
        final shop = widget.store.laundryShop;
        if (shop != null) {
          _showLaundry('laundry-devices', {
            'shopId': shop.id,
            'shopName': shop.name,
          });
          return;
        }
      }
      if (mounted) _query(widget.resource, Map.of(widget.options));
    });
  }

  void _showLaundry(String resource, Json options) {
    if (_locked) return;
    setState(() {
      _resource = resource;
      _options = options;
      _title = resource == 'laundry-devices' ? '空闲洗衣机' : '洗衣机';
      _result = null;
    });
    _query(resource, options);
  }

  Future<void> _query(String resource, Json options) async {
    if (!mounted || _locked) return;
    if (resource == 'laundry-sms' && options['action'] == 'send') {
      setState(() => _confirming = true);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('发送登录短信？'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('确认发送'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      setState(() => _confirming = false);
      if (confirmed != true) return;
    }
    final run = ++_run;
    final defaultPlan =
        _personalPlan && resource == 'training-plan' && options.isEmpty;
    final planRefresh = resource == 'training-plan'
        ? PlanRefresh(
            defaultPlan ? widget.store.trainingPlanCache : null,
            personal: defaultPlan,
            previous: _plan,
          )
        : null;
    final quiet = planRefresh?.quiet ?? false;
    final remembered = _form.retryOptions(resource, options);
    final secrets = _form.submittedSecrets(options);
    (String, Json)? laundryNext;
    _form.clearSecrets();
    void start() {
      _busy = true;
      _waiting = FoundationProgress(
        message: switch (resource) {
          'laundry-sms' => '正在发送验证码',
          'laundry-login' when options['action'] == 'login' => '正在登录胖乖',
          'laundry-orders' || 'laundry-order' => '正在查询洗衣订单',
          _ => '正在查询${schoolResourceLabel(resource)}',
        },
        resource: resource,
        startedAt: DateTime.now(),
        activeCount: 1,
      );
      if (!quiet) _error = null;
      _requiresSchoolLogin = false;
      _schoolLink = null;
      _noticeLogin = null;
      _fileError = null;
      _retry = (resource, remembered);
    }

    if (quiet) {
      start();
    } else {
      setState(start);
    }
    try {
      final result = await widget.store.queryService(
        resource,
        options: options,
      );
      if (!mounted || run != _run) return;
      final safe = _form.validateAndRedact(result, secrets);
      final accepted = planRefresh?.accept(
        safe,
        activeCache: defaultPlan ? widget.store.trainingPlanCache : null,
        hadError: _error != null,
        previousData: _result?.data,
      );
      if (planRefresh != null && accepted == null) {
        _retry = null;
        return;
      }
      _form.replace(safe);
      setState(() {
        _resource = resource;
        _options = _form.safeOptions(remembered);
        _plan = accepted?.plan;
        _error = null;
        _title = switch (resource) {
          'training-plan' when widget.allPlans != null => '我的培养方案',
          'shuttle' => '校车',
          'laundry-devices' when safe['availableDevices'] is List => '空闲洗衣机',
          'laundry-shops' when safe['shops'] is List =>
            widget.onLaundryShopSelected == null ? '洗衣机' : widget.title,
          'laundry-orders' => '我的洗衣',
          'laundry-order' => '洗衣订单详情',
          'laundry' ||
          'laundry-sms' ||
          'laundry-login' when _laundryAccountRoute => '胖乖登录',
          _ =>
            service.text(safe['title']).isEmpty
                ? _title
                : service.text(safe['title']),
        };
        _result = service.ServiceResult(accepted?.data ?? safe, _title);
        _resultAccount = SchoolResources.requiresSchoolLogin(resource)
            ? widget.store.accountRevision
            : null;
        _retry = null;
        _revision++;
      });
      if (_laundryAccountRoute && resource == 'laundry-login') {
        if (widget.returnAfterLaundryLogin && options['action'] == 'login') {
          Navigator.of(context).pop(true);
        } else {
          laundryNext = switch (options['action']) {
            'login' => ('laundry-orders', <String, dynamic>{}),
            'clear' => ('laundry', <String, dynamic>{}),
            _ => null,
          };
        }
      }
    } catch (error) {
      if (!mounted || run != _run) return;
      final issue = ServiceIssue.describe(
        error,
        resource,
        options,
        secrets,
        laundryAccountRoute: _laundryAccountRoute,
        hasLoginIssue: widget.store.loginIssue != null,
      );
      setState(() {
        if (issue.returnToLaundryLogin) {
          laundryNext = ('laundry', <String, dynamic>{});
          _result = null;
        }
        _requiresSchoolLogin = issue.needsLogin;
        _error = issue.message;
        _schoolLink = issue.portal;
        _noticeLogin = issue.notice;
      });
    } finally {
      secrets.clear();
      if (mounted && run == _run) {
        void finish() {
          _busy = false;
          _waiting = null;
        }

        if (quiet) {
          finish();
        } else {
          setState(finish);
        }
      }
    }
    if (mounted &&
        run == _run &&
        !quiet &&
        _requiresSchoolLogin &&
        widget.store.localAvailable &&
        !widget.store.hasLocalAccess &&
        !_promptedForLogin) {
      _promptedForLogin = true;
      if (await requestAcademicLogin(context, widget.store, localOnly: true) &&
          mounted &&
          run == _run) {
        await _query(resource, remembered);
      }
      return;
    }
    final next = laundryNext;
    if (mounted && run == _run && next != null) {
      await _query(next.$1, next.$2);
    }
  }

  Future<void> _refresh() => _query(_resource, {
    ..._form.withInputs(_options),
    if (_resource == 'laundry-order') 'refresh': true,
  });

  void _cancel() {
    if (!_busy) return;
    _run++;
    widget.store.cancelServiceQuery();
    _form.clearSecrets();
    setState(() {
      _busy = false;
      _waiting = null;
      _error = '操作已取消';
    });
  }

  Future<void> _act(Json action, {bool row = false, String? title}) async {
    if (_locked) return;
    final target = service.text(action['resource']);
    if (target.isEmpty) return;
    final fixed = service.record(action['options']);
    final options = row
        ? fixed
        : {..._form.withInputs(target == _resource ? _options : {}), ...fixed};
    final hasSecret = _form.submittedSecrets(options).isNotEmpty;
    if (target == _resource ||
        hasSecret ||
        target == 'laundry-sms' ||
        target == 'laundry-login') {
      await _query(target, options);
      return;
    }
    _form.clearSecrets();
    setState(() => _childOpen = true);
    try {
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => FoundationServicePage(
            store: widget.store,
            resource: target,
            title: title ?? service.text(action['label']),
            options: options,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _childOpen = false);
    }
  }

  Future<void> _file(Json file, String operation) async {
    if (_locked) return;
    final name = service.text(file['name']);
    setState(() {
      _fileBusy = name;
      _fileError = null;
    });
    final run = _run;
    final error = await serviceFileError(file, operation);
    if (!mounted || run != _run) return;
    setState(() {
      _fileBusy = null;
      _fileError = error;
    });
    if (error == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(operation == 'openPdf' ? '已交给 PDF 阅读器。' : '文件已导出。'),
        ),
      );
    }
  }

  @override
  void dispose() {
    widget.store.removeListener(_accountChanged);
    _run++;
    if (_busy) widget.store.cancelServiceQuery();
    _form.clear();
    super.dispose();
  }

  void _openSchoolPortal(Object entry, String address) =>
      openServicePortal(context, _title, entry, address);

  ServiceControls get _controls =>
      ServiceControls(_form, locked: _locked, act: _act, refresh: _refresh);

  List<Widget>? _campusSections(
    Json? result,
    List<Json> rows,
    List<Json> actions,
  ) {
    if (result == null) return null;
    final pagination = actions
        .where((action) => const {'上一页', '下一页'}.contains(action['label']))
        .toList();
    Widget paging() => Align(
      alignment: AlignmentDirectional.centerEnd,
      child: Wrap(
        spacing: 8,
        children: [
          for (final action in pagination)
            TextButton(
              onPressed: _locked ? null : () => _act(action),
              child: ArchiveText(service.text(action['label'])),
            ),
        ],
      ),
    );
    if (_resource == 'library' || _resource.startsWith('library-')) {
      return librarySections(
        _resource,
        result,
        options: _options,
        onAction: _act,
        pagination: pagination.isEmpty ? null : paging(),
      );
    }
    if (!_resource.startsWith('laundry')) return null;
    return laundrySections(
      context,
      _resource,
      result,
      rows,
      options: _options,
      controls: _controls,
      preferences: widget.store.laundryPreferences,
      isHome: _laundryHome,
      showLogin: _showLaundryLogin,
      onShopSelected: widget.onLaundryShopSelected,
      openShop: _showLaundry,
      pagination: pagination.isEmpty ? null : paging(),
      query: _query,
      error: _error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final view = _result;
    final result = view?.data;
    final rows = view == null || _plan != null ? <Json>[] : view.rows;
    final controls = view?.controls ?? const <Json>[];
    final actions = view?.actions ?? const <Json>[];
    final campusSections = _campusSections(result, rows, actions);
    final studentSections = buildStudentSections(
      context,
      _resource,
      result,
      rows,
    );
    final libraryMenu = _resource == 'library' && campusSections != null
        ? actions
              .where((action) => action['resource'] != 'library-loans')
              .toList()
        : const <Json>[];
    final notices = _resource == 'notices';
    final noticeDetail = _resource == 'notice-detail';
    final headline = _title == '通知详情' ? widget.title : _title;
    final schoolLink = _schoolLink;
    final noticeLogin = _noticeLogin;
    final sourceAction =
        notices &&
            controls.length == 1 &&
            controls.single['key'] == 'source' &&
            controls.single['type'] == 'select'
        ? actions.where((action) => action['label'] == '查询来源首页').firstOrNull
        : null;
    final formActions = notices
        ? actions.where((action) => !pagingLabels.contains(action['label']))
        : actions.where(
            (action) =>
                _resource != 'laundry' || action['resource'] != 'laundry-shops',
          );
    final personalReader = _personalPlan && _options.isEmpty && _plan != null;
    final plan =
        _resource == 'training-plan' && (personalReader || _error == null)
        ? _plan
        : null;
    final body = view == null || plan != null ? '' : view.body;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: widget.allPlans != null ? 0 : null,
        title: widget.allPlans != null
            ? FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: WikiPageTitle(
                    _title,
                    mark: MediaQuery.sizeOf(context).width < 390
                        ? null
                        : widget.mark,
                  ),
                ),
              )
            : WikiPageTitle(noticeDetail ? '通知详情' : _title, mark: widget.mark),
        actions: [
          if (widget.allPlans case final builder?)
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.15,
              child: TextButton(
                key: const ValueKey('all-training-plans'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                onPressed: () =>
                    Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: builder)),
                child: const Text('所有培养方案', maxLines: 1),
              ),
            ),
          if (widget.onLaundryShopSelected == null &&
              const {'laundry-shops', 'laundry-devices'}.contains(_resource))
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6),
              ),
              onPressed: _locked
                  ? null
                  : () => _act({'resource': 'laundry-orders', 'label': '我的洗衣'}),
              child: const Text('我的洗衣'),
            ),
          if (_laundryHome && _resource == 'laundry-devices')
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6),
              ),
              onPressed: _locked
                  ? null
                  : () => _showLaundry('laundry-shops', Map.of(widget.options)),
              child: const Text('更换地点'),
            ),
          if (_resource == 'laundry-orders' && result != null && _error == null)
            PopupMenuButton<String>(
              popUpAnimationStyle: WikiMotion.menuStyle(context),
              tooltip: '胖乖账号',
              enabled: !_locked,
              onSelected: (_) => _query('laundry-login', {'action': 'clear'}),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'logout', child: Text('退出胖乖账号')),
              ],
            ),
          if (libraryMenu.isNotEmpty)
            PopupMenuButton<Json>(
              popUpAnimationStyle: WikiMotion.menuStyle(context),
              tooltip: '更多图书馆服务',
              enabled: !_locked,
              onSelected: _act,
              itemBuilder: (_) => [
                for (final action in libraryMenu)
                  PopupMenuItem(
                    value: action,
                    child: Text(service.text(action['label'])),
                  ),
              ],
            ),
          if (personalReader)
            IconButton(
              tooltip: _error == null
                  ? '刷新'
                  : _requiresSchoolLogin
                  ? '本机保存的方案，点按登录更新'
                  : '本机保存的方案，点按重试',
              onPressed: _refreshPlan,
              icon: Icon(
                _error == null ? Icons.refresh : Icons.cloud_off_outlined,
              ),
            )
          else
            IconButton(
              tooltip: '刷新',
              onPressed: _locked || _requiresSchoolLogin ? null : _refresh,
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: plan != null
          ? planBody(
              plan,
              readerKey: personalReader
                  ? ObjectKey(_boundCache)
                  : ValueKey(_revision),
              view: view,
              buttons: _controls,
              onFile: _file,
              fileError: _fileError,
            )
          : SafeArea(
              top: false,
              bottom: false,
              child: WikiPageWidth(
                maxWidth: _showLaundryLogin
                    ? WikiPageWidth.form
                    : noticeDetail || (body.isNotEmpty && rows.isEmpty)
                    ? WikiPageWidth.reading
                    : WikiPageWidth.results(context),
                child: ArchiveBatch(
                  revision: _revision,
                  child: RefreshIndicator(
                    onRefresh: _refresh,
                    notificationPredicate: (notice) =>
                        !_requiresSchoolLogin && notice.depth == 0,
                    child: ListView(
                      key: notices
                          ? ValueKey((_options['source'], _options['url']))
                          : _laundryHome
                          ? ValueKey(_resource)
                          : null,
                      padding: EdgeInsets.fromLTRB(
                        16,
                        16,
                        16,
                        16 + MediaQuery.paddingOf(context).bottom,
                      ),
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SchoolOperationStatus(
                          widget.store.foundation,
                          fallback: _waiting,
                          resources: _waiting == null ? const {} : null,
                          cancelLabel: '取消查询',
                          onCancel: _busy ? _cancel : null,
                        ),
                        if (noticeDetail &&
                            headline.isNotEmpty &&
                            headline != '通知详情' &&
                            body.trimLeft().split('\n').first.trimRight() !=
                                headline)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
                            child: Semantics(
                              header: true,
                              child: BalancedText(
                                headline,
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(
                                      height: 1.4,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ),
                          ),
                        if (_error != null)
                          servicePanel([
                            Text(
                              _error!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                            if (_requiresSchoolLogin ||
                                (SchoolResources.academicResources.contains(
                                      _resource,
                                    ) &&
                                    widget.store.token != 'local'))
                              TextButton(
                                onPressed: _locked
                                    ? null
                                    : () async {
                                        if (await requestAcademicLogin(
                                              context,
                                              widget.store,
                                              localOnly: true,
                                            ) &&
                                            mounted) {
                                          final retry = _retry;
                                          if (retry != null) {
                                            await _query(retry.$1, retry.$2);
                                          } else {
                                            await _refresh();
                                          }
                                        }
                                      },
                                child: const Text('学校统一认证'),
                              ),
                            if (noticeLogin != null)
                              FilledButton.icon(
                                onPressed: _locked
                                    ? null
                                    : () => _openSchoolPortal({
                                        'notice': noticeLogin.toString(),
                                      }, noticeLogin.toString()),
                                icon: const Icon(Icons.login_rounded),
                                label: const Text('登录查看原文'),
                              )
                            else if (schoolLink != null)
                              FilledButton.icon(
                                onPressed: _locked
                                    ? null
                                    : () => _openSchoolPortal(
                                        schoolLink.key,
                                        schoolLink.url,
                                      ),
                                icon: const Icon(Icons.login_rounded),
                                label: Text(schoolLink.button),
                              )
                            else if (!_requiresSchoolLogin &&
                                !_showLaundryLogin)
                              TextButton(
                                onPressed: _locked
                                    ? null
                                    : () {
                                        final retry = _retry;
                                        if (retry != null) {
                                          _query(retry.$1, retry.$2);
                                        } else {
                                          _refresh();
                                        }
                                      },
                                child: const Text('重试查询'),
                              ),
                          ]),
                        if (sourceAction != null)
                          _controls.field(
                            controls.single,
                            onSelect: () => _act(sourceAction),
                          )
                        else if (campusSections == null &&
                            studentSections == null &&
                            (controls.isNotEmpty || formActions.isNotEmpty))
                          servicePanel([
                            for (final control in controls)
                              _controls.field(control),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                if (controls.isNotEmpty && actions.isEmpty)
                                  FilledButton(
                                    onPressed: _locked ? null : _refresh,
                                    child: const Text('查询'),
                                  ),
                                for (final action in formActions)
                                  OutlinedButton(
                                    onPressed: _locked
                                        ? null
                                        : () => _act(action),
                                    child: Text(service.text(action['label'])),
                                  ),
                              ],
                            ),
                          ]),
                        // Leave the current, disabled results in place during
                        // refresh. The progress widget already debounces fast calls.
                        if ((_error == null || _showLaundryLogin) &&
                            campusSections != null)
                          ...campusSections
                        else if (_error == null && studentSections != null)
                          Column(
                            children: [
                              for (final (index, section)
                                  in studentSections.indexed)
                                ArchivePart.staggered(index, child: section),
                            ],
                          )
                        else if (_error == null && view != null)
                          ...resultRecords(
                            context,
                            view,
                            title: _title,
                            resource: _resource,
                            buttons: _controls,
                            onPortal: _openSchoolPortal,
                            onFile: _file,
                          ),
                        if (_fileBusy != null)
                          const DelayedLoading(
                            child: LinearProgressIndicator(),
                          ),
                        if (_fileError != null)
                          servicePanel([Text(_fileError!)]),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
