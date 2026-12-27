part of 'page.dart';

extension _ReportActions on _CampusCardQueryPageState {
  bool get _onBoard => widget.wallet
      ? widget.active && _showReport && _profile != null && !_choosing
      : _inDetail && _section == _Section.dashboard;

  void _requestReport(
    ReportRange range, {
    bool refresh = false,
    bool compare = false,
  }) {
    if (!_onBoard ||
        (compare && widget.wallet && !_layout.includes(WalletField.comparison)))
      return;
    if (!compare &&
        !refresh &&
        _error == null &&
        _reportRange.period == range.period &&
        _reportRange.dates == range.dates) {
      return;
    }
    final cached = !compare && !refresh && _reports.reuse(range) != null;
    _reportRevision++;
    _reportRange = range;
    _reportRefresh = refresh;
    _compare = compare;
    _compareError = _error = null;
    // The card transport is single-flight. An in-progress read checks the
    // revision after each page and takes the latest request before returning.
    if (_busy || cached) {
      _reportChanges.value++;
    } else {
      unawaited(_run(_loadReports, reportOnly: true));
    }
  }

  Future<void> _loadReports(int generation) async {
    _interrupted = false;
    final client = _client!;
    while (_current(generation) && _onBoard) {
      final revision = _reportRevision, range = _reportRange;
      bool active() =>
          _current(generation) && _onBoard && revision == _reportRevision;
      Future<SpendingReport?> read(
        ReportRange target, {
        bool refresh = false,
      }) => _reports.load(
        client.bills,
        target,
        active: active,
        refresh: refresh,
        progress: (page, pages) {
          final title = _compare ? '正在读取${target.label}' : '正在读取账单';
          _progress(pages == null ? title : '$title · 第 $page/$pages 页');
        },
      );
      try {
        if (!_compare) {
          await read(range, refresh: _reportRefresh);
        } else {
          for (int offset = -1; offset >= -4 && active(); offset--) {
            final target = range.shifted(offset, DateTime.now());
            if (target == null) break;
            await read(target);
            if (active()) _reportChanges.value++;
          }
        }
      } on CardFailure catch (e) {
        if (!_current(generation)) return;
        if (!client.authenticated || _requiresSchoolLogin(e)) rethrow;
        if (!active()) continue;
        if (!_compare) rethrow;
        _compareError = e.message;
      }
      if (active()) return;
    }
  }

  Future<void> _pickReportRange() async {
    final generation = _generation;
    final range = _reportRange;
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      initialDateRange: DateTimeRange(start: range.start, end: range.end),
      helpText: '统计日期',
      saveText: '查看',
      confirmText: '查看',
      calendarDelegate: const _CardCalendar(),
      builder: _datePickerHeader,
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

  Widget _board({WikiDesign? draft}) {
    final layout = widget.wallet ? draft?.wallet ?? _layout : null;
    if (layout != null && layout.visible.isEmpty) {
      return const Center(child: BalancedText('所有板块已隐藏'));
    }
    // Memoize these only for the life of this parent build. Period changes
    // and bill pagination reuse them. Privacy, account and layout changes
    // rebuild the parent and immediately supply the new summaries.
    final balance = layout?.shows(WalletPanel.balance) == true
        ? _walletBalance(draft)
        : null;
    late final compactMeter = _meter(wide: false, draft: draft);
    late final wideMeter = _meter(wide: true, draft: draft);
    return ValueListenableBuilder(
      valueListenable: _reportChanges,
      builder: (_, _, _) => _ReportBoard(
        preview: draft != null,
        layout: layout,
        balance: balance,
        meter: layout?.shows(WalletPanel.electricity) == true
            ? ({required bool wide}) => wide ? wideMeter : compactMeter
            : null,
        range: _reportRange,
        reports: _reports,
        tones: widget.wallet
            ? _walletTones(WalletPanel.report, draft)
            : _toolColors,
        hidden: _hidden,
        busy: _busy,
        stage: _stage,
        error: _error,
        compareError: _compareError,
        onRange: _requestReport,
        onPick: _pickReportRange,
        onRefresh: () => _requestReport(_reportRange, refresh: true),
        onCompare: () => _requestReport(_reportRange, compare: true),
      ),
    );
  }
}
