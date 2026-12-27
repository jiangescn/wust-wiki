import 'package:wust_wiki/campus_card/models.dart';

import 'client_test.dart' show ok;
import 'report_fixture.dart';

// All identifiers, addresses, quantities and prices are synthetic. Only the
// relationship between the two floor/room labels follows the observed list.
class DormFixture {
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
            'buildingName': '示例学生公寓',
            'level': airDefault ? '023' : '013',
            'levelName': airDefault ? '3层（空调）' : '照明3层',
            'room': airDefault
                ? '00AC7'
                : staleId
                ? 'changed'
                : '00S4',
            'roomName': airDefault ? '1301房间' : '301房间',
          },
      });
    if (path == 'utilities/location') {
      paths.add({...body!});
      final type = body['locationType'];
      final air = body['level'] == '023';
      final (next, items) = switch (type) {
        'bigArea' => ('building', {'00': '示例校区'}),
        'building' => ('level', {'0018': '示例学生公寓'}),
        'level' => ('room', {'023': '3层（空调）', '014': '照明4层', '013': '照明3层'}),
        'room' => (
          null,
          air
              ? {
                  '00AC7': '1301房间',
                  '00AC8': '1302房间',
                  if (duplicate) '00AC9': '1301房间',
                }
              : {'00S4': '301房间', '00S5': '302房间', '00S6': '303房间'},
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
