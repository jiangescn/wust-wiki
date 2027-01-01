import 'package:flutter/material.dart';

import '../academic/campus_source.dart';
import '../academic/models.dart';
import '../archive_motion.dart';
import '../balanced_text.dart';
import '../blog_surface.dart';
import '../laundry_follow.dart';
import '../responsive_layout.dart';
import 'devices.dart';
import 'follow_card.dart';
import 'follow_dialog.dart';
import 'orders.dart';

typedef LaundryQueryBuilder = Widget Function({
  required String resource,
  required String title,
  required Json options,
  bool returnAfterLaundryLogin,
  ValueChanged<Json>? onLaundryShopSelected,
});

class LaundryOverview extends StatefulWidget {
  const LaundryOverview({
    required this.store,
    required this.queryPage,
    this.mark,
    super.key,
  });
  final LaundrySource store;
  final LaundryQueryBuilder queryPage;
  final WikiPageMark? mark;
  @override
  State<LaundryOverview> createState() => _LaundryOverviewState();
}

class _LaundryOverviewState extends State<LaundryOverview>
    with WidgetsBindingObserver {
  bool _ready = false, _startupError = false, _ordersBusy = false;
  bool _needsLogin = false, _childOpen = false, _saving = false;
  String? _ordersError;
  List<Json>? _orders;
  // All building filters at a shop use the same live device response.
  final _devices = <String, LaundryDevices>{};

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
          _orders = laundryRows(result['rows']);
          _needsLogin = false;
        });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _orders = null;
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
    final state = _devices.putIfAbsent(follow.shopId, LaundryDevices.new);
    if (state.busy || !mounted) return;
    setState(() {
      state.busy = true;
      state.error = null;
    });
    try {
      final result = await readLaundryDevices(widget.store, {
        'shopId': follow.shopId,
        'shopName': follow.shopName,
        if (follow.machineCount != null) 'machineCount': follow.machineCount,
      });
      if (mounted && identical(_devices[follow.shopId], state))
        setState(() => state.result = result);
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
          builder: (_) => widget.queryPage(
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
          builder: (picker) => widget.queryPage(
            resource: 'laundry-shops',
            options: const {'page': 1},
            title: '选择洗衣点',
            onLaundryShopSelected: (shop) => Navigator.of(picker).push(
              MaterialPageRoute<void>(
                builder: (_) => widget.queryPage(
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
          builder: (pickerContext) => widget.queryPage(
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
        builder: (_) => FollowLocationDialog(widget.store, shop),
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
          _orders = null;
          _ordersError = null;
        });
    } catch (_) {
      _notice('退出失败，请重试');
    } finally {
      if (mounted) setState(() => _ordersBusy = false);
    }
  }

  Widget _myLaundry() => LaundryOrders(
    ready: _ready && (!_ordersBusy || _orders != null),
    busy: _ordersBusy,
    childOpen: _childOpen,
    needsLogin: _needsLogin,
    error: _ordersError,
    orders: _orders ?? const [],
    refresh: _loadOrders,
    openAccount: _openAccount,
    logout: _logout,
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: WikiPageTitle('洗衣机', mark: widget.mark)),
    body: SafeArea(
      top: false,
      bottom: false,
      child: WikiPageWidth(
        maxWidth: WikiPageWidth.results(context),
        child: ArchiveBatch(
          revision: _ready,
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
                            (_orders?.isNotEmpty == true && !_needsLogin))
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
                        LaundryFollowCard(
                          follow: follow,
                          devices: _devices[follow.shopId],
                          saving: _saving,
                          reload: () => _loadDevices(follow),
                          remove: () => _remove(follow),
                        ),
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
                          (_orders?.isNotEmpty != true || _needsLogin)) ...[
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
