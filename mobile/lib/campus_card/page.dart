import 'dart:async';

import 'package:flutter/material.dart';

import '../academic/login.dart' show requestAcademicLogin;
import '../academic/models.dart';
import '../academic/query_source.dart';
import '../archive_motion.dart';
import '../balanced_text.dart';
import '../blog_surface.dart';
import '../delayed_loading.dart';
import '../dashboard_edit.dart';
import '../expressive.dart';
import '../responsive_layout.dart';
import '../wiki_motion.dart';
import '../wiki_select.dart';
import '../wiki_style.dart';
import 'access.dart';
import 'card_components.dart';
import 'card_views.dart';
import 'connection.dart';
import 'detail_controller.dart';
import 'detail_view.dart';
import 'entry.dart';
import 'identity_adapter.dart';
import 'meter.dart';
import 'meter_controller.dart';
import 'meter_panel.dart';
import 'models.dart';
import 'operation.dart';
import 'report.dart';
import 'report_actions.dart';
import 'report_controller.dart';
import 'report_view.dart';
import 'view_memory.dart';
import 'wallet.dart';
import 'wallet_editor.dart';

export 'view_memory.dart' show CardViewMemory;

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
  final SchoolQuerySource store;
  final bool wallet, active;
  final CardViewMemory? memory;
  final Future<void> Function(WikiDesign)? onDesign;
  final ValueChanged<bool>? onEditing;
  final WikiPageMark? mark;
  final Future<String> Function(SchoolQuerySource) identity;
  final CardClientFactory? clientFactory;
  final Future<CardAccess> Function(String token)? remoteFactory;
  @override
  State<CampusCardQueryPage> createState() => _CampusCardQueryPageState();
}

class _CampusCardQueryPageState extends State<CampusCardQueryPage> {
  final _password = TextEditingController();
  final _connection = CardConnection();
  CardAccess? get _client => _connection.client;
  int _generation = 0;
  bool _busy = false, _hidden = false;
  bool _inDetail = false, _schoolRequired = false;
  String? _error;
  String _stage = '正在读取学校身份';
  CardProfile? _profile;
  final _meters = MeterController();
  CardSection _section = CardSection.trades;
  final _detail = CardDetailController();
  final _report = CardReportController();
  final _reportChanges = ValueNotifier<int>(0);
  bool _reportOnly = false;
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
    if (!identical(widget.store, oldWidget.store)) {
      oldWidget.store.removeListener(_identityChanged);
      widget.store.addListener(_identityChanged);
      _generation++;
      _connection.release(schoolChanged: true);
      _clearData();
      _busy = _schoolRequired = false;
      _error = null;
      if (widget.active) unawaited(_initialize());
      return;
    }
    if (!widget.wallet || widget.active == oldWidget.active) return;
    if (!widget.active) {
      _password.clear();
      _report.interrupt();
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
  late WikiDesign _draft = _walletDesign;
  int _editSession = 0;
  double _walletOffset = 0;
  (bool, bool) _reportView = (false, false);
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
      if (open) {
        _draft = _walletDesign;
        _editSession++;
      }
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
        !next.wallet.includes(WalletField.comparison) && _report.compare) {
      _report.stopComparison();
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
        _meters.choosing ||
        _error != null)
      return;
    final meter = _showMeter && !_meters.loaded;
    final report =
        _showReport && _report.needsResume(interrupted: _interrupted);
    if (!meter && !report) return;
    unawaited(
      _run((generation) async {
        if (meter) await _refreshMeter(generation);
        if (_current(generation) && report && _onBoard)
          await _loadReports(generation);
      }),
    );
  }

  CardOwner get _currentOwner => (
    revision: widget.store.accountRevision,
    token: widget.store.token,
    courseOwner: widget.store.courseOwner,
  );

  void _clearData() {
    widget.memory?.clear();
    _report.reset();
    _reportOnly = false;
    _interrupted = _checkPanels = false;
    _inDetail = _hidden = false;
    _password.clear();
    _profile = null;
    _meters.reset();
    _detail.reset();
    _dates = _thisMonth();
  }

  void _identityChanged() {
    if (!_connection.changed(
      _currentOwner,
      hasLocalAccess: widget.store.hasLocalAccess,
    ))
      return;
    _generation++;
    _connection.release(schoolChanged: true);
    if (mounted)
      setState(() {
        _clearData();
        _busy = false;
        _schoolRequired = widget.store.needsLogin;
        _error = '学校账号已变更，请重新读取身份。';
      });
  }

  bool _current(int generation) => mounted && generation == _generation;

  void _progress(String message) {
    if (!mounted) return;
    if (_reportOnly) {
      _stage = message;
      _reportChanges.value++;
    } else {
      setState(() => _stage = message);
    }
  }

  CardOperation _operation(int generation) =>
      CardOperation(_client!, () => _current(generation), _progress);

  void _failure(CardFailure error) {
    if (requiresSchoolLogin(error)) {
      _connection.release();
      _schoolRequired = true;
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
    final memory = widget.memory;
    if (memory != null) {
      memory.bind(store);
      _meters.room = memory.room;
      _hidden = memory.hidden;
    }
    final restored = await _connection.connect(
      owner: _currentOwner,
      local: store.hasLocalAccess,
      identity: () => widget.identity(store),
      current: () => _current(generation),
      progress: _progress,
      clientFactory: widget.clientFactory,
      remoteFactory: widget.remoteFactory,
    );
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
    await client.login(
      password,
      remember: client.canRemember && _connection.remember,
    );
    if (_current(generation)) await _refresh(generation);
  });

  Future<void> _refresh(int generation) async {
    final client = _client!;
    _progress('正在查询一卡通');
    final profile = await client.profile();
    if (!_current(generation)) return;
    setState(() {
      _profile = profile;
      if (!widget.wallet) _report.book.clear();
    });
    if (_showMeter) await _refreshMeter(generation);
    if (widget.wallet && _current(generation) && _onBoard) {
      _report.refresh();
      await _loadReports(generation);
    }
  }

  Future<void> _refreshMeter(int generation) async {
    final op = CardOperation(
      _client!,
      () =>
          _current(generation) &&
          _showMeter &&
          (!widget.wallet || widget.active),
      _progress,
    );
    await _meters.refresh(op, selectIfMissing: !widget.wallet);
  }

  Future<void> _chooseRoot(int generation) => _choicesFor(generation, const []);

  Future<void> _choicesFor(int generation, List<MeterPlace> path) async {
    await _meters.browse(_operation(generation), path);
    if (_current(generation)) widget.memory?.room = _meters.room;
  }

  Future<void> _choose(MeterPlace choice) => _run((generation) async {
    await _meters.choose(_operation(generation), choice);
    if (_current(generation)) widget.memory?.room = _meters.room;
  });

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
      _connection.release(alreadyClosed: true);
      _clearData();
      _busy = false;
      await _initialize();
    } catch (_) {
      if (_current(generation))
        setState(() {
          _busy = false;
          if (!old.authenticated) {
            _clearData();
            _connection.release(alreadyClosed: true);
          }
          _error = '清理会话失败，请重新读取一卡通状态。';
        });
    }
  }

  @override
  void dispose() {
    _generation++;
    widget.store.removeListener(_identityChanged);
    _connection.release();
    _password.clear();
    _reportChanges.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _loadSection(int generation, [int page = 0]) async {
    final op = _operation(generation);
    _progress('正在读取${_section.label}');
    switch (_section) {
      case CardSection.dashboard:
        await _loadReports(generation);
      case CardSection.trades:
        await _detail.loadTrades(op, _dates.start, _dates.end, page);
      case CardSection.bills:
        await _detail.loadBills(op, _dates.start, _dates.end, page);
      case CardSection.notices:
        await _detail.loadNotices(op, page);
      case CardSection.lost || CardSection.limits || CardSection.water:
        await _detail.loadInfo(op, _section.info!);
    }
  }

  Widget _details() => buildCardDetails(
    context,
    _detail,
    section: _section,
    dates: _dates,
    insets: _insets,
    busy: _busy,
    visible: _inDetail,
    hidden: _hidden,
    stage: _stage,
    error: _error,
    onDates: _pickDates,
    onSpending: () => _run(
      (g) => _detail.loadSpending(_operation(g), _dates.start, _dates.end),
    ),
    onPage: (page) => _run((g) => _loadSection(g, page)),
    onNotice: (id) => _run(
      (g) => _detail.openNotice(
        CardOperation(_client!, () => _current(g) && _inDetail, _progress),
        id,
      ),
    ),
  );

  void _open(CardSection section) {
    if (_busy) return;
    setState(() {
      _inDetail = true;
      _section = section;
      if (section == CardSection.dashboard) {
        _report.refresh(currentMonth: true);
      }
      _detail.changeSection();
    });
    unawaited(_run(_loadSection));
  }

  void _back() {
    setState(() {
      if (_detail.readingNotice) {
        _detail.readingNotice = false;
      } else {
        _inDetail = false;
      }
      _error = null;
    });
  }

  Future<void> _pickDates() async {
    final generation = _generation;
    final selected = await pickCardDates(context, _dates);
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
    _detail.changeDates();
    await _run(_loadSection);
  }

  bool get _onBoard => widget.wallet
      ? widget.active && _showReport && _profile != null && !_meters.choosing
      : _inDetail && _section == CardSection.dashboard;

  void _requestReport(
    ReportRange range, {
    bool refresh = false,
    bool compare = false,
  }) {
    if (!_onBoard ||
        (compare && widget.wallet && !_layout.includes(WalletField.comparison)))
      return;
    final change = _report.select(
      range,
      refresh: refresh,
      compare: compare,
      retry: _error != null,
    );
    if (change == ReportRequest.unchanged) return;
    _error = null;
    if (_busy || change == ReportRequest.cached) {
      _reportChanges.value++;
    } else {
      unawaited(_run(_loadReports, reportOnly: true));
    }
  }

  Future<void> _loadReports(int generation) {
    _interrupted = false;
    return _report.load(
      _operation(generation),
      onBoard: () => _onBoard,
      changed: () => _reportChanges.value++,
    );
  }

  Future<void> _pickReportRange() async {
    final generation = _generation;
    final range = _report.range;
    final selected = await pickCardDates(
      context,
      DateTimeRange(start: range.start, end: range.end),
      report: true,
    );
    if (selected == null || !_current(generation) || !_onBoard) return;
    try {
      _requestReport(ReportRange.custom(selected.start, selected.end));
    } on CardFailure catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Widget _previewWallet(WikiDesign draft) => _board(draft: draft);

  Widget _editPanel(WikiDesign design, WalletPanel panel, WalletField? focus) =>
      switch (panel) {
        WalletPanel.balance => walletBalance(
          context,
          profile: _profile,
          hidden: _hidden,
          layout: design.wallet,
          tones: _walletTones(panel, design),
        ),
        WalletPanel.electricity => _meter(wide: false, draft: design),
        WalletPanel.report => _board(
          draft: design,
          reportOnly: true,
          focus: focus,
        ),
      };

  Widget _board({
    WikiDesign? draft,
    bool reportOnly = false,
    WalletField? focus,
  }) {
    final layout = widget.wallet ? draft?.wallet ?? _layout : null;
    if (layout != null && layout.visible.isEmpty) {
      return const Center(child: BalancedText('所有板块已隐藏'));
    }
    final summary = ReportSummary(
      !reportOnly && layout?.shows(WalletPanel.balance) == true
          ? walletBalance(
              context,
              profile: _profile,
              hidden: _hidden,
              layout: layout!,
              tones: _walletTones(WalletPanel.balance, draft),
            )
          : null,
      !reportOnly && layout?.shows(WalletPanel.electricity) == true
          ? ({required bool wide}) => _meter(wide: wide, draft: draft)
          : null,
    );
    return ValueListenableBuilder(
      valueListenable: _reportChanges,
      builder: (_, _, _) => ReportBoard(
        preview: draft != null,
        inlineReport: reportOnly,
        focus: focus,
        initialView: draft == null ? (false, false) : _reportView,
        onViewChanged: draft == null ? (view) => _reportView = view : null,
        layout: layout,
        balance: summary.balance,
        meter: summary.meter,
        range: _report.range,
        reports: _report.book,
        tones: widget.wallet
            ? _walletTones(WalletPanel.report, draft)
            : _toolColors,
        hidden: _hidden,
        busy: _busy,
        stage: _stage,
        error: _error,
        compareError: _report.compareError,
        onRange: _requestReport,
        onPick: _pickReportRange,
        onRefresh: () => _requestReport(_report.range, refresh: true),
        onCompare: () => _requestReport(_report.range, compare: true),
      ),
    );
  }

  Widget _walletBody() {
    if (_profile == null || _meters.choosing) {
      return ListView(
        padding: _insets,
        children: [
          if (_error case final error?)
            CardWarning(error, onRetry: _busy ? null : () => _run(_refresh)),
          if (_busy) CardStage(_stage),
          if (_meters.choosing) _meter(wide: false),
        ],
      );
    }
    if (_layout.visible.isEmpty) {
      return const Center(child: BalancedText('点右上角的编辑图标添加板块'));
    }
    return _board();
  }

  AreaColors _walletTones(WalletPanel panel, [WikiDesign? draft]) {
    final c = Theme.of(context).colorScheme;
    return panel.colors(
      draft ?? _walletDesign,
      c,
      WikiStyle.classic(context) ? c.surface : c.panel,
    );
  }

  static final _tool = WikiDesign.tool('/services/campus-card');
  EdgeInsets get _insets =>
      EdgeInsets.fromLTRB(16, context.design.spacing(8), 16, 28);

  AreaColors get _toolColors {
    final colors = Theme.of(context).colorScheme;
    return context.design.resolve(
      _tool,
      colors,
      parent: ColorZone.life,
      fill: WikiStyle.classic(context) ? colors.surface : colors.panel,
    );
  }

  Widget _amountVisibility(AreaColors tones) => IconButton(
    color: tones.muted,
    onPressed: () => setState(() {
      _hidden = !_hidden;
      widget.memory?.hidden = _hidden;
    }),
    icon: Icon(
      _hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
    ),
    tooltip: _hidden ? '显示金额' : '隐藏金额',
  );

  Widget _entry(CardAccess? client) => cardEntry(
    context,
    client,
    loggedIn: widget.store.loggedIn,
    localAccess: widget.store.hasLocalAccess,
    schoolRequired: _schoolRequired,
    tones: _toolColors,
    insets: _insets,
    message: _error,
    password: _password,
    busy: _busy,
    remember: _connection.remember,
    onSchoolLogin: _schoolLogin,
    onRetry: _initialize,
    onSubmit: _login,
    onRemember: (v) => setState(() => _connection.remember = v),
  );

  Widget _overview() => cardOverview(
    context,
    inDetail: _inDetail,
    busy: _busy,
    hidden: _hidden,
    tones: _toolColors,
    insets: _insets,
    stage: _stage,
    profile: _profile,
    error: _error,
    onOpen: _open,
    onRefresh: () => _run(_refresh),
    buildMeter: _meter,
    visibility: _amountVisibility,
  );

  Widget _meter({required bool wide, WikiDesign? draft}) => meterPanel(
    context,
    _meters,
    wide: wide,
    hidden: _hidden,
    busy: _busy,
    preview: draft != null,
    showAddress: (draft?.wallet ?? _layout).includes(WalletField.address),
    walletTones: widget.wallet
        ? _walletTones(WalletPanel.electricity, draft)
        : null,
    onRoot: () => _run(_chooseRoot),
    onRefresh: () => _run(_refresh),
    onCancel: () => setState(() => _meters.choosing = false),
    onBack: () => _run(
      (g) => _choicesFor(g, _meters.path.sublist(0, _meters.path.length - 1)),
    ),
    onChoose: _choose,
  );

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
            child: CardPageWidth(
              width: 520,
              child: _busy
                  ? Center(
                      child: SingleChildScrollView(child: CardStage(_stage)),
                    )
                  : _entry(client),
            ),
          );
    final boardWidth = WikiPageWidth.results(context, compact: 1080);
    Widget buildPage(BuildContext context, bool editing) {
      Widget editableBody(Widget body) => !widget.wallet
          ? body
          : Stack(
              key: const ValueKey('wallet-editor'),
              fit: StackFit.expand,
              children: [
                Offstage(
                  offstage: editing,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (event) {
                      if (!editing &&
                          event.depth == 0 &&
                          event.metrics.axis == Axis.vertical) {
                        _walletOffset = event.metrics.pixels;
                      }
                      return false;
                    },
                    child: TickerMode(enabled: !editing, child: body),
                  ),
                ),
                if (editing)
                  WalletEditor(
                    key: ValueKey(_editSession),
                    initialOffset: _walletOffset,
                    draft: _draft,
                    saving: _saving,
                    onChanged: (v) {
                      if (mounted && _editing && !_saving)
                        setState(() => _draft = v);
                    },
                    panelBuilder: showContent && _profile != null
                        ? _editPanel
                        : null,
                    preview: showContent && _profile != null
                        ? _previewWallet
                        : null,
                  ),
              ],
            );
      final editor = dashboardEditBar(
        title: '编辑钱包',
        saving: _saving,
        onCancel: () => _editWallet(false),
        onReset: () {
          if (!_saving) setState(() => _draft = resetWalletDesign(_draft));
        },
        onDone: () => _saveWallet(_draft),
      );
      final regular = AppBar(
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
              onPressed: _busy && !_report.compare
                  ? null
                  : () => _requestReport(_report.range, refresh: true),
              icon: const Icon(Icons.refresh_rounded),
            ),
          ] else if (!widget.wallet && signedIn)
            IconButton(
              tooltip: '退出一卡通',
              onPressed: _busy ? null : _logout,
              icon: const Icon(Icons.logout_rounded),
            ),
          if (widget.wallet && !_meters.choosing)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: IconButton(
                tooltip: '编辑钱包',
                onPressed: () => _editWallet(true),
                icon: const Icon(Icons.edit_outlined),
              ),
            ),
        ],
      );
      return Scaffold(
        appBar: widget.wallet
            ? DashboardToolbar(
                normal: regular,
                editor: editor,
                editing: _editing,
                wallet: true,
              )
            : regular,
        body: editableBody(
          SafeArea(
            top: false,
            // The outer Scaffold already includes the floating dock in padding.
            // Let charts scroll behind it and inset only the last list item.
            bottom:
                !(widget.wallet &&
                    signedIn &&
                    _profile != null &&
                    !_meters.choosing),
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
                            ? const DelayedLoading(
                                child: LinearProgressIndicator(),
                              )
                            : null,
                      ),

                    Expanded(
                      // The tab deck already animates wallet entry. Restoring a
                      // session only fills this body, never turns a second page.
                      child: widget.wallet
                          ? showContent
                                ? ArchiveBatch(
                                    playOnMount: true,
                                    revision: _meters.choosing
                                        ? _meters.choices
                                        : null,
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
                                        _meters.reading,
                                        _meters.choices,
                                        detail,
                                        _meters.choosing,
                                      ),
                                      child: WikiSlidingPanes(
                                        showSecond: detail,
                                        keepSecond: false,
                                        first: _overview(),
                                        second:
                                            _section == CardSection.dashboard
                                            ? _board()
                                            : CardPageWidth(
                                                width: _detail.readingNotice
                                                    ? 760
                                                    : WikiPageWidth.results(
                                                        context,
                                                        compact: 760,
                                                      ),
                                                child: ArchiveBatch(
                                                  revision: (
                                                    _section,
                                                    _detail.transactions,
                                                    _detail.spending,
                                                    _detail.bills,
                                                    _detail.notices,
                                                    _detail.notice,
                                                    _detail.info,
                                                    _detail.readingNotice,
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
        ),
      );
    }

    return WikiPopScope(
      canPop: !detail && !_editing,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_editing) {
          _editWallet(false);
        } else if (detail) {
          _back();
        }
      },
      child: widget.wallet
          ? DashboardMorph(editing: _editing, builder: buildPage)
          : buildPage(context, false),
    );
  }
}
