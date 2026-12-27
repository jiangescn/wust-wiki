import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/campus_card/client.dart';
import 'package:wust_wiki/campus_card/models.dart';
import 'package:wust_wiki/campus_card/transactions.dart';

import 'client_test.dart' show MemoryPlatform, FakeWire, ok, failure;

void main() {
  test(
    'official types, zero-based pages and date ranges are sent unchanged',
    () async {
      final platform = MemoryPlatform()
        ..saved['campus-card:session:synthetic'] = jsonEncode({
          'accessToken': 'token',
          'refreshToken': 'refresh',
        });
      final wire = FakeWire((path, body, token) async {
        expect(token, 'token');
        if (path == 'user/tradeListType')
          return ok([
            {'type': '', 'name': '全部'},
          ]);
        expect(path, 'user/tradeListByPage');
        expect(body, {
          'pageNo': 0,
          'pageSize': 10,
          'tradeType': '',
          'fromDate': '2026-12-01',
          'toDate': '2026-12-26',
        });
        return ok({
          'list': [
            {
              'merchantName': '合成食堂',
              'date': '2026-12-01 12:00',
              'amt': '-8.50',
            },
          ],
          'totalCount': 11,
        });
      });
      final client = CampusCardClient(
        account: 'synthetic',
        platform: platform,
        wire: wire,
      );
      await client.restore();
      final type = (await client.tradeTypes()).single;
      final page = await client.transactions(
        type: type,
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 26),
      );
      expect(page.items.single.amount, '-8.50');
      expect(page.hasNext, isTrue);
      await expectLater(
        client.transactions(
          type: const CardTradeType('guessed', '伪造'),
          from: DateTime(2026),
          to: DateTime(2026, 12),
        ),
        throwsA(failure('invalid_input')),
      );
      await expectLater(
        client.transactions(
          type: type,
          from: DateTime(2026, 12),
          to: DateTime(2026, 1),
        ),
        throwsA(failure('invalid_input')),
      );
    },
  );
  test('account ledger direction differs from standard trade sign', () {
    final ledger = CardTransactionPage.parse(
      {
        'list': [
          {
            'summary': '合成支出',
            'date': '2026-12-26',
            'amt': '8.50',
            'in': '0',
            'balance': '12.00',
            'journo': 'synthetic',
          },
          {
            'merchantName': '合成入账',
            'date': '2026-12-26',
            'amt': '-9.00',
            'in': '1',
          },
          {'date': '2026-12-26', 'amt': '4.00', 'in': 'unknown'},
        ],
        'totalCount': 3,
      },
      0,
      10,
      ledger: true,
    );
    expect(ledger.items.map((e) => e.amount), ['-8.50', '+9.00', '4.00']);
    expect(ledger.items.first.subject, '合成支出');
    expect(ledger.items.last.direction, isNull);
    expect(ledger.items.first.balance, '12.00');
    expect(
      CardTransactionPage.parse(
        {
          'list': [
            {'amt': '-8.50'},
          ],
          'totalCount': 1,
        },
        0,
        10,
      ).items.single.amount,
      '-8.50',
    );
  });
  test(
    'monthly statistics use month strings and convert fen exactly',
    () async {
      final platform = MemoryPlatform()
        ..saved['campus-card:session:synthetic'] = jsonEncode({
          'accessToken': 'token',
          'refreshToken': 'refresh',
        });
      final wire = FakeWire((path, body, _) async {
        expect(path, 'bllt/queryConsumeGroupByType');
        expect(body, {'startdate': '2026-11', 'enddate': '2026-12'});
        return ok([
          {
            'typename': '合成餐饮',
            'countnum': '3',
            'txamt': '857',
            'typeid': 'synthetic',
          },
        ]);
      });
      final client = CampusCardClient(
        account: 'synthetic',
        platform: platform,
        wire: wire,
      );
      await client.restore();
      final group = (await client.spending(
        from: DateTime(2026, 11, 2),
        to: DateTime(2026, 12, 26),
      )).single;
      expect(group.amount, '8.57');
      expect(group.count, 3);
      expect(cardFenToYuan('-1'), '-0.01');
      expect(cardFenToYuan('0'), '0.00');
      expect(cardFenToYuan(null), isNull);
    },
  );
  test(
    'profile identity mismatch clears session and cached password',
    () async {
      final platform = MemoryPlatform()
        ..saved.addAll({
          'campus-card:session:synthetic': jsonEncode({
            'accessToken': 'token',
            'refreshToken': 'refresh',
          }),
          'campus-card:password:synthetic': 'test-only',
        });
      final client = CampusCardClient(
        account: 'synthetic',
        platform: platform,
        wire: FakeWire(
          (_, _, _) async => ok({
            'user': {'idSerial': 'different', 'balance': '123'},
          }),
        ),
      );
      await client.restore();
      await expectLater(
        client.profile(),
        throwsA(failure('identity_mismatch')),
      );
      expect(client.authenticated, isFalse);
      expect(platform.saved, isEmpty);
    },
  );
  test('profile exposes only the explicit safe field list', () {
    final profile = CardProfile.parse({
      'user': {
        'idSerial': 'synthetic',
        'username': '合成用户',
        'departName': '合成部门',
        'mobile': 'not-displayed',
        'bankNo': 'not-a-card-number',
        'balance': 0,
        'accTypes': [
          {'typeName': '合成账户', 'balance': '0.00'},
        ],
      },
    }, 'synthetic');
    expect(profile.balance, '0');
    expect(profile.details, {'姓名': '合成用户', '部门': '合成部门'});
    expect(profile.wallets.single.balance, '0.00');
  });
}
