part of 'page.dart';

extension _CardViews on _CampusCardQueryPageState {
  static final _tool = WikiDesign.tool('/services/campus-card');
  Widget get _space => SizedBox(height: context.design.spacing(12));
  EdgeInsets get _insets =>
      EdgeInsets.fromLTRB(16, context.design.spacing(8), 16, 28);

  Widget _entry(CardAccess? client) {
    final remote = client != null && !client.canRemember;
    final id = client?.account;
    final student = id != null && RegExp(r'^\d{7,}$').hasMatch(id)
        ? '${id.substring(0, 3)}••••${id.substring(id.length - 3)}'
        : id;
    final accountMissing = client == null && !widget.store.loggedIn;
    final loginNeeded =
        _schoolRequired && (accountMissing || !widget.store.hasLocalAccess);
    final classic = WikiStyle.classic(context);
    final compact =
        MediaQuery.sizeOf(context).height < 510 ||
        MediaQuery.viewInsetsOf(context).bottom > 0;
    final colors = Theme.of(context).colorScheme;
    final tones = _toolColors;
    return WikiFormList(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: classic ? const EdgeInsets.all(20) : _insets,
      children: [
        if (!classic && !compact && client == null)
          Padding(
            padding: EdgeInsets.symmetric(vertical: context.design.spacing(18)),
            child: Center(
              child: AreaContent(
                tones,
                child: const ExpressiveBadge(
                  Icons.credit_card_rounded,
                  size: 72,
                  lobes: 10,
                ),
              ),
            ),
          )
        else
          const SizedBox.shrink(),
        BlogPanel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  student == null ? '校园一卡通' : '学号 $student',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 6),
              BalancedText(
                client == null
                    ? '登录学校账号后，查询一卡通余额、交易记录和宿舍电量。'
                    : '一卡通与教务处使用不同密码。初始密码为身份证号后六位。',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
              if (remote) ...[
                const SizedBox(height: 6),
                const BalancedText('学号已自动填入。密码将通过 Wiki 教务服务提交给学校。'),
              ],
              if (_error case final error?) _CardWarning(error),
              SizedBox(height: context.design.spacing(client == null ? 20 : 6)),
              if (client == null) ...[
                FilledButton.icon(
                  onPressed: loginNeeded ? _schoolLogin : _initialize,
                  icon: Icon(
                    loginNeeded ? Icons.school_outlined : Icons.refresh,
                  ),
                  label: BalancedText(
                    loginNeeded
                        ? accountMissing
                              ? '登录学校账号'
                              : '使用本机学校登录'
                        : '重新读取学校身份',
                  ),
                ),
                if (!accountMissing && !widget.store.hasLocalAccess)
                  TextButton(
                    onPressed: _schoolRequired ? _initialize : _schoolLogin,
                    child: BalancedText(
                      _schoolRequired ? '重试网页登录' : '使用本机学校登录',
                    ),
                  ),
              ],
              if (client != null) ...[
                _CardPin(
                  controller: _password,
                  enabled: !_busy,
                  tones: tones,
                  onSubmit: _login,
                ),
                if (client.canRemember)
                  wikiSwitchTile(
                    context,
                    key: const ValueKey('campus-card-remember'),
                    value: _remember,
                    contentPadding: EdgeInsets.zero,
                    onChanged: _busy
                        ? null
                        : (value) => _change(() => _remember = value),
                    title: const BalancedText('在本机记住密码'),
                  ),
                _space,
                ValueListenableBuilder(
                  valueListenable: _password,
                  builder: (context, value, _) => FilledButton.icon(
                    onPressed: _busy || value.text.length != cardPinLength
                        ? null
                        : _login,
                    style: FilledButton.styleFrom(
                      backgroundColor: tones.accentChanged
                          ? tones.accent
                          : null,
                      foregroundColor: tones.accentChanged
                          ? tones.onAccent
                          : null,
                      minimumSize: const Size(0, 50),
                    ),
                    icon: const Icon(Icons.login_rounded),
                    label: const BalancedText(
                      '登录并查询',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ],
          ),
          quiet: true,
          padding: EdgeInsets.all(context.design.spacing(18).clamp(14.0, 22.0)),
        ),
      ],
    );
  }

  Widget _overview() {
    return RefreshIndicator(
      onRefresh: () => _run(_refresh),
      child: ListView(
        key: const PageStorageKey('campus-card-home'),
        padding: _insets,
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          if (_error != null && !_inDetail)
            _CardWarning(_error!, onRetry: _busy ? null : () => _run(_refresh)),
          LayoutBuilder(
            builder: (context, bounds) {
              final em = MediaQuery.textScalerOf(context).scale(16);
              final gap = context.design.spacing(12);
              final wide =
                  bounds.maxWidth >= 660 && bounds.maxWidth >= 30 * em + gap;
              final width = wide
                  ? (bounds.maxWidth - gap) / 2
                  : bounds.maxWidth;
              // Keyed siblings keep the expanded details and room search when
              // rotating, resizing split screen or changing accessibility text.
              final tone = _toolColors;
              final summary = SizedBox(
                key: const ValueKey('campus-card-balance'),
                width: width,
                child: _balance(tone),
              );
              final meter = SizedBox(
                key: const ValueKey('campus-card-meter'),
                width: width,
                child: _meter(wide: wide),
              );
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  summary,
                  if (wide) meter,
                  if (_busy && !_inDetail)
                    SizedBox(width: bounds.maxWidth, child: _Stage(_stage)),
                  SizedBox(
                    key: const ValueKey('campus-card-tools'),
                    width: bounds.maxWidth,
                    child: _menu(tone),
                  ),
                  if (!wide) meter,
                ],
              );
            },
          ),
        ],
      ),
    );
  }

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
    onPressed: () => _change(() {
      _hidden = !_hidden;
      widget.memory?.hidden = _hidden;
    }),
    icon: Icon(
      _hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
    ),
    tooltip: _hidden ? '显示金额' : '隐藏金额',
  );

  Widget _balance(AreaColors tones) {
    final profile = _profile;
    return BlogPanel(
      Builder(
        builder: (context) {
          final text = Theme.of(context).textTheme;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: ArchiveText(
                      '余额',
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  _amountVisibility(tones),
                  IconButton(
                    color: tones.emphasis,
                    onPressed: _busy ? null : () => _run(_refresh),
                    icon: const Icon(Icons.refresh_rounded),
                    tooltip: '刷新',
                  ),
                ],
              ),
              LayoutBuilder(
                builder: (context, bounds) {
                  final value = _hidden || profile?.balance != null
                      ? FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: ArchiveText(
                            _hidden ? '•••• 元' : '${profile!.balance} 元',
                            style: text.displaySmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: tones.emphasis,
                            ),
                          ),
                        )
                      : !_busy
                      ? const BalancedText('学校暂未返回余额。')
                      : const SizedBox.shrink();
                  final open = FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      backgroundColor: tones.tint,
                      foregroundColor: tones.onTint,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                    ),
                    icon: const Icon(Icons.insights_rounded, size: 18),
                    label: const Text('消费看板'),
                    onPressed: _busy ? null : () => _open(_Section.dashboard),
                  );
                  if (bounds.maxWidth <
                      76 + 14 * MediaQuery.textScalerOf(context).scale(14)) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [value, const SizedBox(height: 8), open],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: value),
                      const SizedBox(width: 8),
                      open,
                    ],
                  );
                },
              ),
              if (profile != null &&
                  (profile.details.isNotEmpty ||
                      profile.wallets.isNotEmpty)) ...[
                const SizedBox(height: 6),
                _Disclosure(
                  title: '一卡通资料',
                  child: Column(
                    children: [
                      for (final field in profile.details.entries)
                        _Pair(field.key, field.value),
                      for (final wallet in profile.wallets)
                        _Pair(
                          wallet.name,
                          _hidden
                              ? '•••• 元'
                              : wallet.balance == null
                              ? '余额未知'
                              : '${wallet.balance} 元',
                        ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
      quiet: true,
      tones: tones,
      padding: const EdgeInsets.fromLTRB(18, 8, 12, 10),
    );
  }

  Widget _meter({required bool wide, WikiDesign? draft}) {
    final fieldTheme = Theme.of(context);
    final colors = fieldTheme.colorScheme;
    final tones = widget.wallet
        ? _walletTones(WalletPanel.electricity, draft)
        : context.design.resolve(
            ColorZone.lists,
            colors,
            fill: WikiStyle.classic(context) ? colors.surface : colors.panel,
          );
    return BlogPanel(
      Builder(
        builder: (context) {
          final text = Theme.of(context).textTheme;
          final amount = text.displaySmall!;
          final address =
              _reading != null &&
                  !_choosing &&
                  (!widget.wallet ||
                      (draft?.wallet ?? _layout).includes(WalletField.address))
              ? _MeterAddress(_reading!, color: tones.muted)
              : null;
          final inline = wide && WikiPageWidth.tablet(context);
          final heading = <Widget>[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.bolt_rounded, color: tones.emphasis),
                const SizedBox(width: 6),
                ArchiveText(
                  '宿舍电费',
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            if (inline && address != null) ...[
              const SizedBox(width: 14),
              Expanded(child: address),
            ],
            if (!_choosing)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: tones.emphasis),
                onPressed: _busy
                    ? null
                    : () => _run(_meterError != null ? _refresh : _chooseRoot),
                child: ArchiveText(
                  _meterError != null
                      ? '重试'
                      : _reading == null
                      ? '选择房间'
                      : '重新选房',
                ),
              ),
          ];
          // Match the two action rows and balance line on wide screens. Let
          // multi-meter rooms, long addresses and search results grow freely.
          final minHeight = wide
              ? 2 * kMinInteractiveDimension +
                    6 +
                    MediaQuery.textScalerOf(context).scale(amount.fontSize!) *
                        (amount.height ?? 1.0)
              : 0.0;
          final contents = ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (inline)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: heading,
                  )
                else
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: heading,
                  ),
                if (_meterError != null && !_choosing) ...[
                  BalancedText(_meterError!),
                  if (_room != null)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: _busy ? null : () => _run(_chooseRoot),
                        child: const Text('重新选房'),
                      ),
                    ),
                ],
                if (_reading case final reading? when !_choosing) ...[
                  if (address != null && !inline)
                    Padding(
                      padding: const EdgeInsets.only(top: 4, bottom: 8),
                      child: address,
                    )
                  else
                    const SizedBox(height: 6),
                  ArchiveBatch(
                    playOnMount: widget.wallet && draft == null,
                    child: _MeterValues(reading, tones: tones, hidden: _hidden),
                  ),
                ],
                if (_choosing) ...[
                  if (_path.isNotEmpty)
                    BalancedText(_path.last.label, style: text.bodyMedium),
                  Wrap(
                    alignment: WrapAlignment.end,
                    children: [
                      if (_path.isNotEmpty)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: tones.emphasis,
                          ),
                          onPressed: _busy
                              ? null
                              : () => _run(
                                  (g) => _choicesFor(
                                    g,
                                    _path.sublist(0, _path.length - 1),
                                  ),
                                ),
                          icon: const Icon(Icons.arrow_back_rounded, size: 18),
                          label: const Text('上一级'),
                        ),
                      if (_reading != null || widget.wallet)
                        TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: tones.emphasis,
                          ),
                          onPressed: _busy
                              ? null
                              : () => _change(() => _choosing = false),
                          child: const Text('取消选房'),
                        ),
                    ],
                  ),
                  _RoomChoices(
                    key: ObjectKey(_choices),
                    fieldTheme: fieldTheme,
                    actionColor: tones.emphasis,
                    choices: _choices,
                    enabled: !_busy,
                    choose: _choose,
                  ),
                ],
              ],
            ),
          );
          if (!widget.wallet ||
              draft != null ||
              WikiMotion.reduced(context) ||
              context.design.transitions.forScene(MotionScene.cards) ==
                  PageEffect.none) {
            return contents;
          }
          // The first meter read can arrive after the wallet is on screen.
          // Grow this panel in place without moving the already visible balance.
          return AnimatedSize(
            alignment: Alignment.topCenter,
            duration: context.design.transitions.duration(
              const Duration(milliseconds: 220),
            ),
            curve: WikiMotion.ease,
            child: contents,
          );
        },
      ),
      quiet: true,
      tones: tones,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
    );
  }

  Widget _menu(AreaColors tone) {
    return IgnorePointer(
      ignoring: _busy,
      child: WikiToolGrid<_Section>(
        items: _Section.values.where((s) => s != _Section.dashboard).toList(),
        requested: 3,
        builder: (index, item, corners, width, font) => WikiToolTile(
          source: AreaContent(tone, child: BlogIcon(item.icon)),
          caption: item.label,
          tone: tone,
          corners: corners,
          width: width,
          font: font,
          onTap: () => _open(item),
        ),
      ),
    );
  }

  Widget _details() {
    final trade = _section == _Section.trades;
    final bill = _section == _Section.bills;
    final config = _tradeConfig;
    final page = _transactions, statement = _bills, notices = _notices;
    final options = _noticeTypes;
    final details = _info;
    final notice = _notice;
    Widget pager(int current, bool next, String title) => _Pager(
      current: current,
      hasNext: next,
      caption: title,
      onPage: _busy ? null : (index) => _run((g) => _loadSection(g, index)),
    );
    final list = ListView(
      key: ValueKey(_section),
      padding: _insets,
      children: [
        if (_error != null && _inDetail)
          _CardWarning(
            _error!,
            onRetry: _busy ? null : () => _run(_loadSection),
          ),
        if (trade || bill)
          Padding(
            padding: EdgeInsets.only(bottom: context.design.spacing(12)),
            child: WikiSections(
              firstFlex: 2,
              secondFlex: 3,
              compactGap: context.design.spacing(12),
              first: _DateFilter(_dates, onPressed: _busy ? null : _pickDates),
              second: trade
                  ? _FilterFields(
                      children: [
                        if (config != null && config.wallets.isNotEmpty)
                          _Select<CardWallet>(
                            label: '账户',
                            all: '一卡通交易',
                            selected: _wallet,
                            items: config.wallets,
                            selectedName: (item) => item.name,
                            name: (item) => _hidden || item.balance == null
                                ? item.name
                                : '${item.name} · ${item.balance} 元',
                            onChanged: _busy
                                ? null
                                : (value) {
                                    _wallet = value;
                                    _tradeType = null;
                                    _transactions = null;
                                    unawaited(_run(_loadTrades));
                                  },
                          ),
                        if (_availableTypes.isNotEmpty)
                          _Select<CardTradeType>(
                            label: '交易类型',
                            selected: _tradeType,
                            items: _availableTypes,
                            name: (item) => item.name,
                            onChanged: _busy
                                ? null
                                : (value) {
                                    _tradeType = value;
                                    _transactions = null;
                                    unawaited(_run(_loadTrades));
                                  },
                          ),
                      ],
                    )
                  : _BillFilters(
                      selected: _billType,
                      onChanged: _busy
                          ? null
                          : (type) {
                              if (_billType == type) return;
                              _billType = type;
                              _bills = null;
                              unawaited(_run(_loadSection));
                            },
                    ),
            ),
          ),
        if (trade) ...[
          if (page != null) ...[
            _TransactionList(page.items),
            pager(page.pageNo, page.hasNext, '共 ${page.total} 笔'),
            _space,
            FilledButton.tonalIcon(
              onPressed: _busy ? null : () => _run(_loadSpending),
              icon: const Icon(Icons.donut_large_rounded),
              label: const BalancedText('月度消费统计'),
            ),
            if (_spending case final groups?) ...[
              _space,
              if (groups.isEmpty)
                const _Empty('所选月份暂无消费记录。')
              else
                ExpressiveList(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Builder(
                        builder: (context) => BalancedText(
                          _monthLabel(_dates),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                    ),
                    ...WikiResultRows.group(context, [
                      for (final group in groups)
                        _Pair(
                          group.name,
                          group.amount == null ? '金额未知' : '${group.amount} 元',
                          inGroup: true,
                          subtitle: group.count == null
                              ? null
                              : '${group.count} 笔',
                        ),
                    ]),
                  ],
                ),
            ],
          ],
        ],
        if (bill) ...[
          if (statement != null) ...[
            _TransactionList(statement.items),
            if (statement.pages > 1)
              pager(
                statement.page,
                statement.hasNext,
                '共 ${statement.pages} 页',
              ),
          ],
        ],
        if (_section == _Section.notices) ...[
          if (options != null && options.isNotEmpty)
            _Select<CardTradeType>(
              label: '通知分类',
              all: '全部通知',
              selected: _noticeType,
              items: options,
              name: (item) => item.name,
              onChanged: _busy
                  ? null
                  : (value) {
                      _noticeType = value;
                      _notices = null;
                      unawaited(_run(_loadSection));
                    },
            ),
          if (notices != null) ...[
            if (notices.items.isEmpty)
              const _Empty('当前分类暂无通知。')
            else
              ExpressiveList(
                adaptive: true,
                children: [
                  for (final item in notices.items)
                    ListTile(
                      title: BalancedText(item.title),
                      subtitle: item.caption.isEmpty
                          ? null
                          : BalancedText(item.caption),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _busy
                          ? null
                          : () => _run((g) async {
                              _progress('正在读取通知');
                              final result = await _client!.notice(item.id);
                              if (_current(g) && _inDetail) {
                                _notice = result;
                                _readingNotice = true;
                              }
                            }),
                    ),
                ],
              ),
            if (notices.total > 0)
              pager(notices.page, notices.hasNext, '共 ${notices.total} 条'),
          ],
        ],
        if (_section.info != null && details != null)
          if (details.isEmpty)
            const _Empty('暂无一卡通招领记录。')
          else
            ExpressiveList(
              adaptive: true,
              children: [
                for (final entry in details.entries)
                  _Pair(entry.key, entry.value, inGroup: true),
              ],
            ),
        if (_busy && _inDetail) _Stage(_stage),
      ],
    );
    if (_section != _Section.notices) return list;
    return WikiSlidingPanes(
      showSecond: _readingNotice,
      keepSecond: false,
      first: list,
      second: notice == null
          ? const SizedBox.shrink()
          : ListView(
              key: ValueKey(notice.id),
              padding: _insets,
              children: [
                BlogPanel(
                  Builder(
                    builder: (context) {
                      final text = Theme.of(context).textTheme;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          BalancedText(
                            notice.title,
                            style: text.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (notice.caption.isNotEmpty) ...[
                            _space,
                            BalancedText(notice.caption, style: text.bodySmall),
                          ],
                          _space,
                          SelectableText(
                            notice.content?.isNotEmpty == true
                                ? notice.content!
                                : '暂无正文。',
                            style: text.bodyLarge?.copyWith(height: 1.65),
                          ),
                        ],
                      );
                    },
                  ),
                  quiet: true,
                  zone: ColorZone.lists,
                ),
              ],
            ),
    );
  }
}
