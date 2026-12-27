import 'package:flutter/material.dart';

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/campus_card/client.dart';
import 'package:wust_wiki/campus_card/page.dart';

import 'client_test.dart' show MemoryPlatform, FakeWire, basic, ok;

class SwitchingSchoolStore extends AcademicStore {
  @override
  bool get hasLocalAccess => true;
  void switchAccount() {
    token = 'second';
    notifyListeners();
  }
}

void main() {
  testWidgets('switching school identities discards the prior selected room', (
    tester,
  ) async {
    final store = SwitchingSchoolStore()..token = 'first';
    final platform = MemoryPlatform();
    for (final account in ['first', 'second']) {
      platform.saved['campus-card:session:$account'] = jsonEncode({
        'accessToken': 'test-$account',
        'refreshToken': 'refresh-$account',
      });
    }
    final queries = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: CampusCardQueryPage(
          store: store,
          identity: (s) async => s.token,
          clientFactory: (account, stage) => CampusCardClient(
            account: account,
            platform: platform,
            onStage: stage,
            wire: FakeWire((path, body, _) async {
              queries.add('$account:$path');
              if (path == 'user/info')
                return ok({
                  'user': {'idSerial': account, 'balance': '0'},
                });
              if (path == 'utilities/typeList')
                return ok([
                  {'utilityType': 'electric', 'enable': true},
                ]);
              if (path == 'utilities/config')
                return ok({
                  'location': {
                    'room': account == 'first' ? '001' : '002',
                    'roomName': account == 'first' ? '旧账号电表' : '新账号电表',
                  },
                });
              if (path == 'utilities/account') {
                expect(body!['room'], account == 'first' ? '001' : '002');
                return ok({
                  'templateList': [
                    {'code': 'quantity', 'value': '1', 'unit': '度'},
                  ],
                });
              }
              throw StateError('unexpected request');
            }),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('旧账号电表'), findsOneWidget);
    store.switchAccount();
    await tester.pumpAndSettle();
    expect(find.text('旧账号电表'), findsNothing);
    await tester.tap(find.text('重新读取学校身份'));
    await tester.pumpAndSettle();
    expect(find.text('新账号电表'), findsOneWidget);
    expect(queries, contains('second:utilities/config'));
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });
  testWidgets(
    'page only asks password, clears rejected input and queries independent card balance',
    (tester) async {
      final store = AcademicStore();
      final platform = MemoryPlatform();
      var reject = true;
      final wire = FakeWire((path, body, _) async {
        if (path == 'auth/host/pcauth' && reject)
          return {'success': false, 'message': '密码错误'};
        if (path == 'user/info')
          return ok({
            'user': {'balance': '12.34'},
          });
        if (path == 'utilities/typeList')
          return ok([
            {'utilityType': 'electric', 'enable': true},
          ]);
        if (path == 'utilities/config') return ok({'location': null});
        if (path == 'user/tradeListType')
          return ok([
            {'type': '', 'name': '全部交易'},
          ]);
        if (path == 'user/tradeListConfig')
          return ok({
            'accTypes': [],
            'tradeTypes': [
              {'type': '', 'name': '全部交易'},
            ],
          });
        if (path == 'user/tradeListByPage')
          return ok({
            'list': [
              {
                'merchantName': body!['pageNo'] == 0 ? '合成食堂交易' : '合成第二页交易',
                'date': '2026-12-26 12:00',
                'amt': '-8.50',
              },
            ],
            'totalCount': 11,
          });
        if (path == 'bllt/queryConsumeGroupByType')
          return ok([
            {'typename': '合成分类', 'txamt': 850, 'countnum': 1},
          ]);
        if (path == 'utilities/location')
          return ok({
            'locationType': 'area',
            'nextLocationType': 'building',
            'end': false,
            'locationList': [
              {'id': '0001', 'name': '合成校区'},
            ],
          });
        return basic(path);
      });
      await tester.pumpWidget(
        MaterialApp(
          home: CampusCardQueryPage(
            store: store,
            identity: (_) async => 'synthetic-id',
            clientFactory: (account, stage) => CampusCardClient(
              account: account,
              platform: platform,
              wire: wire,
              onStage: stage,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('学号 synthetic-id'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).obscureText,
        isTrue,
      );
      expect(find.text('验证码自动识别'), findsNothing);
      expect(find.textContaining('末位 X'), findsNothing);
      await tester.enterText(find.byType(TextField), '012345');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('登录并查询'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('登录并查询'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(find.textContaining('一卡通密码被拒绝'), findsOneWidget);
      expect(
        platform.saved.containsKey('campus-card:password:synthetic-id'),
        isFalse,
      );
      reject = false;
      await tester.enterText(find.byType(TextField), '54321X');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('登录并查询'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('登录并查询'));
      await tester.pumpAndSettle();
      expect(find.text('12.34 元'), findsOneWidget);
      expect(find.text('合成校区'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      await tester.ensureVisible(find.text('交易记录'));
      await tester.tap(find.text('交易记录'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('下一页'), 200);
      expect(find.text('合成食堂交易'), findsOneWidget);
      await tester.tap(find.text('下一页'));
      await tester.pumpAndSettle();
      expect(find.text('合成第二页交易'), findsOneWidget);
      await tester.scrollUntilVisible(find.textContaining('月度消费统计'), 200);
      await tester.tap(find.textContaining('月度消费统计'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('合成分类'), 200);
      expect(find.text('8.50 元'), findsOneWidget);
      expect(find.byTooltip('退出一卡通'), findsOneWidget);
      await tester.tap(find.byTooltip('退出一卡通'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      expect(platform.saved, isEmpty);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
    },
  );
}
