// Synthetic data for widget interaction and rendering. All requests terminate
// at FakeWire. Never read platform credentials or reach the school network.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:wust_wiki/blog_surface.dart' show WikiPageMark;
import 'package:wust_wiki/campus_card/client.dart';
import 'package:wust_wiki/campus_card/models.dart';
import 'package:wust_wiki/campus_card/page.dart';
import 'package:wust_wiki/expressive.dart';
import 'package:wust_wiki/wiki_style.dart';
import 'package:wust_wiki/wiki_dock.dart';

import 'client_test.dart' show FakeWire, MemoryPlatform, ok, basic;
import 'identity_test.dart' show StudentStore;

class ExampleCard {
  ExampleCard({bool signedIn = true}) {
    if (signedIn) {
      memory.saved['campus-card:session:0000123456'] = jsonEncode({
        'accessToken': 'sample-session',
        'refreshToken': 'sample-refresh',
      });
    }
  }
  final school = StudentStore();
  final memory = MemoryPlatform();
  final calls = <String>[];
  Future<Object?> Function(String path, CardJson? body)? override;
  bool meterEnabled = true;
  String? room;
  static const notice = {
    'id': '0001',
    'title': '校园卡服务时间调整',
    'publishAt': '2026-12-01',
    'department': '校园服务中心',
  };
  static const profile = {
    'idSerial': '0000123456',
    'username': '示例同学',
    'balance': '86.50',
    'accStatusName': '正常',
    'positionName': '学生',
    'maxAmtCard': '50.00',
    'maxAmtTotalCard': '200.00',
    'accTypes': [
      {'typeCode': '02', 'typeName': '电子钱包', 'balance': '26.00'},
    ],
  };
  static const types = [
    {'type': '', 'name': '全部交易'},
    {'type': '01', 'name': '餐饮消费'},
  ];
  static const meals = [
    {'merchantName': '学生食堂 · 一楼', 'date': '2026-12-03 11:46', 'amt': '-12.50'},
    {'merchantName': '自助打印', 'date': '2026-12-02 16:35', 'amt': '-0.80'},
    {'merchantName': '校园超市', 'date': '2026-12-02 14:26', 'amt': '-5.00'},
    {'merchantName': '校园卡充值', 'date': '2026-12-01 08:26', 'amt': '+50.00'},
  ];
  Future<Object?> answer(String path, CardJson? body, String? token) async {
    calls.add(path);
    final result = await override?.call(path, body);
    if (result != null) return result;
    switch (path) {
      case 'user/info':
        return ok({'user': profile});
      case 'utilities/typeList':
        return ok([
          {'utilityType': 'electric', 'enable': meterEnabled},
        ]);
      case 'utilities/config':
        return ok({
          'location': {
            'bigArea': '01',
            'bigAreaName': '黄家湖校区',
            'building': '0002',
            'buildingName': '示例 2 栋',
            'room': '0301',
            'roomName': '301 室',
          },
        });
      case 'utilities/account':
        room = body!['room'];
        return ok({
          'room': room,
          'templateList': [
            {'code': 'quantity', 'value': '45.60', 'unit': '度'},
            {'code': 'price', 'value': '0.58', 'unit': '元/度'},
            {'code': 'balance', 'value': '26.45', 'unit': '元'},
          ],
        });
      case 'utilities/location':
        if (body!['locationType'] == 'bigArea') {
          return ok({
            'locationType': 'bigArea',
            'nextLocationType': 'room',
            'end': false,
            'locationList': [
              {'id': '01', 'name': '试验校区'},
            ],
          });
        }
        return ok({
          'locationType': 'room',
          'end': true,
          'locationList': [
            for (var i = 1; i <= 55; i++)
              {'id': i.toString().padLeft(4, '0'), 'name': '$i 号房间'},
          ],
        });
      case 'user/tradeListType':
        return ok(types);
      case 'user/tradeListConfig':
        return ok({'accTypes': profile['accTypes'], 'tradeTypes': types});
      case 'user/tradeListByPage':
        return ok({'list': meals, 'totalCount': meals.length});
      case 'user/balanceTradeList':
        return ok({
          'list': [
            {
              'summary': '钱包转入',
              'amt': '10.00',
              'in': 1,
              'date': '2026-12-01 16:00',
            },
          ],
          'totalCount': 1,
        });
      case 'bllt/queryConsumeGroupByType':
        return ok([
          {'typename': '餐饮消费', 'txamt': 1250, 'countnum': 1},
        ]);
      case 'bllt/queryCardSelfTradeList':
        return ok({
          'rows': body!['tradetype'] == '3'
              ? []
              : [
                  {
                    'mername': '学生食堂',
                    'txdate': "${body['starttime']} 11:46",
                    'txamt': -1250,
                    'txname': '食堂消费',
                  },
                ],
          'totalpage': body['tradetype'] == '3' ? 0 : 1,
        });
      case 'card/lossList':
        return ok([]);
      case 'water/config':
        return ok({
          'waterTitle': '校园淋浴',
          'enableScan': true,
          'enableBluetooth': false,
        });
      case 'home/pcNoticeTypeList':
        return ok([
          {'id': 7, 'name': '校园通知'},
        ]);
      case 'home/pcNoticePage':
        return ok({
          'list': [notice],
          'totalCount': 1,
        });
      case 'home/pcNotice':
        return ok({
          ...notice,
          'content': '<p>服务时间有所调整。</p><script>private()</script><p>请留意通知。</p>',
        });
      case 'auth/getEncrypt' || 'auth/host/pcauth':
        return basic(path);
      default:
        throw StateError('Unexpected query $path');
    }
  }

  Widget page({
    Brightness brightness = Brightness.light,
    WikiLook look = WikiLook.liquid,
    double scale = 1,
    GlobalKey? boundary,
    bool realHeader = false,
    bool wallet = false,
    bool active = true,
    CardViewMemory? viewMemory,
    bool withDock = false,
    Future<void> Function(WikiDesign)? onDesign,
    ValueChanged<bool>? onEditing,
    WikiDesign design = const WikiDesign(),
    bool highContrast = false,
    bool disableAnimations = false,
    bool animatePalette = false,
  }) {
    if (withDock) design = design.copyWith(dock: design.dock.add('wallet'));
    final seed = design.seed == null ? null : opaque(design.seed!);
    final theme = look == WikiLook.classic
        ? classicTheme(brightness, customSeed: seed)
        : expressiveTheme(brightness, systemSeed: seed);
    Widget buildCard(BuildContext context) {
      Widget content(ValueChanged<bool>? edit) => CampusCardQueryPage(
        store: school,
        memory: viewMemory,
        onDesign: onDesign,
        onEditing: edit,
        wallet: wallet,
        active: active,
        mark: realHeader
            ? const WikiPageMark(
                '/services/campus-card',
                Icons.credit_card_rounded,
                hue: 177,
              )
            : null,
        clientFactory: (account, stage) => CampusCardClient(
          account: account,
          platform: memory,
          onStage: stage,
          wire: FakeWire(answer),
        ),
      );
      if (!withDock) return content(onEditing);
      var editing = false;
      return StatefulBuilder(
        builder: (context, update) => Scaffold(
          extendBody: WikiStyle.glass(context, GlassArea.dock),
          body: content((value) {
            update(() => editing = value);
            onEditing?.call(value);
          }),
          bottomNavigationBar: editing
              ? null
              : WikiDock(
                  index: design.dock.ids.indexOf('wallet'),
                  onSelected: (_) {},
                ),
        ),
      );
    }

    return RepaintBoundary(
      key: boundary,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('zh', 'CN'),
        supportedLocales: const [Locale('zh', 'CN')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: theme,
        // WikiAppearance only interpolates palette changes. Switching UI
        // families replaces typography and component shapes immediately.
        themeAnimationDuration:
            animatePalette && design.motion != MotionChoice.off
            ? const Duration(milliseconds: 160)
            : Duration.zero,
        builder: (context, child) => WikiStyle(
          look: look,
          design: design,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              highContrast: highContrast,
              disableAnimations:
                  disableAnimations || design.motion == MotionChoice.off,
            ),
            child: child!,
          ),
        ),
        initialRoute: realHeader ? '/card' : '/',
        home: realHeader ? const Scaffold() : Builder(builder: buildCard),
        routes: {if (realHeader) '/card': buildCard},
      ),
    );
  }
}
