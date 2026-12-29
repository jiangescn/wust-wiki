import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:prism_ui/line_chart.dart' as prism;

import '../academic.dart'
    show AcademicApiException, AcademicStore, requestAcademicLogin;
import '../archive_motion.dart';
import '../responsive_layout.dart';
import '../balanced_text.dart';
import '../blog_surface.dart';
import '../color_picker.dart';
import '../dashboard_edit.dart';
import '../delayed_loading.dart';
import '../distribution_ring.dart';
import '../third_party/flclash_dashboard_edit.dart';
import '../expressive.dart';
import '../home_tools.dart' show WikiToolGrid, WikiToolTile;
import '../wiki_glass.dart';
import '../wiki_background.dart';
import '../wiki_motion.dart';
import '../wiki_style.dart';
import 'access.dart';
import 'client.dart';
import 'details.dart';
import 'identity_adapter.dart';
import 'models.dart';
import 'meter.dart';
import 'platform.dart';
import 'remote.dart';
import 'report.dart';
import 'transactions.dart';

part 'card_views.dart';
part 'card_components.dart';
part 'card_pin.dart';
part 'wallet.dart';
part 'wallet_editor.dart';
part 'report_actions.dart';
part 'report_view.dart';
part 'report_charts.dart';

enum _Section {
  dashboard('消费看板', Icons.insights_rounded),
  trades('交易记录', Icons.receipt_long_outlined),
  bills('分类账单', Icons.pie_chart_outline_rounded),
  notices('通知公告', Icons.notifications_none_rounded),
  lost('丢卡招领', Icons.find_in_page_outlined, CardInfo.lost),
  limits('消费限额', Icons.shield_outlined, CardInfo.limits),
  water('用水服务', Icons.water_drop_outlined, CardInfo.water);

  const _Section(this.label, this.icon, [this.info]);
  final String label;
  final IconData icon;
  final CardInfo? info;
}

class CampusCardQueryPage extends StatefulWidget {
  const CampusCardQueryPage({
    required this.store,
    this.identity = campusCardIdentity,
    this.clientFactory,
    this.remoteFactory,
    this.mark,
    this.wallet = false,
    this.active = true,
    this.memory,
    this.onDesign,
    this.onEditing,
    super.key,
  });
  final AcademicStore store;
  final bool wallet, active;
  final CardViewMemory? memory;
  final Future<void> Function(WikiDesign)? onDesign;
  final ValueChanged<bool>? onEditing;
  final WikiPageMark? mark;
  final Future<String> Function(AcademicStore) identity;
  final CardAccess Function(String account, void Function(String) onStage)?
  clientFactory;
  final Future<CardAccess> Function(String token)? remoteFactory;
  @override
  State<CampusCardQueryPage> createState() => _CampusCardQueryPageState();
}

class _CampusCardQueryPageState extends State<CampusCardQueryPage> {
  final _password = TextEditingController();
  CardAccess? _client;
  (String, String)? _owner;
  int _generation = 0;
  bool _busy = false, _remember = true, _hidden = false;
  bool _inDetail = false, _choosing = false, _schoolRequired = false;
  String? _error, _meterError;
  String _stage = '正在读取学校身份';
  CardProfile? _profile;
  MeterSnapshot? _reading;
  bool _meterLoaded = false;
  MeterPlace? _room;
  List<MeterPlace> _choices = [];
  final List<MeterPlace> _path = [];
  _Section _section = _Section.trades;
  List<CardTradeType> _tradeTypes = [];
  CardTradeConfig? _tradeConfig;
  CardTradeType? _tradeType;
  CardWallet? _wallet;
  CardTransactionPage? _transactions;
  List<CardSpendGroup>? _spending;
  CardBillType _billType = CardBillType.all;
  CardBills? _bills;
  final _reports = ReportBook();
  final _reportChanges = ValueNotifier<int>(0);
  late ReportRange _reportRange = _currentMonth();
  static ReportRange _currentMonth() {
    final now = DateTime.now();
    return ReportRange.at(ReportPeriod.month, now, now);
  }

  int _reportRevision = 0;
  bool _reportRefresh = false, _compare = false, _reportOnly = false;
  String? _compareError;
  CardNotices? _notices;
  List<CardTradeType>? _noticeTypes;
  CardTradeType? _noticeType;
  CardNotice? _notice;
  bool _readingNotice = false;
  Map<String, String>? _info;
  DateTimeRange _dates = _thisMonth();

  static DateTimeRange _thisMonth() {
    final now = DateTime.now();
    return DateTimeRange(start: DateTime(now.year, now.month), end: now);
  }

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_identityChanged);
    if (!widget.wallet) widget.memory?.openedCard();
    if (widget.active) unawaited(_initialize());
  }

  @override
  void didUpdateWidget(CampusCardQueryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.wallet || widget.active == oldWidget.active) return;
    if (!widget.active) {
      _password.clear();
      _reportRevision++;
      _interrupted = _busy;
      return;
    }
    if (_client == null) {
      if (!_busy) unawaited(_initialize());
    } else {
      _resumePanels();
    }
  }

  bool _interrupted = false;
  bool _editing = false, _saving = false, _checkPanels = false;
  int _editorId = 0;
  WikiDesign? _inheritedDesign;
  late WikiDesign _walletDesign;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final design = context.design;
    if (!identical(_inheritedDesign, design)) {
      _inheritedDesign = _walletDesign = design;
    }
  }

  WalletLayout get _layout => _walletDesign.wallet;
  bool get _showMeter =>
      !widget.wallet || _layout.shows(WalletPanel.electricity);
  bool get _showReport => !widget.wallet || _layout.shows(WalletPanel.report);

  void _editWallet(bool open) {
    if (_saving || open == _editing) return;
    setState(() {
      _editing = open;
      if (open) _editorId++;
    });
    widget.onEditing?.call(open);
  }

  Future<void> _saveWallet(WikiDesign draft) async {
    if (_saving) return;
    setState(() => _saving = true);
    final previous = _layout;
    // Only replace the wallet's layout and colors, including after a live
    // theme change while the editor was open.
    var next = _walletDesign.copyWith(wallet: draft.wallet);
    for (final panel in WalletPanel.values) {
      next = next.paint(panel.area, draft.style(panel.area));
    }
    try {
      await widget.onDesign?.call(next);
    } on Exception {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('钱包保存失败，请重试')));
      return;
    }
    if (!mounted) return;
    // The appearance notifier's rebuild may arrive one frame after save.
    _walletDesign = next;
    _saving = false;
    _editWallet(false);
    if (!next.wallet.shows(WalletPanel.report) ||
        !next.wallet.includes(WalletField.comparison) && _compare) {
      _reportRevision++;
      _compare = false;
      _compareError = null;
    }
    if (next.wallet.visible.any((p) => !previous.shows(p))) {
      _resumePanels();
    }
  }

  // Reordering and recoloring do not reload data. Only resume a missing
  // section that was skipped on initial load or interrupted on tab change.
  void _resumePanels() {
    if (_busy) {
      _checkPanels = true;
      return;
    }
    if (!widget.active ||
        _client?.authenticated != true ||
        _profile == null ||
        _choosing ||
        _error != null)
      return;
    final meter = _showMeter && !_meterLoaded;
    final report =
        _showReport &&
        (_reports[_reportRange] == null ||
            _compare && _compareError == null && _interrupted);
    if (!meter && !report) return;
    unawaited(
      _run((generation) async {
        if (meter) await _refreshMeter(generation);
        if (_current(generation) && report && _onBoard)
          await _loadReports(generation);
      }),
    );
  }

  (String, String) get _currentOwner =>
      (widget.store.token, widget.store.courseOwner);

  void _clearData() {
    widget.memory?.clear();
    _reportRange = _currentMonth();
    _reportOnly = _compare = false;
    _interrupted = _checkPanels = _meterLoaded = false;
    _inDetail = _choosing = _hidden = false;
    _password.clear();
    _profile = null;
    _reading = null;
    _room = null;
    _meterError = null;
    _choices = [];
    _path.clear();
    _tradeTypes = [];
    _tradeConfig = null;
    _tradeType = null;
    _wallet = null;
    _transactions = null;
    _spending = null;
    _billType = CardBillType.all;
    _bills = null;
    _notices = null;
    _noticeTypes = null;
    _noticeType = null;
    _notice = null;
    _readingNotice = false;
    _info = null;
    _dates = _thisMonth();
    _reports.clear();
    _compareError = null;
  }

  void _identityChanged() {
    final owner = _owner;
    if (owner == null ||
        owner == _currentOwner &&
            (owner.$1 != 'local' || widget.store.hasLocalAccess))
      return;
    final old = _client;
    _generation++;
    _client = null;
    _owner = null;
    if (old is CampusCardClient) {
      unawaited(old.logout().catchError((Object _) {}));
    } else {
      old?.close();
    }
    if (mounted)
      setState(() {
        _clearData();
        _remember = true;
        _busy = false;
        _schoolRequired = widget.store.needsLogin;
        _error = '学校账号已变更，请重新读取身份。';
      });
  }

  bool _current(int generation) => mounted && generation == _generation;
  void _change(VoidCallback update) => setState(update);

  void _progress(String message) {
    if (!mounted) return;
    if (_reportOnly) {
      _stage = message;
      _reportChanges.value++;
    } else {
      setState(() => _stage = message);
    }
  }

  bool _requiresSchoolLogin(CardFailure error) => const {
    'school_login_required',
    'identity_required',
    'identity_unavailable',
    'identity_mismatch',
    'disabled',
    'forbidden_origin',
    'forbidden_host',
  }.contains(error.code);

  void _failure(CardFailure error) {
    if (_requiresSchoolLogin(error)) {
      _client?.close();
      _client = null;
      _owner = null;
      _schoolRequired = true;
      _remember = true;
    }
    if (_client?.authenticated != true) _clearData();
    _error = error.message;
  }

  Future<void> _run(
    Future<void> Function(int) work, {
    bool reportOnly = false,
  }) async {
    if (!mounted || _busy) return;
    final generation = _generation;
    setState(() {
      _busy = true;
      _reportOnly = reportOnly;
      _error = null;
    });
    try {
      await work(generation);
    } on CardFailure catch (e) {
      if (_current(generation)) _failure(e);
    } on AcademicApiException catch (e) {
      if (_current(generation)) {
        _schoolRequired = widget.store.needsLogin || e.status == 401;
        _error = _schoolRequired ? '请先完成学校登录。' : '无法读取学籍资料，请稍后重试。';
      }
    } catch (_) {
      if (_current(generation)) _error = '一卡通暂时无法完成操作，请稍后重试。';
    } finally {
      if (_current(generation)) {
        setState(() {
          _busy = false;
          _reportOnly = false;
        });
        if (_checkPanels) {
          _checkPanels = false;
          _resumePanels();
        }
      }
    }
  }

  Future<void> _initialize() => _run((generation) async {
    _schoolRequired = false;
    _progress('正在读取学校身份');
    final store = widget.store;
    if (widget.clientFactory == null) {
      await store.init();
      if (!_current(generation)) return;
      if (store.canRecoverLocal) await store.recoverSavedLogin();
      if (!_current(generation)) return;
      if (store.needsLogin) {
        _schoolRequired = true;
        return;
      }
    }
    _owner = _currentOwner;
    final memory = widget.memory;
    if (memory != null) {
      memory.bind(store);
      _room = memory.room;
      _hidden = memory.hidden;
    }
    void stage(String message) {
      if (_current(generation)) _progress(message);
    }

    final CardAccess client;
    if (widget.clientFactory == null && !store.hasLocalAccess) {
      client = await (widget.remoteFactory ?? WikiCardClient.connect)(
        store.token,
      );
    } else {
      final id = await widget.identity(store);
      if (!_current(generation)) return;
      client =
          widget.clientFactory?.call(id, stage) ??
          CampusCardClient(
            account: id,
            platform: const AndroidCardPlatform(),
            onStage: stage,
          );
    }
    if (!_current(generation)) {
      client.close();
      return;
    }
    _client?.close();
    _client = client;
    var restored = false;
    try {
      restored = await client.restore();
      if (_current(generation))
        _remember = client is CampusCardClient
            ? client.rememberByDefault
            : client.canRemember;
    } catch (_) {
      if (_current(generation)) {
        client.close();
        _client = null;
      }
      rethrow;
    }
    if (!_current(generation)) return;
    if (!restored && client is CampusCardClient) {
      restored = await client.restoreRemembered();
    }
    // A saved card session may have expired. Keep the verified identity so
    // the user can enter a replacement password without another school call.
    if (restored && _current(generation)) await _refresh(generation);
  });

  Future<void> _schoolLogin() async {
    if (_busy) return;
    final store = widget.store;
    if (await requestAcademicLogin(
          context,
          store,
          localOnly: store.loggedIn && !store.hasLocalAccess,
        ) &&
        mounted) {
      await _initialize();
    }
  }

  Future<void> _login() => _run((generation) async {
    final client = _client;
    if (client == null || client.authenticated) return;
    if (_password.text.length != cardPinLength) return;
    final password = _password.text;
    FocusScope.of(context).unfocus();
    _password.clear();
    _progress('正在登录一卡通');
    await client.login(password, remember: client.canRemember && _remember);
    if (_current(generation)) await _refresh(generation);
  });

  Future<void> _refresh(int generation) async {
    final client = _client!;
    _progress('正在查询一卡通');
    final profile = await client.profile();
    if (!_current(generation)) return;
    setState(() {
      _profile = profile;
      if (!widget.wallet) _reports.clear();
    });
    if (_showMeter) await _refreshMeter(generation);
    if (widget.wallet && _current(generation) && _onBoard) {
      _reportRefresh = true;
      _compare = false;
      _compareError = null;
      await _loadReports(generation);
    }
  }

  Future<void> _refreshMeter(int generation) async {
    final client = _client!;
    _progress('正在查询电量');
    try {
      final room = _room;
      bool active() =>
          _current(generation) &&
          _showMeter &&
          (!widget.wallet || widget.active);
      if (!active()) return;
      final reading = room == null
          ? await MeterPlace.current(client, active)
          : await room.read(client, active);
      if (!active()) return;
      _meterError = null;
      _reading = reading;
      if (reading == null && !widget.wallet) {
        await _chooseRoot(generation);
      } else {
        _choosing = false;
        _choices = [];
        _path.clear();
      }
    } on CardFailure catch (e) {
      if (!_current(generation)) return;
      if (!client.authenticated || _requiresSchoolLogin(e)) rethrow;
      _reading = null;
      _meterError = e.message;
    }
    _meterLoaded = true;
  }

  Future<void> _chooseRoot(int generation) => _choicesFor(generation, const []);
  Future<void> _choicesFor(int generation, List<MeterPlace> path) async {
    _progress('正在读取电表位置');
    final choices = await MeterPlace.choices(
      _client!,
      path.lastOrNull,
      () => _current(generation),
    );
    if (!_current(generation)) return;
    if (path.isNotEmpty &&
        choices.length == 1 &&
        choices.single.isCircuitPair) {
      await _readSelection(generation, choices.single);
      return;
    }
    _path
      ..clear()
      ..addAll(path);
    _choices = choices;
    _choosing = true;
    _meterError = null;
  }

  Future<void> _choose(MeterPlace choice) => _run((generation) async {
    if (!choice.end) return _choicesFor(generation, [..._path, choice]);
    await _readSelection(generation, choice);
  });

  Future<void> _readSelection(int generation, MeterPlace choice) async {
    _progress(choice.cooling == null ? '正在查询电量' : '正在查询插座和空调电费');
    final reading = await choice.read(_client!, () => _current(generation));
    if (!_current(generation) || reading == null) return;
    _room = choice;
    widget.memory?.room = choice;
    _reading = reading;
    _choices = [];
    _path.clear();
    _choosing = false;
    _meterError = null;
  }

  Future<void> _logout() async {
    if (_busy || _client == null) return;
    final old = _client!;
    final generation = ++_generation;
    setState(() {
      _profile = null;
      _busy = true;
      _stage = '正在退出一卡通';
      _error = null;
    });
    try {
      await old.logout();
      if (!_current(generation)) return;
      _client = null;
      _owner = null;
      _clearData();
      _busy = false;
      _remember = true;
      await _initialize();
    } catch (_) {
      if (_current(generation))
        setState(() {
          _busy = false;
          if (!old.authenticated) {
            _clearData();
            _client = null;
            _owner = null;
          }
          _error = '清理会话失败，请重新读取一卡通状态。';
        });
    }
  }

  @override
  void dispose() {
    _generation++;
    widget.store.removeListener(_identityChanged);
    _client?.close();
    _password.clear();
    _reportChanges.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _loadTrades(int generation, [int pageNo = 0]) async {
    _progress('正在查询交易记录');
    final client = _client!;
    if (_tradeTypes.isEmpty) {
      final types = await client.tradeTypes();
      if (!_current(generation)) return;
      _tradeTypes = types;
    }
    if (_tradeConfig == null) {
      try {
        final config = await client.tradeConfig();
        if (!_current(generation)) return;
        _tradeConfig = config;
      } on CardFailure catch (e) {
        if (!client.authenticated || e.code == 'rate_limited') rethrow;
        // An unavailable subaccount list need not block standard transactions.
      }
    }
    final types = _availableTypes;
    if (!types.contains(_tradeType)) _tradeType = types.firstOrNull;
    if (_tradeType == null)
      throw const CardFailure('missing_types', '学校暂未提供该账户的交易分类。');
    final page = await client.transactions(
      type: _tradeType!,
      wallet: _wallet,
      from: _dates.start,
      to: _dates.end,
      pageNo: pageNo,
    );
    if (_current(generation)) _transactions = page;
  }

  List<CardTradeType> get _availableTypes =>
      _wallet == null ? _tradeTypes : _tradeConfig?.types ?? const [];

  Future<void> _loadSpending(int generation) async {
    _progress('正在查询消费分类统计');
    final groups = await _client!.spending(from: _dates.start, to: _dates.end);
    if (_current(generation)) _spending = groups;
  }

  Future<void> _loadSection(int generation, [int page = 0]) async {
    final client = _client!;
    _progress('正在读取${_section.label}');
    switch (_section) {
      case _Section.dashboard:
        await _loadReports(generation);
      case _Section.trades:
        await _loadTrades(generation, page);
      case _Section.bills:
        final result = await client.bills(
          _dates.start,
          _dates.end,
          _billType,
          page,
        );
        if (_current(generation)) _bills = result;
      case _Section.notices:
        if (_noticeTypes == null) {
          final types = await client.noticeTypes();
          if (!_current(generation)) return;
          _noticeTypes = types;
        }
        final list = await client.notices(_noticeType, page);
        if (_current(generation)) _notices = list;
      case _Section.lost || _Section.limits || _Section.water:
        final result = await client.information(_section.info!);
        if (_current(generation)) _info = result;
    }
  }

  void _open(_Section section) {
    if (_busy) return;
    setState(() {
      _inDetail = true;
      _section = section;
      if (section == _Section.dashboard) {
        final now = DateTime.now();
        _reportRange = ReportRange.at(ReportPeriod.month, now, now);
        _reportRevision++;
        _reportRefresh = true;
        _compare = false;
        _compareError = null;
      }
      _transactions = null;
      _spending = null;
      _notice = null;
      _readingNotice = false;
      _bills = null;
      _notices = null;
      _info = null;
    });
    unawaited(_run(_loadSection));
  }

  void _back() {
    setState(() {
      if (_readingNotice) {
        _readingNotice = false;
      } else {
        _inDetail = false;
      }
      _error = null;
    });
  }

  Future<void> _pickDates() async {
    final generation = _generation;
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      initialDateRange: _dates,
      helpText: '查询日期',
      saveText: '查询',
      confirmText: '查询',
      calendarDelegate: const _CardCalendar(),
      builder: _datePickerHeader,
    );
    if (selected == null || !_current(generation) || !_inDetail) return;
    try {
      checkTradeDates(selected.start, selected.end, 0);
    } on CardFailure catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      return;
    }
    _dates = selected;
    _transactions = null;
    _spending = null;
    _bills = null;
    await _run(_loadSection);
  }

  @override
  Widget build(BuildContext context) {
    final client = _client;
    // A refresh-token rejection can briefly unset authenticated during a
    // silent renewal. Keep this owner's live page and its scroll position.
    // Logout and account changes clear the profile before a new request.
    final signedIn = client?.authenticated == true || _busy && _profile != null;
    // Both panes are mounted during a transition. Only create a PIN form
    // after the session check and any silent renewal have actually finished.
    final showContent = signedIn && (_profile != null || !_busy);
    final detail = showContent && _inDetail;
    // A drag preview and a fast session check share the same scaffold.
    // Never mount a PIN field or start a request for a preview.
    final preview = widget.wallet && !widget.active && client == null;
    final gate = showContent || preview
        ? const SizedBox.shrink()
        : Material(
            type: MaterialType.transparency,
            child: _PageWidth(
              width: 520,
              child: _busy
                  ? Center(child: SingleChildScrollView(child: _Stage(_stage)))
                  : _entry(client),
            ),
          );
    final boardWidth = WikiPageWidth.results(context, compact: 1080);
    final scaffold = Scaffold(
      backgroundColor: widget.wallet && context.design.background != null
          ? Colors.transparent
          : null,
      appBar: AppBar(
        toolbarHeight:
            MediaQuery.viewInsetsOf(context).bottom > 0 &&
                MediaQuery.orientationOf(context) == Orientation.landscape
            ? 44
            : null,
        automaticallyImplyLeading: !widget.wallet,
        leading: detail ? BackButton(onPressed: _back) : null,
        title: widget.wallet
            ? const ArchivePart(child: Text('钱包'))
            : WikiPageTitle(
                detail ? _section.label : '一卡通',
                mark: widget.mark,
                markColors: _toolColors,
              ),
        actions: [
          if (showContent && widget.wallet) ...[
            _amountVisibility(_toolColors),
            IconButton(
              tooltip: '刷新钱包',
              onPressed: _busy ? null : () => _run(_refresh),
              icon: const Icon(Icons.refresh_rounded),
            ),
            IconButton(
              tooltip: '退出一卡通',
              onPressed: _busy ? null : _logout,
              icon: const Icon(Icons.logout_rounded),
            ),
          ] else if (!widget.wallet && signedIn && _onBoard) ...[
            _amountVisibility(_toolColors),
            IconButton(
              tooltip: '刷新看板',
              onPressed: _busy && !_compare
                  ? null
                  : () => _requestReport(_reportRange, refresh: true),
              icon: const Icon(Icons.refresh_rounded),
            ),
          ] else if (!widget.wallet && signedIn)
            IconButton(
              tooltip: '退出一卡通',
              onPressed: _busy ? null : _logout,
              icon: const Icon(Icons.logout_rounded),
            ),
          if (widget.wallet && !_choosing)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: IconButton(
                tooltip: '编辑钱包',
                onPressed: () => _editWallet(true),
                icon: const Icon(Icons.edit_outlined),
              ),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        // The outer Scaffold already includes the floating dock in padding.
        // Let charts scroll behind it and inset only the last list item.
        bottom: !(widget.wallet && signedIn && _profile != null && !_choosing),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: boardWidth),
            child: Column(
              children: [
                // Wallet and report content have inline status. An overlapping
                // initial balance or meter read must not put a bar above them.
                if (!widget.wallet)
                  SizedBox(
                    height: 3,
                    child: _busy && !_onBoard && !_reportOnly
                        ? const DelayedLoading(child: LinearProgressIndicator())
                        : null,
                  ),

                Expanded(
                  // The tab deck already animates wallet entry. Restoring a
                  // session only fills this body, never turns a second page.
                  child: widget.wallet
                      ? showContent
                            ? ArchiveBatch(
                                playOnMount: true,
                                revision: _choosing ? _choices : null,
                                child: _walletBody(),
                              )
                            : gate
                      : WikiSlidingPanes(
                          showSecond: showContent,
                          keepSecond: false,
                          first: gate,
                          second: showContent
                              ? ArchiveBatch(
                                  playOnMount: true,
                                  revision: (
                                    _profile,
                                    _reading,
                                    _choices,
                                    detail,
                                    _choosing,
                                  ),
                                  child: WikiSlidingPanes(
                                    showSecond: detail,
                                    keepSecond: false,
                                    first: _overview(),
                                    second: _section == _Section.dashboard
                                        ? _board()
                                        : _PageWidth(
                                            width: _readingNotice
                                                ? 760
                                                : WikiPageWidth.results(
                                                    context,
                                                    compact: 760,
                                                  ),
                                            child: ArchiveBatch(
                                              revision: (
                                                _section,
                                                _transactions,
                                                _spending,
                                                _bills,
                                                _notices,
                                                _notice,
                                                _info,
                                                _readingNotice,
                                              ),
                                              child: _details(),
                                            ),
                                          ),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final page = widget.wallet
        ? WikiBackgroundSurface(child: scaffold)
        : scaffold;
    return PopScope(
      canPop: !detail && !_editing,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_editing) {
          _editWallet(false);
        } else if (detail) {
          _back();
        }
      },
      child: !widget.wallet
          ? page
          : WikiSwap(
              key: const ValueKey('wallet-editor'),
              editor: true,
              showSecond: _editing,
              first: page,
              second: _WalletEditor(
                key: ValueKey(_editorId),
                store: widget.store,
                initial: _walletDesign,
                preview: showContent && _profile != null
                    ? _previewWallet
                    : null,
                onCancel: () => _editWallet(false),
                onDone: _saveWallet,
                saving: _saving,
              ),
            ),
    );
  }
}
