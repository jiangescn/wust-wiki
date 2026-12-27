import 'package:wust_wiki/campus_card/models.dart';
import 'package:wust_wiki/campus_card/transactions.dart';

import 'client_test.dart' show ok;

/// Only attached to FakeWire in tests. Dates follow the requested interval so
/// the same preview covers live calendar boundaries without hardcoded "today".
const reportApi = 'bllt/queryCardSelfTradeList';
Future<Object?> reportFixture(String path, CardJson? body) async {
  if (path != reportApi) return null;
  final start = DateTime.parse(body!['starttime']);
  final end = DateTime.parse(body['endtime']);
  final page = body['pageNumber'] as int;
  final days = end.difference(start).inDays + 1;
  final rows = <CardJson>[];
  void add(int day, String time, String type, String merchant, int fen) {
    final date = DateTime(start.year, start.month, start.day + day % days);
    rows.add({
      'txdate': '${cardDate(date)} $time',
      'txamt': fen,
      'txname': type,
      'mername': merchant,
    });
  }

  final seed = start.month * 31 + start.day;
  for (int i = 0; i < days; i++) {
    if (i % 9 != 3)
      add(
        i,
        '11:46',
        '餐饮消费',
        i.isEven ? '学生一食堂' : '学生二食堂',
        -680 - (seed + 317 * i) % 950,
      );
    if (i % 3 == 0) add(i, '18:32', '餐饮消费', '沁湖餐厅', -1300 - seed % 480);
    if (i % 4 == 2)
      add(i, '12:33', '超市购物', '校园超市', -200 - seed % 1000 - i % 7 * 173);
  }
  add(0, '08:20', '充值', '校园卡充值', 30000);
  add(3, '14:06', '补助', '生活补助', 10000);
  add(4, '09:17', '生活服务', '自助洗衣', -420);
  add(2, '12:26', '餐饮消费', '教工餐厅', -2350);
  add(7, '19:08', '超市购物', '校园便利店', -3560);
  add(15, '15:27', '文印服务', '图书馆打印室', -1350);
  add(19, '20:43', '生活服务', '体育馆', -2000);
  add(24, '18:26', '超市购物', '校园超市', -4820 - seed % 1000);
  return ok({
    'rows': rows.skip(page * 20).take(20).toList(),
    'totalpage': (rows.length + 19) ~/ 20,
  });
}
