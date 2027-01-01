import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../lib/academic.dart';
import '../lib/local_academic.dart';
import '../lib/foundation_service_page.dart';
import '../lib/laundry_follow.dart';
import '../lib/blog_surface.dart';

class _Store extends AcademicStore {
  _Store() {
    initialized = true;
  }
  final calls = <(String, Json)>[];
  Future<Json> Function(String, Json)? respond;
  @override
  Future<Json> queryService(String resource, {Json options = const {}}) async {
    calls.add((resource, Map.of(options)));
    if (respond != null) return respond!(resource, options);
    throw const AcademicApiException(
      '登录失效',
      401,
      code: 'laundry_login_required',
    );
  }
}

Json _action(String resource, Json options) => {
  'resource': resource,
  'options': options,
};
Json _order() => {
  'title': '南5-1',
  'fields': [
    {'name': '状态', 'value': '进行中'},
    {'name': '门店', 'value': '合成洗衣点'},
    {'name': 'observedAt', 'value': 'internal-fixture-only'},
  ],
  'action': _action('laundry-order', {'orderId': 'fixture-order'}),
};
Json _devices([String name = '南5-1']) => {
  'availableDevices': [
    {'id': 'fixture-device', 'name': name},
    {'id': 'other-device', 'name': '北5-1'},
  ],
};

Future<void> _mount(
  WidgetTester tester,
  _Store store, {
  bool dark = false,
  double textScale = 1,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      theme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light),
      home: FoundationResourcePage(store, 'laundry-shops', '洗衣机'),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Map<String, Object?> prefs;
  bool failSave = false;
  setUp(() {
    prefs = {};
    failSave = false;
    messenger.setMockMethodCallHandler(platform, (call) async {
      if (call.method == 'restore') return Map<String, Object?>.from(prefs);
      if (call.method == 'save') {
        if (failSave) throw PlatformException(code: 'save_failed');
        prefs.addAll(Map<String, Object?>.from(call.arguments as Map));
      }
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(platform, null));

  for (final empty in [false, true]) {
    testWidgets('刷新期间保留已加载的洗衣订单（空列表 $empty）', (tester) async {
      final store = _Store();
      final result = {
        'rows': [if (!empty) _order()],
      };
      store.respond = (_, _) async => result;
      await _mount(tester, store);
      final label = find.text(empty ? '暂无进行中的订单' : '南5-1');
      final before = tester.getRect(label);
      final response = Completer<Json>();
      store.respond = (_, _) => response.future;
      await tester.tap(find.byTooltip('刷新我的洗衣'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getRect(label), before);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.getRect(label), before);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      response.complete(result);
      await tester.pumpAndSettle();
      expect(tester.getRect(label), before);
    });
  }

  for (final dark in [false, true]) {
    testWidgets('默认未关注列表为空、无需学校登录，也不自动关注旧地点 ${dark ? '深色' : '浅色'}', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = _Store()
        ..laundryShop = (id: 'legacy', name: '曾浏览地点', filter: '');
      await _mount(tester, store, dark: dark);
      expect(find.text('我的洗衣'), findsOneWidget);
      expect(find.text('登录'), findsOneWidget);
      expect(find.text('关注常用楼栋后，在这里查看空闲数。'), findsOneWidget);
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('添加关注')),
        findsNothing,
      );
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('laundry-add-follow'))).dy,
        greaterThanOrEqualTo(
          tester
              .getBottomLeft(
                find
                    .ancestor(
                      of: find.text('关注常用楼栋后，在这里查看空闲数。'),
                      matching: find.byType(BlogPanel),
                    )
                    .first,
              )
              .dy,
        ),
      );
      expect(store.calls.map((call) => call.$1), ['laundry-orders']);
      expect(store.calls.single.$2, {'running': true});
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('免登录查看楼栋，返回后不自动关注或保存地点', (tester) async {
    final store = _Store()
      ..respond = (resource, options) async {
        if (resource == 'laundry-orders')
          throw const AcademicApiException(
            '未登录',
            401,
            code: 'laundry_login_required',
          );
        if (resource == 'laundry-shops')
          return {
            'shops': [
              {'id': 'shop', 'name': '合成洗衣点', 'freeMachine': 2},
            ],
            'rows': [
              {
                'title': '合成洗衣点',
                'action': _action('laundry-devices', {
                  'shopId': 'shop',
                  'shopName': '合成洗衣点',
                }),
              },
            ],
          };
        return {
          'rows': <Json>[],
          'title': '合成洗衣点',
          'availableDevices': [
            {'name': '南5-1'},
            {'name': '南15-2'},
            {'name': '北5-2'},
          ],
        };
      };
    await _mount(tester, store);
    await tester.tap(find.text('按楼栋查空闲洗衣机'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('合成洗衣点'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('选楼栋'));
    await tester.pumpAndSettle();
    final building = find.widgetWithText(CheckedPopupMenuItem<String>, '南5楼');
    expect(tester.getSize(building).height, greaterThanOrEqualTo(48));
    await tester.tap(building);
    await tester.pumpAndSettle();
    expect(find.text('南5-1'), findsOneWidget);
    expect(find.text('1 台空闲'), findsOneWidget);
    expect(find.text('南15-2'), findsNothing);
    expect(find.text('北5-2'), findsNothing);
    await tester.tap(find.byTooltip('清空筛选'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '南5');
    await tester.pumpAndSettle();
    expect(find.text('南5-1'), findsOneWidget);
    expect(find.text('南15-2'), findsNothing);
    expect(find.text('1 台空闲'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '北8');
    await tester.pumpAndSettle();
    expect(find.text('当前范围暂无空闲洗衣机'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('合成洗衣点'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(store.laundryFollows, isEmpty);
    expect(store.laundryShop, isNull);
    expect(prefs, isEmpty);
  });

  testWidgets('同一洗衣点关注三个楼栋只查一次设备，分别计算楼栋数量', (tester) async {
    final store = _Store()
      ..respond = (resource, _) async =>
          resource == 'laundry-orders' ? {'rows': <Json>[]} : _devices();
    for (final building in ['南5-', '北5-', '南4-']) {
      await store.addLaundryFollow(
        LaundryFollow(shopId: 'same', shopName: '合成洗衣点', filter: building),
      );
    }
    await _mount(tester, store);
    expect(
      store.calls.where((call) => call.$1 == 'laundry-devices'),
      hasLength(1),
    );
    expect(find.text('1 台空闲'), findsNWidgets(2));
    await tester.scrollUntilVisible(find.text('0 台空闲'), 150);
    expect(find.text('0 台空闲'), findsOneWidget);
    await tester.ensureVisible(find.text('刷新').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('刷新').last);
    await tester.pumpAndSettle();
    expect(
      store.calls.where((call) => call.$1 == 'laundry-devices'),
      hasLength(2),
    );
  });

  testWidgets('进行中的订单直接展示，点击打开复用的订单详情', (tester) async {
    final store = _Store()
      ..respond = (resource, options) async {
        if (resource == 'laundry-orders') expect(options, {'running': true});
        return {
          'rows': [_order()],
        };
      };
    await _mount(tester, store);
    expect(find.text('南5-1'), findsOneWidget);
    expect(find.text('进行中'), findsOneWidget);
    expect(find.textContaining('internal-fixture-only'), findsNothing);
    expect(find.text('登录'), findsNothing);
    await tester.tap(find.text('南5-1'));
    await tester.pumpAndSettle();
    expect(store.calls.last.$1, 'laundry-order');
    expect(store.calls.last.$2, {'orderId': 'fixture-order'});
    expect(find.text('洗衣订单详情'), findsOneWidget);
  });

  testWidgets('登录复用验证码表单，成功后回到总览并只查进行中订单', (tester) async {
    bool signedIn = false;
    final store = _Store()
      ..respond = (resource, options) async {
        if (resource == 'laundry')
          return {
            'controls': [
              for (final key in ['phone', 'smsCode'])
                {'key': key, 'label': key, 'type': 'text', 'value': ''},
            ],
          };
        if (resource == 'laundry-login') {
          signedIn = true;
          return {'rows': <Json>[]};
        }
        if (!signedIn)
          throw const AcademicApiException(
            '登录失效',
            401,
            code: 'laundry_login_required',
          );
        expect(options, {'running': true});
        return {
          'rows': [_order()],
        };
      };
    await _mount(tester, store);
    await tester.tap(find.text('登录'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('foundation-input-phone')),
      '10000000000',
    );
    await tester.enterText(
      find.byKey(const ValueKey('foundation-input-smsCode')),
      '123456',
    );
    await tester.tap(find.widgetWithText(FilledButton, '登录'));
    await tester.pumpAndSettle();
    expect(find.byType(FoundationServicePage), findsNothing);
    expect(find.text('南5-1'), findsOneWidget);
    expect(find.text('关注常用楼栋后，在这里查看空闲数。'), findsOneWidget);
    expect(store.calls.last.$1, 'laundry-orders');
    expect(store.calls.last.$2, {'running': true});
    expect(store.calls.any((call) => call.$1 == 'laundry-sms'), false);
  });

  testWidgets('添加关注可筛选楼栋、持久保存并确认取消关注', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = _Store()
      ..respond = (resource, options) async {
        if (resource == 'laundry-orders') return {'rows': <Json>[]};
        if (resource == 'laundry-devices')
          return {
            'availableDevices': [
              {'id': 'south-one', 'name': '南5-1'},
              {'id': 'south-six', 'name': '南楼5-6'},
              {'id': 'south-fifteen', 'name': '南楼15-1'},
              {'id': 'north-one', 'name': '北5-1'},
            ],
          };
        return {
          'shops': [
            {'id': 'shop', 'name': '合成洗衣点', 'freeMachine': 2},
          ],
          'rows': [
            {
              'title': '合成洗衣点',
              'action': _action('laundry-devices', {
                'shopId': 'shop',
                'shopName': '合成洗衣点',
                'machineCount': 3,
              }),
            },
          ],
        };
      };
    await _mount(tester, store);
    await tester.tap(find.text('添加关注'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('合成洗衣点'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.byKey(const ValueKey('laundry-follow-area')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('南区').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('laundry-follow-building-南')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('南5楼').last);
    await tester.pumpAndSettle();
    expect(find.text('楼层'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, '添加关注'));
    await tester.pumpAndSettle();
    expect(find.text('关注常用楼栋后，在这里查看空闲数。'), findsNothing);
    expect(find.text('南5-1'), findsOneWidget);
    expect(find.text('南楼5-6'), findsOneWidget);
    expect(find.text('南楼15-1'), findsNothing);
    expect(find.text('北5-1'), findsNothing);
    expect(find.text('2 台空闲'), findsOneWidget);
    expect(store.laundryFollows.single.filter, '南5-');
    expect(jsonDecode(prefs['laundryFollows'] as String), hasLength(1));
    await tester.tap(find.byTooltip('管理关注'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消关注'));
    await tester.pumpAndSettle();
    expect(store.laundryFollows, hasLength(1));
    await tester.tap(find.widgetWithText(FilledButton, '取消关注'));
    await tester.pumpAndSettle();
    expect(store.laundryFollows, isEmpty);
    expect(find.text('关注常用楼栋后，在这里查看空闲数。'), findsOneWidget);
    expect(jsonDecode(prefs['laundryFollows'] as String), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('分类查询失败时禁止添加，可重试或取消且不写关注', (tester) async {
    bool failed = true;
    final store = _Store()
      ..respond = (resource, _) async {
        if (resource == 'laundry-orders') return {'rows': <Json>[]};
        if (resource == 'laundry-devices') {
          if (failed) throw const FormatException('offline');
          return _devices();
        }
        return {
          'shops': [
            {'id': 'shop', 'name': '合成洗衣点'},
          ],
          'rows': [
            {
              'title': '合成洗衣点',
              'action': _action('laundry-devices', {
                'shopId': 'shop',
                'shopName': '合成洗衣点',
              }),
            },
          ],
        };
      };
    await _mount(tester, store);
    await tester.tap(find.byKey(const ValueKey('laundry-add-follow')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('合成洗衣点'));
    await tester.pumpAndSettle();
    expect(find.text('楼栋加载失败'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '添加关注'))
          .onPressed,
      isNull,
    );
    expect(store.laundryFollows, isEmpty);
    failed = false;
    await tester.tap(find.text('重新加载'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('laundry-follow-area')), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(store.laundryFollows, isEmpty);
  });

  testWidgets('关注卡片独立刷新，失败不冒充零台空闲', (tester) async {
    final first = LaundryFollow(shopId: 'a', shopName: '地点甲', filter: '南5');
    final second = LaundryFollow(shopId: 'b', shopName: '地点乙', filter: '南5');
    bool failed = false;
    final store = _Store()
      ..respond = (resource, options) async {
        if (resource == 'laundry-orders') return {'rows': <Json>[]};
        if (failed && options['shopId'] == 'a')
          throw const FormatException('offline');
        return _devices(options['shopId'] == 'a' ? '南5-1' : '南5-2');
      };
    await store.addLaundryFollow(first);
    await store.addLaundryFollow(second);
    await _mount(tester, store);
    final before = store.calls.length;
    failed = true;
    final card = find.byKey(ValueKey('laundry-follow-${first.id}'));
    final refresh = find.descendant(of: card, matching: find.text('刷新'));
    await tester.ensureVisible(refresh);
    await tester.tap(refresh);
    await tester.pumpAndSettle();
    expect(store.calls.length, before + 1);
    expect(store.calls.last.$2['shopId'], 'a');
    expect(find.text('设备加载失败'), findsOneWidget);
    expect(find.text('0 台空闲'), findsNothing);
    expect(find.text('南5-2'), findsOneWidget);
  });

  testWidgets('退出胖乖只清订单，关注和学校登录保留', (tester) async {
    bool signedIn = true;
    final store = _Store()
      ..token = 'local'
      ..respond = (resource, _) async {
        if (resource == 'laundry-login') {
          signedIn = false;
          return {'rows': <Json>[]};
        }
        if (resource == 'laundry-devices') return _devices('南5-2');
        if (!signedIn)
          throw const AcademicApiException(
            '登录失效',
            401,
            code: 'laundry_login_required',
          );
        return {
          'rows': [_order()],
        };
      };
    await store.addLaundryFollow(
      const LaundryFollow(shopId: 'shop', shopName: '关注地点', filter: '南5'),
    );
    await _mount(tester, store);
    await tester.tap(find.byTooltip('洗衣订单与账号'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('退出胖乖账号'));
    await tester.pumpAndSettle();
    expect(find.text('登录'), findsOneWidget);
    expect(find.text('南5-1'), findsNothing);
    expect(find.text('南5-2'), findsOneWidget);
    expect(store.token, 'local');
    expect(store.laundryFollows, hasLength(1));
  });

  testWidgets('南4楼非空闲3号机不消失，标题单行，完整洗衣点在管理中', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const shop = '武汉科技大学黄家湖洗衣机';
    final store = _Store()
      ..respond = (resource, _) async => resource == 'laundry-orders'
          ? {'rows': <Json>[]}
          : {
              'availableDevices': [
                for (final number in [1, 2, 4, 5, 6]) {'name': '南楼4-$number'},
              ],
            };
    await store.addLaundryFollow(
      const LaundryFollow(
        shopId: '202608251409070000019431923484',
        shopName: shop,
        filter: '南4-',
        machineCount: 60,
      ),
    );
    await _mount(tester, store);
    expect(find.text('南楼4-3'), findsOneWidget);
    expect(find.text('非空闲'), findsOneWidget);
    expect(find.text('5 台空闲 · 共 6 台'), findsOneWidget);
    expect(find.text('设备名单补充中'), findsNothing);
    expect(find.text(shop), findsNothing);
    expect(tester.widget<Text>(find.text('南4楼')).maxLines, 1);
    await tester.tap(find.byTooltip('管理关注'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('洗衣点信息'));
    await tester.pumpAndSettle();
    expect(find.text('$shop\n南4楼'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('设备变为非空闲仍留在楼栋卡片，重开后恢复名单', (tester) async {
    var idle = true;
    Future<Json> respond(String resource, Json _) async =>
        resource == 'laundry-orders'
        ? {'rows': <Json>[]}
        : {
            'availableDevices': idle
                ? [
                    {'id': 'one', 'name': '南4-5'},
                  ]
                : <Json>[],
          };
    final store = _Store()..respond = respond;
    await store.addLaundryFollow(
      const LaundryFollow(shopId: 'shop', shopName: '洗衣点', filter: '南4-'),
    );
    await _mount(tester, store);
    expect(find.text('南4-5'), findsOneWidget);
    expect(find.text('空闲'), findsOneWidget);
    idle = false;
    await tester.tap(find.text('刷新'));
    await tester.pumpAndSettle();
    expect(find.text('南4-5'), findsOneWidget);
    expect(find.text('非空闲'), findsOneWidget);
    expect(find.text('空闲'), findsNothing);
    expect(prefs['laundryInventory'], isA<String>());
    await tester.pumpWidget(const SizedBox());
    final restored = _Store()
      ..initialized = false
      ..respond = respond;
    await _mount(tester, restored);
    expect(find.text('南4-5'), findsOneWidget);
    expect(find.text('非空闲'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('390px 深色大字体下长名称与设备状态可读', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = _Store()
      ..respond = (resource, _) async {
        if (resource == 'laundry-orders') return {'rows': <Json>[]};
        return {
          'availableDevices': [
            {'id': 'one', 'name': '南5-1'},
            {'id': 'two', 'name': '南5-2'},
          ],
        };
      };
    await store.addLaundryFollow(
      const LaundryFollow(
        shopId: 'shop',
        shopName: '武汉科技大学黄家湖校区合成测试洗衣网点长名称',
        filter: '南5',
      ),
    );
    await _mount(tester, store, dark: true, textScale: 2);
    await tester.ensureVisible(find.text('南5-2'));
    await tester.pumpAndSettle();
    expect(find.text('空闲'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  test('关注并发保存不丢条目、去重且重启恢复；保存失败保留原列表', () async {
    final store = _Store();
    final a = LaundryFollow(shopId: 'a', shopName: '甲', filter: '南5');
    final b = LaundryFollow(shopId: 'b', shopName: '乙');
    await Future.wait([store.addLaundryFollow(a), store.addLaundryFollow(b)]);
    await store.addLaundryFollow(
      const LaundryFollow(shopId: 'a', shopName: '甲', filter: '南楼5'),
    );
    expect(store.laundryFollows, hasLength(2));
    final restored = _Store()..initialized = false;
    await restored.init();
    expect(restored.laundryFollows.map((item) => item.id), [a.id, b.id]);
    failSave = true;
    await expectLater(
      store.removeLaundryFollow(a.id),
      throwsA(isA<PlatformException>()),
    );
    expect(store.laundryFollows, hasLength(2));
    failSave = false;
    await store.removeLaundryFollow(a.id);
    expect(store.laundryFollows.single.id, b.id);
  });
}
