import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'academic.dart';
import 'archive_motion.dart';
import 'balanced_text.dart';
import 'blog_surface.dart';
import 'campus_service_views.dart';
import 'delayed_loading.dart';
import 'foundation/campus_parsers.dart'
    show isNoticeArticle, isUniversityURL, shuttleDirection;
import 'foundation/client.dart';
import 'foundation/progress.dart';
import 'major_progress.dart';
import 'responsive_layout.dart';
import 'school_operation_status.dart';
import 'school_service_privacy.dart' as privacy;
import 'school_service_result.dart' as service;
import 'training_plan.dart';
import 'training_plan_cache.dart';
import 'training_plan_view.dart';
import 'wiki_motion.dart';
import 'wiki_page.dart';

enum _SchoolService {
  library(
    'library',
    '打开我的图书馆',
    'https://libsys.wust.edu.cn/space/reader/readerHome',
  ),
  shuttle('shuttle', '打开学校信息门户', 'https://portal.wust.edu.cn/'),
  secondClass(
    'second-class',
    '打开学校第二课堂',
    'https://xg.wust.edu.cn/xsfw/sys/dektapp/*default/index.do',
  );

  const _SchoolService(this.key, this.button, this.url);
  final String key, button, url;
}

/// Renders the inner result returned by AcademicStore.queryService.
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

  final AcademicStore store;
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
  final _inputs = <String, TextEditingController>{};
  final _secretKeys = <String>{};
  String? _error, _fileError;
  bool _requiresSchoolLogin = false, _promptedForLogin = false;
  _SchoolService? _schoolLink;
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
    _disposeInputs();
    setState(() {
      _title = widget.title;
      _resultAccount = null;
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
    if (DartFoundationClient.requiresSchoolLogin(widget.resource)) {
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

  void _clearSecrets() {
    for (final key in _secretKeys) {
      _inputs[key]?.clear();
    }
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
    final cache = defaultPlan ? widget.store.trainingPlanCache : null;
    final cacheRequest = cache?.begin();
    final quiet = defaultPlan && _plan?.isEmpty == false;
    final remembered = privacy.retryOptions(resource, options, _secretKeys);
    final secrets = privacy.submittedSecrets(options, _secretKeys);
    (String, Json)? laundryNext;
    _clearSecrets();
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
      service.validate(result);
      final safe = privacy.redactResult(result, secrets, _secretKeys);
      service.validate(safe);
      TrainingPlan? nextPlan;
      if (resource == 'training-plan') {
        final parsed = TrainingPlan.fromResult(safe);
        if (!parsed.isEmpty &&
            (parsed.courses.isNotEmpty || safe['blocks'] is List)) {
          nextPlan = parsed;
        }
        if (defaultPlan) {
          final activeCache = widget.store.trainingPlanCache;
          if (cache != null &&
              (cache != activeCache || !cache.latest(cacheRequest!)))
            return;
          if (TrainingPlanCache.canSave(nextPlan) && activeCache != null) {
            nextPlan = activeCache.accept(
              cacheRequest ?? activeCache.begin(),
              nextPlan!,
            );
          } else if (quiet && TrainingPlanCache.canSave(_plan)) {
            // Empty and directory-only replies cannot replace a full document.
            throw const FormatException('未收到完整的课程设置总表');
          }
          if (quiet &&
              _error == null &&
              identical(nextPlan, _plan) &&
              !_planHasExtras(safe) &&
              !_planHasExtras(_result?.data)) {
            _retry = null;
            return;
          }
        }
      }
      _disposeInputs();
      for (final control in service.records(safe['controls'])) {
        final key = service.text(control['key']);
        final secret = privacy.privateControl(control);
        if (secret) _secretKeys.add(key);
        final choices = service.records(control['options']);
        _inputs[key] = TextEditingController(
          text: secret
              ? ''
              : service.text(
                  control['value'] ??
                      (choices.isEmpty ? '' : choices.first['value']),
                ),
        );
      }
      setState(() {
        _resource = resource;
        _options = privacy.withoutSecrets(remembered, _secretKeys);
        // The reader already owns the normalized grids and paragraphs.
        // Don't keep a second copy of long Word documents alive in the route.
        final retained = nextPlan == null
            ? safe
            : <String, dynamic>{
                for (final key in const [
                  'controls',
                  'actions',
                  'message',
                  'files',
                ])
                  if (safe.containsKey(key)) key: safe[key],
              };
        _plan = nextPlan;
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
        _result = service.ServiceResult(retained, _title);
        _resultAccount = DartFoundationClient.requiresSchoolLogin(resource)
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
      final message = error is FormatException
          ? error.message.toString()
          : '查询未完成，请重试。';
      final link =
          error is AcademicApiException &&
              const {
                'tgt_required',
                'invalid_credential',
                'authentication_required',
              }.contains(error.code)
          ? _officialService(resource)
          : null;
      final code = error is AcademicApiException ? error.code : null;
      if (_laundryAccountRoute &&
          const {'laundry-order', 'laundry-orders'}.contains(resource) &&
          const {
            'laundry_login_required',
            'invalid_credential',
          }.contains(code)) {
        laundryNext = ('laundry', <String, dynamic>{});
        setState(() => _result = null);
      }
      final notice = code == 'authentication_required'
          ? _protectedNotice(resource, options)
          : null;
      setState(() {
        _requiresSchoolLogin =
            DartFoundationClient.requiresSchoolLogin(resource) &&
            (AcademicStore.loginIssues.contains(code) ||
                widget.store.loginIssue != null);
        _error = switch (code) {
          _ when laundryNext != null => null,
          'invalid_phone_number' when resource.startsWith('laundry') =>
            '请输入正确的手机号',
          'invalid_sms_code' when resource.startsWith('laundry') => '请输入短信验证码',
          'captcha_required' when resource.startsWith('laundry') =>
            '请在胖乖完成验证后重试',
          'laundry_rejected_429' => '操作太频繁，请稍后重试',
          _ when resource == 'laundry-sms' => '验证码发送失败，请重试',
          _ when resource == 'laundry-login' && options['action'] == 'login' =>
            '登录失败，请核对手机号和验证码',
          _ when resource == 'laundry-orders' || resource == 'laundry-order' =>
            '订单加载失败',
          _ when resource.startsWith('laundry') => '洗衣服务暂时无法加载',
          'credentials_rejected' => '账号或密码错误，请修改后重新登录',
          'password_expired' => '统一认证密码已过期，请修改后重新登录',
          'invalid_schedule' when resource == 'shuttle' =>
            '班次格式有变化，请到学校信息门户查看。',
          'shuttle_empty' => '信息门户暂未提供校车信息。',
          'shuttle_image' => '学校发布的是图片，请到信息门户查看。',
          'invalid_response' when resource == 'shuttle' => '暂时无法读取校车信息，请稍后重试。',
          _ when notice != null => '此通知需登录后查看',
          _ =>
            link == null ? privacy.redactText(message, secrets) : '此服务需要学校授权',
        };
        _schoolLink =
            resource == 'shuttle' &&
                const {
                  'invalid_schedule',
                  'shuttle_empty',
                  'shuttle_image',
                  'invalid_response',
                }.contains(code)
            ? _SchoolService.shuttle
            : link;
        _noticeLogin = notice;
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

  Json _withInputs(Json base) {
    final values = {
      for (final entry in _inputs.entries) entry.key: entry.value.text,
    };
    return {
      ...base,
      ...values,
      if (base['fields'] is Map)
        'fields': {
          ...service.record(base['fields']),
          for (final key in service.record(base['fields']).keys)
            if (values.containsKey(key)) key: values[key],
        },
    };
  }

  Future<void> _refresh() => _query(_resource, {
    ..._withInputs(_options),
    if (_resource == 'laundry-order') 'refresh': true,
  });

  void _cancel() {
    if (!_busy) return;
    _run++;
    widget.store.cancelServiceQuery();
    _clearSecrets();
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
        : {..._withInputs(target == _resource ? _options : {}), ...fixed};
    final hasSecret = privacy.submittedSecrets(options, _secretKeys).isNotEmpty;
    if (target == _resource ||
        hasSecret ||
        target == 'laundry-sms' ||
        target == 'laundry-login') {
      await _query(target, options);
      return;
    }
    _clearSecrets();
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
    try {
      if (name.isEmpty ||
          file['mime'] is! String ||
          file['base64'] is! String) {
        throw const FormatException('文件数据不完整。');
      }
      final response = await platform.invokeMapMethod<String, dynamic>(
        'foundationCapability',
        {
          'operation': operation,
          'name': name,
          'mime': file['mime'],
          'base64': file['base64'],
        },
      );
      if (!mounted) return;
      if (response?['cancelled'] == true) {
        setState(() => _fileError = '操作已取消，未确认文件已保存或打开。');
      } else if (response?['ok'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(operation == 'openPdf' ? '已交给 PDF 阅读器。' : '文件已导出。'),
          ),
        );
      } else {
        setState(() => _fileError = '未确认文件操作完成，请重试。');
      }
    } catch (error) {
      if (!mounted) return;
      setState(
        () =>
            _fileError = error is PlatformException && error.code == 'cancelled'
            ? '操作已取消，未确认文件已保存或打开。'
            : error is FormatException
            ? error.message.toString()
            : '文件操作未完成，请重试。',
      );
    } finally {
      if (mounted) setState(() => _fileBusy = null);
    }
  }

  void _disposeInputs() {
    for (final input in _inputs.values) {
      input.dispose();
    }
    _inputs.clear();
    _secretKeys.clear();
  }

  @override
  void dispose() {
    widget.store.removeListener(_accountChanged);
    _run++;
    if (_busy) widget.store.cancelServiceQuery();
    _disposeInputs();
    super.dispose();
  }

  Widget _panel(List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: BlogPanel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
      quiet: true,
    ),
  );

  _SchoolService? _officialService(String resource) {
    if (resource == 'library' || resource.startsWith('library-')) {
      return _SchoolService.library;
    }
    return switch (resource) {
      'shuttle' => _SchoolService.shuttle,
      'second-class' => _SchoolService.secondClass,
      _ => null,
    };
  }

  Uri? _protectedNotice(String resource, Json options) {
    final address = switch (resource) {
      'notice-detail' => service.text(options['url']),
      'notice-file' => service.text(options['sourceURL']),
      _ => '',
    };
    final uri = Uri.tryParse(address);
    if (uri == null ||
        uri.scheme != 'https' ||
        !isUniversityURL(uri) ||
        !isNoticeArticle(uri))
      return null;
    return uri;
  }

  void _openSchoolPortal(Object entry, String address) {
    Navigator.of(context).push(
      WikiRoute(
        Scaffold(
          appBar: AppBar(
            title: Text(_title),
            actions: [
              IconButton(
                tooltip: '用系统浏览器打开',
                onPressed: () => _openSchoolInBrowser(address),
                icon: const Icon(Icons.open_in_browser),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: AndroidView(
              viewType: 'wiki/school-service',
              creationParams: entry,
              creationParamsCodec: const StandardMessageCodec(),
            ),
          ),
        ),
        MediaQuery.disableAnimationsOf(context),
      ),
    );
  }

  Future<void> _openSchoolInBrowser(String address) async {
    bool? opened;
    try {
      opened = await platform.invokeMethod<bool>('external', address);
    } on PlatformException {
      opened = false;
    }
    if (mounted && opened != true) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('无法打开学校服务')));
    }
  }

  Widget _control(Json control, {VoidCallback? onSelect}) {
    final key = service.text(control['key']),
        label = service.text(control['label']);
    final input = _inputs[key]!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: control['type'] == 'select'
          ? DropdownButtonFormField<String>(
              key: ValueKey('foundation-select-$key-$_revision'),
              initialValue: input.text,
              isExpanded: true,
              decoration: InputDecoration(labelText: label),
              items: [
                for (final choice in service.records(control['options']))
                  DropdownMenuItem(
                    value: service.text(choice['value']),
                    child: Text(service.text(choice['label'])),
                  ),
              ],
              onChanged: _locked
                  ? null
                  : (value) {
                      if (value == null || value == input.text) return;
                      input.text = value;
                      onSelect?.call();
                    },
            )
          : TextField(
              key: ValueKey('foundation-input-$key'),
              controller: input,
              enabled: !_locked,
              obscureText: _secretKeys.contains(key),
              autocorrect: !_secretKeys.contains(key),
              enableSuggestions: !_secretKeys.contains(key),
              enableIMEPersonalizedLearning: !_secretKeys.contains(key),
              autofillHints: _secretKeys.contains(key)
                  ? const <String>[]
                  : null,
              keyboardType: key == 'phone'
                  ? TextInputType.phone
                  : key == 'page' || key == 'pageSize' || key == 'smsCode'
                  ? TextInputType.number
                  : TextInputType.text,
              decoration: InputDecoration(labelText: label),
            ),
    );
  }

  Widget _row(Json row) => _panel([
    ArchiveText(
      service.text(row['title']).isEmpty ? _title : service.text(row['title']),
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
    ),
    for (final field in service.records(row['fields']))
      if (!privacy.sensitive(service.text(field['name'])) &&
          service.text(field['value']).isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: ArchiveLabel(
            child: SelectableText(
              '${service.text(field['name'])}：${service.text(field['value'])}',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(height: 1.4),
            ),
          ),
        ),
    if (_result?.rowBody(row) case final String body when body.isNotEmpty)
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: ArchiveLabel(child: SelectableText(body)),
      ),
    if (row['action'] is Map)
      Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: _locked
              ? null
              : () => _act(
                  service.record(row['action']),
                  row: true,
                  title: service.text(row['title']),
                ),
          icon: const Icon(Icons.chevron_right),
          label: ArchiveText(
            service.text(service.record(row['action'])['label']).isEmpty
                ? '查看详情'
                : service.text(service.record(row['action'])['label']),
          ),
        ),
      ),
  ]);

  Widget _noticeRow(Json row) {
    final action = service.record(row['action']);
    if (service.text(action['resource']) != 'notice-detail') return _row(row);
    final title = service.text(row['title']);
    final date = service.text(
      service.record(action['options'])['publishedDate'],
    );
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: ArchiveText(title, style: theme.textTheme.titleMedium),
      subtitle: date.isEmpty ? null : ArchiveText(date),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: _locked ? null : () => _act(action, row: true, title: title),
    );
  }

  Widget _shuttleSchedule(List<Json> departures) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final directions = <(String, String), List<Json>>{};
    for (final departure in departures) {
      final direction = (
        service.text(departure['origin']),
        service.text(departure['destination']),
      );
      (directions[direction] ??= []).add(departure);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: WikiResultRows.group(context, [
        for (final (index, entry) in directions.entries.indexed)
          ArchivePart.staggered(
            index,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: BlogPanel(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.directions_bus_outlined,
                          color: colors.onPrimaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: BalancedText(
                            shuttleDirection(entry.key.$1, entry.key.$2),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (final departure in entry.value) ...[
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.centerStart,
                                child: ArchiveText(
                                  service.text(departure['departureTime']),
                                  maxLines: 1,
                                  softWrap: false,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: colors.onPrimaryContainer,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (service
                                      .text(departure['operatingDays'])
                                      .isNotEmpty)
                                    ArchiveText(
                                      service.text(departure['operatingDays']),
                                    ),
                                  if (service
                                      .text(departure['route'])
                                      .isNotEmpty)
                                    BalancedText(
                                      service.text(departure['route']),
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ]),
    );
  }

  List<Widget>? _campusSections(
    Json? result,
    List<Json> rows,
    List<Json> actions,
  ) {
    if (result == null) return null;
    final page = service.record(result['page']);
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
    if (_resource == 'library') {
      final circulation = service.record(result['circulation']);
      if (circulation.isEmpty) return null;
      return [
        LibraryCirculation(
          current: service.record(circulation['current']),
          dueSoon: service.record(circulation['dueSoon']),
          onMore: (dueOnly) => _act({
            'label': dueOnly ? '即将到期' : '当前借阅',
            'resource': 'library-loans',
            'options': {'kind': dueOnly ? 'overdue' : 'current'},
          }),
        ),
      ];
    }
    if (_resource == 'library-profile' && result['statistics'] is Map) {
      return [LibraryAccount(service.record(result['statistics']))];
    }
    if (_resource == 'library-loans' && page['items'] is List) {
      return [
        LibraryLoanList(
          service.records(page['items']),
          empty: _options['kind'] == 'overdue' ? '暂无即将到期的图书' : '暂无借阅',
        ),
        if (pagination.isNotEmpty) paging(),
      ];
    }
    if (_resource == 'laundry-shops') {
      if (result['shops'] is! List) return [const ArchiveText('洗衣点加载失败')];
      return [
        if (service.text(result['shopQueryArea']).isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ArchiveText(
              service.text(result['shopQueryArea']),
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        LaundryShops(
          service.records(result['shops']),
          onOpen: (index) {
            if (_locked || index >= rows.length) return;
            final options = service.record(
              service.record(rows[index]['action'])['options'],
            );
            final id = service.text(options['shopId']);
            final name = service.text(options['shopName']);
            if (id.isEmpty || name.isEmpty) return;
            if (widget.onLaundryShopSelected != null) {
              widget.onLaundryShopSelected!(options);
              return;
            }
            final last = widget.store.laundryShop;
            widget.store.rememberLaundryShop(
              id,
              name,
              filter: last != null && last.id == id ? last.filter : '',
            );
            _showLaundry('laundry-devices', options);
          },
        ),
        if (pagination.isNotEmpty) paging(),
      ];
    }
    if (_resource == 'laundry-devices') {
      if (result['availableDevices'] is! List)
        return [const ArchiveText('设备加载失败')];
      final shop = widget.store.laundryShop;
      final saved = _laundryHome && shop?.id == _options['shopId']
          ? shop
          : null;
      return [
        LaundryMachines(
          service.records(result['availableDevices']),
          shopId: service.text(_options['shopId']),
          shopName: service.text(result['title']),
          inventory: service.records(result['allDevices']),
          filter: saved?.filter ?? '',
          onFilterChanged: saved != null
              ? (filter) => widget.store.rememberLaundryShop(
                  saved.id,
                  saved.name,
                  filter: filter,
                )
              : null,
        ),
      ];
    }
    if (_resource == 'laundry-orders') {
      final running =
          _options['running'] == true || _options['running'] == 'true';
      return [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: ArchiveText('全部订单')),
            ButtonSegment(value: true, label: ArchiveText('进行中')),
          ],
          selected: {running},
          onSelectionChanged: _locked
              ? null
              : (value) => _query('laundry-orders', {
                  if (value.single) 'running': true,
                }),
        ),
        const SizedBox(height: 12),
        if (rows.isEmpty)
          _panel([ArchiveText(running ? '暂无进行中的订单' : '暂无洗衣订单')]),
        ...WikiResultRows.group(context, [
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: LaundryOrderCard(
                title: service.text(row['title']),
                fields: _namedFields(row),
                onOpen: _locked || row['action'] is! Map
                    ? null
                    : () => _act(
                        service.record(row['action']),
                        row: true,
                        title: '洗衣订单详情',
                      ),
              ),
            ),
        ]),
        if (pagination.isNotEmpty) paging(),
      ];
    }
    if (_resource == 'laundry-order') {
      final row = rows.firstOrNull;
      return [
        if (row == null)
          _panel([const ArchiveText('订单详情加载失败')])
        else
          LaundryOrderCard(
            title: service.text(row['title']),
            fields: _namedFields(row),
            detail: true,
          ),
      ];
    }
    if (_showLaundryLogin) {
      return [
        _panel([
          for (final control in service.records(result['controls']))
            _control(control),
          if (_resource == 'laundry-sms' &&
              _error == null &&
              service.text(result['message']).isNotEmpty)
            const ArchiveText('验证码已发送'),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _locked
                      ? null
                      : () => _query(
                          'laundry-sms',
                          _withInputs({'action': 'send'}),
                        ),
                  child: const ArchiveText('发送验证码'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: _locked
                      ? null
                      : () => _query(
                          'laundry-login',
                          _withInputs({'action': 'login'}),
                        ),
                  child: const ArchiveText('登录'),
                ),
              ),
            ],
          ),
        ]),
      ];
    }
    return null;
  }

  static Map<String, String> _namedFields(Json row) => {
    for (final field in service.records(row['fields']))
      if (service.text(field['value']).isNotEmpty)
        service.text(field['name']): service.text(field['value']),
  };

  Widget _creditProgress(
    String title, {
    String earned = '',
    String required = '',
    String remaining = '',
    String detail = '',
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final a = double.tryParse(earned), b = double.tryParse(required);
    final progress = a != null && a.isFinite && b != null && b.isFinite && b > 0
        ? (a / b).clamp(0.0, 1.0)
        : null;
    return _panel([
      ArchiveText(title, style: theme.textTheme.titleMedium),
      if (earned.isNotEmpty) ...[
        const SizedBox(height: 4),
        ArchiveText(
          [
            if (a != null && b != null)
              '$earned / $required 学分'
            else ...[
              if (a != null) '已获 $earned 学分',
              if (b != null) '需修 $required 学分',
              if (a == null && b == null) '暂无学分数据',
            ],
          ].join(' · '),
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: colors.primary,
          ),
        ),
      ],
      if (progress != null) ...[
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: progress,
          borderRadius: BorderRadius.circular(8),
        ),
      ],
      if (double.tryParse(remaining) case final left?)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: ArchiveText(left == 0 ? '已达标' : '还差 $remaining 学分'),
        ),
      if (detail.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: ArchiveText(
            detail,
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
        ),
    ]);
  }

  List<Widget>? _studentSections(Json? result, List<Json> rows) {
    if (result == null) return null;
    if (_resource == 'student') {
      final fields = rows.isEmpty
          ? const <String, String>{}
          : _namedFields(rows.first);
      final entries = [
        for (final label in const ['院系', '专业', '班级', '出生日期', '性别', '民族', '籍贯'])
          if (fields[label] case final value?)
            ListTile(title: ArchiveText(value), subtitle: ArchiveText(label)),
      ];
      return [
        if (fields.isEmpty)
          const ListTile(title: ArchiveText('暂无学籍信息'))
        else
          BlogPanel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (fields['姓名'] case final name?)
                  ListTile(
                    title: ArchiveText(
                      name,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    subtitle: fields['学号'] == null
                        ? null
                        : ArchiveText('学号 ${fields['学号']}'),
                  ),
                for (final row in WikiResultRows.group(context, entries)) ...[
                  const Divider(height: 1, indent: 16),
                  row,
                ],
              ],
            ),
            padding: EdgeInsets.zero,
            quiet: true,
          ),
      ];
    }
    if (_resource == 'credits') {
      final fields = rows.map(_namedFields).toList();
      return [
        MajorProgress(
          statistics: fields
              .where((row) => row.containsKey('学期数') || row.containsKey('已修学分'))
              .firstOrNull,
          graduation: [
            for (final (index, row) in fields.indexed)
              if (row.containsKey('类别') &&
                  rows[index]['creditGroup'] != 'general-elective')
                row,
          ],
          generalEducation: [
            for (final (index, row) in fields.indexed)
              if (row.containsKey('类别') &&
                  rows[index]['creditGroup'] == 'general-elective')
                row,
          ],
          courses: fields.where((row) => row.containsKey('课程')).toList(),
        ),
      ];
    }
    if (_resource == 'second-class') {
      final transcript = service.record(result['transcript']);
      if (transcript.isEmpty) {
        return [const ListTile(title: ArchiveText('暂无第二课堂成绩'))];
      }
      return [
        _creditProgress(
          '累计学分',
          earned: service.text(transcript['earnedCredits']),
          detail: service.text(transcript['evaluation']),
        ),
        ...WikiResultRows.group(context, [
          for (final category in service.records(transcript['categories']))
            _creditProgress(
              service.text(category['name']),
              earned: service.text(category['earnedCredits']),
              required: service.text(category['requiredCredits']),
              detail: [
                for (final rule in service.records(category['requirements']))
                  '${rule['kind'] == 'required' ? '必修' : '选修'}${rule['isCompleted'] == true ? '已达标' : '还差 ${rule['remainingCredits']} 学分'}',
              ].join(' · '),
            ),
        ]),
      ];
    }
    return null;
  }

  static bool _planHasExtras(Json? result) =>
      service
          .records(result?['controls'])
          .any((c) => !const {'courseName', 'termID'}.contains(c['key'])) ||
      service.records(result?['actions']).isNotEmpty ||
      service.records(result?['files']).isNotEmpty ||
      service.text(result?['message']).isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final view = _result;
    final result = view?.data;
    final rows = view == null || _plan != null ? <Json>[] : view.rows;
    final controls = view?.controls ?? const <Json>[];
    final actions = view?.actions ?? const <Json>[];
    final campusSections = _campusSections(result, rows, actions);
    final studentSections = _studentSections(result, rows);
    final libraryMenu = _resource == 'library' && campusSections != null
        ? actions
              .where((action) => action['resource'] != 'library-loans')
              .toList()
        : const <Json>[];
    final notices = _resource == 'notices';
    final noticeDetail = _resource == 'notice-detail';
    final headline = _title == '通知详情' ? widget.title : _title;
    final noticeRows = WikiResultRows(context, rows.length);
    final noticePage = service.record(result?['page']);
    final schoolLink = _schoolLink;
    final noticeLogin = _noticeLogin;
    final currentPage = noticePage['currentPage'];
    final totalPages = noticePage['totalPages'];
    const paging = {'上一页', '下一页'};
    final sourceAction =
        notices &&
            controls.length == 1 &&
            controls.single['key'] == 'source' &&
            controls.single['type'] == 'select'
        ? actions.where((action) => action['label'] == '查询来源首页').firstOrNull
        : null;
    final pageActions = notices
        ? actions.where((action) => paging.contains(action['label']))
        : const <Json>[];
    final formActions = notices
        ? actions.where((action) => !paging.contains(action['label']))
        : actions.where(
            (action) =>
                _resource != 'laundry' || action['resource'] != 'laundry-shops',
          );
    final shuttle = _resource == 'shuttle'
        ? service.record(result?['schedule'])
        : const <String, dynamic>{};
    final departures = service.records(shuttle['departures']);
    final shuttleText = service.text(shuttle['sourceText']);
    final shuttleTitle = service.text(shuttle['title']);
    final files = view?.files ?? const <Json>[];
    final personalReader = _personalPlan && _options.isEmpty && _plan != null;
    final plan =
        _resource == 'training-plan' && (personalReader || _error == null)
        ? _plan
        : null;
    final body = view == null || plan != null ? '' : view.body;
    final bodyInRows =
        body.isNotEmpty &&
        rows.any(
          (row) => service
              .records(row['fields'])
              .any((field) => service.text(field['value']) == body),
        );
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
          ? SafeArea(
              top: false,
              child: ContentReveal.sequence(
                revision: plan,
                TrainingPlanReader(
                  plan,
                  key: personalReader
                      ? ObjectKey(_boundCache)
                      : ValueKey(_revision),
                  extras: [
                    if (controls.any(
                          (c) => !const {
                            'courseName',
                            'termID',
                          }.contains(c['key']),
                        ) ||
                        actions.isNotEmpty)
                      _panel([
                        for (final control in controls) _control(control),
                        if (controls.isNotEmpty)
                          FilledButton(
                            onPressed: _locked ? null : _refresh,
                            child: const Text('查询'),
                          ),
                        for (final action in actions)
                          OutlinedButton(
                            onPressed: _locked ? null : () => _act(action),
                            child: Text(service.text(action['label'])),
                          ),
                      ]),
                    if (result != null &&
                        service.text(result['message']).isNotEmpty)
                      _panel([
                        ArchiveLabel(
                          child: SelectableText(
                            service.text(result['message']),
                          ),
                        ),
                      ]),
                    for (final file in files)
                      ListTile(
                        title: ArchiveText(service.text(file['name'])),
                        trailing: const Icon(Icons.file_download_outlined),
                        onTap: _locked ? null : () => _file(file, 'exportFile'),
                      ),
                    if (_fileError != null) _panel([Text(_fileError!)]),
                  ],
                ),
              ),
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
                          _panel([
                            Text(
                              _error!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                            if (_requiresSchoolLogin ||
                                (DartFoundationClient.academicResources
                                        .contains(_resource) &&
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
                          _control(
                            controls.single,
                            onSelect: () => _act(sourceAction),
                          )
                        else if (campusSections == null &&
                            studentSections == null &&
                            (controls.isNotEmpty || formActions.isNotEmpty))
                          _panel([
                            for (final control in controls) _control(control),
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
                        else if (_error == null && result != null) ...[
                          if (departures.isNotEmpty &&
                              shuttleTitle.isNotEmpty &&
                              shuttleTitle != '校车时刻表')
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: BalancedText(
                                shuttleTitle,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                          if (!notices &&
                              service.text(result['message']).isNotEmpty)
                            _panel([
                              ArchiveLabel(
                                child: SelectableText(
                                  service.text(result['message']),
                                ),
                              ),
                            ]),
                          if (body.isNotEmpty && !bodyInRows)
                            _panel([ArchiveLabel(child: SelectableText(body))]),
                          if (notices) ...[
                            if (rows.isEmpty)
                              const ListTile(title: ArchiveText('暂无通知')),
                            Column(
                              children: [
                                for (int i = 0; i < noticeRows.length; i++) ...[
                                  if (i > 0) const Divider(height: 1),
                                  noticeRows.row(
                                    i,
                                    (index) => ArchivePart.staggered(
                                      index,
                                      child: _noticeRow(rows[index]),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (pageActions.isNotEmpty ||
                                (currentPage is int && totalPages is int))
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 16,
                                  children: [
                                    if (currentPage is int && totalPages is int)
                                      ArchiveText(
                                        '第 $currentPage / $totalPages 页',
                                      ),
                                    for (final action in pageActions)
                                      TextButton(
                                        onPressed: _locked
                                            ? null
                                            : () => _act(action),
                                        child: ArchiveText(
                                          service.text(action['label']),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                          ] else if (shuttleText.isNotEmpty)
                            _panel([
                              ArchiveText(
                                '学校原文',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 8),
                              ArchiveLabel(child: SelectableText(shuttleText)),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: _locked
                                    ? null
                                    : () => _openSchoolPortal(
                                        _SchoolService.shuttle.key,
                                        _SchoolService.shuttle.url,
                                      ),
                                icon: const Icon(Icons.open_in_new_rounded),
                                label: Text(_SchoolService.shuttle.button),
                              ),
                            ])
                          else if (departures.isNotEmpty)
                            _shuttleSchedule(departures)
                          else
                            ...WikiResultRows.group(context, [
                              for (final (index, row) in rows.indexed)
                                ArchivePart.staggered(index, child: _row(row)),
                            ]),
                          if (rows.isEmpty &&
                              !notices &&
                              departures.isEmpty &&
                              shuttleText.isEmpty &&
                              body.isEmpty &&
                              controls.isEmpty &&
                              actions.isEmpty &&
                              files.isEmpty &&
                              service.text(result['message']).isEmpty)
                            _panel([const ArchiveText('当前没有相关记录。')]),
                          for (final file in files)
                            _panel([
                              ArchiveText(
                                service.text(file['name']),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: _locked
                                        ? null
                                        : () => _file(file, 'exportFile'),
                                    icon: const Icon(Icons.download_outlined),
                                    label: const Text('导出文件'),
                                  ),
                                  if (service
                                          .text(file['mime'])
                                          .split(';')
                                          .first
                                          .trim()
                                          .toLowerCase() ==
                                      'application/pdf')
                                    FilledButton.icon(
                                      onPressed: _locked
                                          ? null
                                          : () => _file(file, 'openPdf'),
                                      icon: const Icon(
                                        Icons.picture_as_pdf_outlined,
                                      ),
                                      label: const Text('打开 PDF'),
                                    ),
                                ],
                              ),
                            ]),
                        ],
                        if (_fileBusy != null)
                          const DelayedLoading(
                            child: LinearProgressIndicator(),
                          ),
                        if (_fileError != null) _panel([Text(_fileError!)]),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
