import 'archive_motion.dart';
import 'responsive_layout.dart';
import 'balanced_text.dart';

import 'package:flutter/material.dart';

import 'wiki_motion.dart';

import 'academic.dart';
import 'blog_surface.dart';
import 'campus_service_views.dart';
import 'foundation_service_page.dart';
import 'laundry_follow.dart';
import 'laundry_categories.dart';
import 'laundry_inventory.dart';

List<Json> _records(Object? value) => value is List
    ? value
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList()
    : [];
String _text(Object? value) => value is String || value is num ? '$value' : '';

class _Devices {
  Json? result;
  bool busy = false;
  String? error;
}

class LaundryPage extends StatefulWidget {
  const LaundryPage({required this.store, this.mark, super.key});
  final AcademicStore store;
  final WikiPageMark? mark;
  @override
  State<LaundryPage> createState() => _LaundryPageState();
}

class _LaundryPageState extends State<LaundryPage> with WidgetsBindingObserver {
  bool _ready = false, _startupError = false, _ordersBusy = false;
  bool _needsLogin = false, _childOpen = false, _saving = false;
  String? _ordersError;
  List<Json> _orders = [];
  // All building filters at a shop use the same live device response.
  final _devices = <String, _Devices>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _ready &&
        !_childOpen &&
        ModalRoute.of(context)?.isCurrent == true)
      _refresh();
  }

  Future<void> _initialize() async {
    try {
      if (!widget.store.initialized) await widget.store.init();
      if (!mounted) return;
      setState(() {
        _ready = true;
        _startupError = false;
      });
      await _refresh();
    } catch (_) {
      if (mounted) setState(() => _startupError = true);
    }
  }

  Future<void> _refresh() async {
    if (!_ready || _childOpen) return;
    await Future.wait([
      _loadOrders(),
      for (final follow in widget.store.laundryFollows) _loadDevices(follow),
    ]);
  }

  Future<void> _loadOrders() async {
    if (_ordersBusy || !mounted) return;
    setState(() {
      _ordersBusy = true;
      _ordersError = null;
    });
    try {
      final result = await widget.store.queryService(
        'laundry-orders',
        options: {'running': true},
      );
      if (result['rows'] is! List) throw const FormatException();
      if (mounted)
        setState(() {
          _orders = _records(result['rows']);
          _needsLogin = false;
        });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _orders = [];
        _needsLogin =
            error is AcademicApiException &&
            {
              'laundry_login_required',
              'invalid_credential',
            }.contains(error.code);
        _ordersError = _needsLogin ? null : '订单加载失败';
      });
    } finally {
      if (mounted) setState(() => _ordersBusy = false);
    }
  }

  Future<void> _loadDevices(LaundryFollow follow) async {
    final state = _devices.putIfAbsent(follow.shopId, _Devices.new);
    if (state.busy || !mounted) return;
    setState(() {
      state.busy = true;
      state.error = null;
    });
    try {
      final result = await widget.store.queryService(
        'laundry-devices',
        options: {
          'shopId': follow.shopId,
          'shopName': follow.shopName,
          if (follow.machineCount != null) 'machineCount': follow.machineCount,
        },
      );
      if (result['availableDevices'] is! List) throw const FormatException();
      final display = await widget.store.rememberLaundryDevices(
        follow.shopId,
        _records(result['availableDevices']),
        all: result['allDevices'] is List
            ? _records(result['allDevices'])
            : null,
      );
      if (mounted && identical(_devices[follow.shopId], state))
        setState(() => state.result = {...result, 'displayDevices': display});
    } catch (_) {
      if (mounted && identical(_devices[follow.shopId], state)) {
        setState(() {
          state.result = null;
          state.error = '设备加载失败';
        });
      }
    } finally {
      if (mounted && identical(_devices[follow.shopId], state))
        setState(() => state.busy = false);
    }
  }

  Future<void> _openAccount({bool login = false, String? orderId}) async {
    if (_childOpen) return;
    setState(() => _childOpen = true);
    try {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => FoundationServicePage(
            store: widget.store,
            resource: orderId != null ? 'laundry-order' : 'laundry-orders',
            title: orderId != null
                ? '洗衣订单详情'
                : login
                ? '胖乖登录'
                : '我的洗衣',
            options: {
              if (orderId != null) 'orderId': orderId,
              if (login) 'running': true,
            },
            returnAfterLaundryLogin: login,
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _childOpen = false);
        await _loadOrders();
      }
    }
  }

  void _notice(String message) {
    if (mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _browse() async {
    if (!_ready || _childOpen) return;
    setState(() => _childOpen = true);
    try {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (picker) => FoundationServicePage(
            store: widget.store,
            resource: 'laundry-shops',
            options: const {'page': 1},
            title: '选择洗衣点',
            onLaundryShopSelected: (shop) => Navigator.of(picker).push(
              MaterialPageRoute<void>(
                builder: (_) => FoundationServicePage(
                  store: widget.store,
                  resource: 'laundry-devices',
                  title: '空闲洗衣机',
                  options: shop,
                ),
              ),
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _childOpen = false);
    }
  }

  Future<void> _add() async {
    if (!_ready || _childOpen || _saving) return;
    setState(() => _childOpen = true);
    try {
      final shop = await Navigator.of(context).push<Json>(
        MaterialPageRoute(
          builder: (pickerContext) => FoundationServicePage(
            store: widget.store,
            resource: 'laundry-shops',
            title: '添加关注',
            options: const {'page': 1},
            onLaundryShopSelected: (shop) =>
                Navigator.of(pickerContext).pop(shop),
          ),
        ),
      );
      if (!mounted || shop == null) return;
      final selected = await showDialog<String>(
        context: context,
        builder: (_) => _FollowDialog(widget.store, shop),
      );
      if (!mounted || selected == null) return;
      final follow = LaundryFollow.fromJson({...shop, 'filter': selected});
      if (follow == null) {
        _notice('洗衣点信息不完整');
        return;
      }
      if (widget.store.laundryFollows.any((item) => item.id == follow.id)) {
        _notice('已关注该地点');
        return;
      }
      await widget.store.addLaundryFollow(follow);
      if (!mounted) return;
      setState(() {});
      await _loadDevices(follow);
    } catch (_) {
      _notice('关注保存失败，请重试');
    } finally {
      if (mounted) setState(() => _childOpen = false);
    }
  }

  Future<void> _remove(LaundryFollow follow) async {
    if (_saving) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('取消关注？'),
        content: Text(
          '${follow.shopName}\n${laundryFilterLabel(follow.filter)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('保留'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('取消关注'),
          ),
        ],
      ),
    );
    if (!mounted || confirm != true) return;
    setState(() => _saving = true);
    try {
      await widget.store.removeLaundryFollow(follow.id);
      if (mounted)
        setState(() {
          if (!widget.store.laundryFollows.any(
            (item) => item.shopId == follow.shopId,
          )) {
            _devices.remove(follow.shopId);
          }
        });
    } catch (_) {
      _notice('取消关注失败，请重试');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _logout() async {
    if (_ordersBusy) return;
    setState(() => _ordersBusy = true);
    try {
      await widget.store.queryService(
        'laundry-login',
        options: {'action': 'clear'},
      );
      if (mounted)
        setState(() {
          _needsLogin = true;
          _orders = [];
          _ordersError = null;
        });
    } catch (_) {
      _notice('退出失败，请重试');
    } finally {
      if (mounted) setState(() => _ordersBusy = false);
    }
  }

  Widget _myLaundry() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: ArchiveText('我的洗衣', style: theme.textTheme.titleLarge),
            ),
            IconButton(
              tooltip: '刷新我的洗衣',
              onPressed: !_ready || _ordersBusy || _childOpen
                  ? null
                  : _loadOrders,
              icon: const Icon(Icons.refresh_rounded),
            ),
            if (_ready && !_needsLogin && !_ordersBusy && _ordersError == null)
              PopupMenuButton<String>(
                popUpAnimationStyle: WikiMotion.menuStyle(context),
                tooltip: '洗衣订单与账号',
                onSelected: (value) {
                  if (value == 'orders') {
                    _openAccount();
                  } else {
                    _logout();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'orders', child: Text('全部订单')),
                  PopupMenuItem(value: 'logout', child: Text('退出胖乖账号')),
                ],
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (!_ready || _ordersBusy)
          const BlogPanel(
            Center(
              child: Padding(
                padding: EdgeInsets.all(8),
                child: CircularProgressIndicator(),
              ),
            ),
          )
        else if (_needsLogin)
          BlogPanel(
            Row(
              children: [
                const Expanded(child: BalancedText('登录胖乖查看订单')),
                TextButton(
                  onPressed: _childOpen
                      ? null
                      : () => _openAccount(login: true),
                  child: const ArchiveText('登录'),
                ),
              ],
            ),
            quiet: true,
          )
        else if (_ordersError != null)
          BlogPanel(
            Row(
              children: [
                Expanded(child: ArchiveText(_ordersError!)),
                TextButton(
                  onPressed: _loadOrders,
                  child: const ArchiveText('重试'),
                ),
              ],
            ),
          )
        else if (_orders.isEmpty)
          const BlogPanel(ArchiveText('暂无进行中的订单'), quiet: true)
        else
          for (final order in _orders)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: LaundryOrderCard(
                title: _text(order['title']),
                fields: {
                  for (final field in _records(order['fields']))
                    _text(field['name']): _text(field['value']),
                },
                onOpen: _childOpen
                    ? null
                    : () {
                        final action = order['action'];
                        final options = action is Map
                            ? action['options']
                            : null;
                        final id = options is Map
                            ? _text(options['orderId'])
                            : '';
                        if (id.isNotEmpty) _openAccount(orderId: id);
                      },
              ),
            ),
      ],
    );
  }

  Widget _followCard(LaundryFollow follow) {
    final state = _devices[follow.shopId];
    final available = _records(state?.result?['availableDevices'])
        .where(
          (device) =>
              matchesLaundryFilter(_text(device['name']), follow.filter),
        )
        .toList();
    final all = state?.result?['allDevices'];
    final confirmedCount = confirmedLaundryBuildingCount(
      follow.shopId,
      follow.filter,
    );
    final display = _records(state?.result?['displayDevices'])
        .where(
          (device) =>
              matchesLaundryFilter(_text(device['name']), follow.filter),
        )
        .toList();
    // A complete device list takes precedence over the counts saved at
    // follow time. The displayed inventory also retains later removals.
    final total = all is List
        ? _records(all)
              .where(
                (device) =>
                    matchesLaundryFilter(_text(device['name']), follow.filter),
              )
              .length
        : follow.filter.isEmpty
        ? follow.machineCount
        : confirmedCount != null
        ? display.length
        : null;
    return Padding(
      key: ValueKey('laundry-follow-${follow.id}'),
      padding: const EdgeInsets.only(bottom: 16),
      child: ArchiveBatch(
        revision: state?.result,
        child: BlogPanel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: ArchiveText(
                      follow.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  PopupMenuButton<String>(
                    popUpAnimationStyle: WikiMotion.menuStyle(context),
                    tooltip: '管理关注',
                    enabled: !_saving,
                    onSelected: (value) {
                      if (value == 'remove') {
                        _remove(follow);
                      } else {
                        showDialog<void>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const ArchiveText('洗衣点信息'),
                            content: ArchiveText(
                              '${follow.shopName}\n${laundryFilterLabel(follow.filter)}',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const ArchiveText('关闭'),
                              ),
                            ],
                          ),
                        );
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'info', child: ArchiveText('洗衣点信息')),
                      PopupMenuItem(
                        value: 'remove',
                        child: ArchiveText('取消关注'),
                      ),
                    ],
                  ),
                  TextButton(
                    onPressed: state?.busy == true
                        ? null
                        : () => _loadDevices(follow),
                    child: const ArchiveText('刷新'),
                  ),
                ],
              ),
              if (state == null || state.busy)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (state.error != null)
                ArchiveText(state.error!)
              else ...[
                ArchiveText(
                  '${available.length} 台空闲${total == null ? '' : ' · 共 $total 台'}',
                ),
                if (all is! List &&
                    confirmedCount == null &&
                    (follow.machineCount == null ||
                        _records(state.result?['displayDevices']).length <
                            follow.machineCount!))
                  ArchiveText(
                    '设备名单补充中',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                const Divider(height: 24),
                if (display.isEmpty)
                  const ArchiveText('暂无设备记录')
                else
                  LayoutBuilder(
                    builder: (context, bounds) {
                      final columns =
                          MediaQuery.textScalerOf(context).scale(16) > 23
                          ? 1
                          : 2;
                      final width =
                          (bounds.maxWidth - (columns - 1) * 8) / columns - .01;
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final device in display)
                            SizedBox(
                              width: width,
                              child: BlogPanel(
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: 40,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.circle,
                                        size: 8,
                                        color: device['available'] == true
                                            ? blogTint(context, 180)
                                            : Theme.of(context)
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: ArchiveText(
                                          _text(device['name']),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      ArchiveText(_text(device['statusLabel'])),
                                    ],
                                  ),
                                ),
                                hue: device['available'] == true ? 180 : 220,
                                quiet: device['available'] != true,
                                padding: const EdgeInsets.all(12),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
              ],
            ],
          ),
          quiet: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: WikiPageTitle('洗衣机', mark: widget.mark)),
    body: SafeArea(
      top: false,
      bottom: false,
      child: WikiPageWidth(
        maxWidth: WikiPageWidth.results(context),
        child: ArchiveBatch(
          revision: (_ready, _orders),
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                16 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                WikiSections(
                  firstFlex: 2,
                  secondFlex: 3,
                  compactGap: 0,
                  first: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_startupError)
                        BlogPanel(
                          TextButton(
                            onPressed: _initialize,
                            child: const Text('加载失败，重试'),
                          ),
                        )
                      else ...[
                        FilledButton.icon(
                          icon: const Icon(Icons.search),
                          label: const BalancedText(
                            '按楼栋查空闲洗衣机',
                            textAlign: TextAlign.center,
                          ),
                          onPressed: !_ready || _childOpen ? null : _browse,
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: ArchiveText(
                            '查空闲无需登录或关注',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (WikiPageWidth.tablet(context) ||
                            (_orders.isNotEmpty && !_needsLogin))
                          _myLaundry(),
                      ],
                    ],
                  ),
                  second: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ArchiveText(
                        '关注的洗衣机',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      if (_ready && widget.store.laundryFollows.isEmpty)
                        const BlogPanel(
                          BalancedText('关注常用楼栋后，在这里查看空闲数。'),
                          quiet: true,
                        ),
                      for (final follow in widget.store.laundryFollows)
                        _followCard(follow),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        key: const ValueKey('laundry-add-follow'),
                        onPressed: !_ready || _childOpen || _saving
                            ? null
                            : _add,
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('添加关注'),
                      ),
                      if (!WikiPageWidth.tablet(context) &&
                          !_startupError &&
                          (_orders.isEmpty || _needsLogin)) ...[
                        const SizedBox(height: 16),
                        _myLaundry(),
                      ],
                    ],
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

class _FollowDialog extends StatefulWidget {
  const _FollowDialog(this.store, this.shop);
  final AcademicStore store;
  final Json shop;
  @override
  State<_FollowDialog> createState() => _FollowDialogState();
}

class _FollowDialogState extends State<_FollowDialog> {
  String _area = '', _building = '';
  List<LaundryArea> _areas = [];
  bool _loading = true, _failed = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final result = await widget.store.queryService(
        'laundry-devices',
        options: widget.shop,
      );
      if (result['availableDevices'] is! List) throw const FormatException();
      final display = await widget.store.rememberLaundryDevices(
        _text(widget.shop['shopId']),
        _records(result['availableDevices']),
        all: result['allDevices'] is List
            ? _records(result['allDevices'])
            : null,
      );
      final areas = laundryAreas(_text(widget.shop['shopId']), [
        ...display,
        ..._records(result['allDevices']),
        ..._records(result['availableDevices']),
      ]);
      if (mounted) setState(() => _areas = areas);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('添加关注'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_text(widget.shop['shopName'])),
          const SizedBox(height: 16),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(),
            )
          else if (_failed) ...[
            const Text('楼栋加载失败'),
            TextButton(onPressed: _load, child: const Text('重新加载')),
          ] else ...[
            DropdownButtonFormField<String>(
              key: const ValueKey('laundry-follow-area'),
              initialValue: _area,
              isExpanded: true,
              decoration: const InputDecoration(labelText: '区域'),
              items: [
                const DropdownMenuItem(value: '', child: Text('全部区域')),
                for (final area in _areas)
                  DropdownMenuItem(value: area.key, child: Text(area.label)),
              ],
              onChanged: (value) => setState(() {
                _area = value ?? '';
                _building = '';
              }),
            ),
            if (_areas.where((item) => item.key == _area).firstOrNull
                case final area?)
              if (area.buildings.isNotEmpty) ...[
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  key: ValueKey('laundry-follow-building-$_area'),
                  initialValue: _building,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: '楼栋'),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('全部楼栋')),
                    for (final building in area.buildings)
                      DropdownMenuItem(
                        value: '$building',
                        child: Text('${area.key}$building楼'),
                      ),
                  ],
                  onChanged: (value) => setState(() => _building = value ?? ''),
                ),
              ],
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('取消'),
      ),
      FilledButton(
        onPressed: _loading || _failed
            ? null
            : () => Navigator.pop(
                context,
                _building.isEmpty ? _area : '$_area$_building-',
              ),
        child: const Text('添加关注'),
      ),
    ],
  );
}
