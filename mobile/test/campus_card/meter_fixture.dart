import 'package:wust_wiki/campus_card/models.dart';

import 'client_test.dart' show ok;
import 'report_fixture.dart';

// All identifiers, addresses, quantities and prices are synthetic. Only the
// relationship between the two floor/room labels follows the observed list.
class DormFixture {
  DormFixture({this.qinhu = false});
  final bool qinhu;
  String get building => qinhu ? '沁湖一舍CD栋' : '示例学生公寓';
  String get socketFloor => qinhu ? 'D栋照明5层' : '照明3层';
  String get airFloor => qinhu ? 'D栋5层（空调）' : '3层（空调）';
  String get socketRoom => qinhu ? '9501房间' : '301房间';
  String get airRoom => qinhu ? '29501房间' : '1301房间';

  final paths = <CardJson>[];
  final reads = <CardJson>[];
  bool airDefault = false;
  bool missingAir = false;
  bool airTimeout = false;
  bool missingRoom = false;
  bool airMismatch = false;
  bool duplicate = false;
  bool noPrice = false;
  bool staleId = false;

  Future<Object?> answer(String path, CardJson? body) async {
    if (path == 'utilities/config')
      return ok({
        if (!missingRoom)
          'location': {
            'bigArea': '00',
            'bigAreaName': '示例校区',
            'building': '0018',
            'buildingName': building,
            'level': airDefault ? '023' : '013',
            'levelName': airDefault ? airFloor : socketFloor,
            'room': airDefault
                ? '00AC7'
                : staleId
                ? 'changed'
                : '00S4',
            'roomName': airDefault ? airRoom : socketRoom,
          },
      });
    if (path == 'utilities/location') {
      paths.add({...body!});
      final type = body['locationType'];
      final air = body['level'] == '023';
      final (next, items) = switch (type) {
        'bigArea' => ('building', {'00': '示例校区'}),
        'building' => ('level', {'0018': building}),
        'level' => (
          'room',
          {'023': airFloor, '014': '照明4层', '013': socketFloor},
        ),
        'room' => (
          null,
          air
              ? {
                  '00AC7': airRoom,
                  '00AC8': '1302房间',
                  if (duplicate) '00AC9': airRoom,
                }
              : {'00S4': socketRoom, '00S5': '302房间', '00S6': '303房间'},
        ),
        _ => throw StateError('Unexpected level $type'),
      };
      return ok({
        'locationType': type,
        'end': next == null,
        if (next != null) 'nextLocationType': next,
        'locationList': [
          for (final row in items.entries) {'id': row.key, 'name': row.value},
        ],
      });
    }
    if (path == 'utilities/account') {
      reads.add({...body!});
      final air = body['level'] == '023';
      if (air && airTimeout)
        throw const CardFailure('temporary_failure', '模拟超时');
      return ok({
        'level': body['level'],
        'room': air && airMismatch ? 'other' : body['room'],
        'templateList': [
          if (!air || !missingAir) ...[
            {
              'code': 'quantity',
              'value': air ? '123.45' : '45.60',
              'unit': '度',
            },
            if (air && !noPrice)
              {'code': 'price', 'value': '0.60', 'unit': '元/度'},
          ],
          {'code': 'ykt_balance', 'value': '500.00', 'unit': '元'},
        ],
      });
    }
    return reportFixture(path, body);
  }
}
