// Independent campus-card data contract. No dependency on foundation/.
typedef CardJson = Map<String, dynamic>;

class CardFailure implements Exception {
  const CardFailure(this.code, this.message);
  final String code;
  final String message;
  @override
  String toString() => message;
}

const cardLocationFields = [
  'bigArea',
  'area',
  'building',
  'unit',
  'level',
  'room',
  'subArea',
];
const electricBody = {'utilityType': 'electric', 'appId': 'electric'};

CardJson cardMap(Object? value) {
  if (value is! Map<String, dynamic>)
    throw const CardFailure('invalid_response', '一卡通返回格式异常。');
  return value;
}

String? cardDecimal(Object? value) {
  if (value is! String && value is! num) return null;
  final text = value.toString().trim();
  return text.length <= 64 && RegExp(r'^[+-]?\d+(?:\.\d+)?$').hasMatch(text)
      ? text
      : null;
}

class CardLocation {
  CardLocation(
    Map<String, String> fields,
    this.label, {
    this.next = 'bigArea',
    this.end = false,
    this.steps = const [],
  }) : fields = Map.unmodifiable({
         for (final key in cardLocationFields) key: fields[key] ?? '',
       });
  final Map<String, String> fields;
  final String label;
  final String? next;
  final bool end;
  final List<Map<String, String>> steps;
  Map<String, String> get body => {...electricBody, ...fields};
  static CardLocation? fromConfig(Object? raw) {
    if (raw is! Map) return null;
    final fields = <String, String>{}, names = <String>[];
    for (final key in cardLocationFields) {
      final value = raw[key] is int ? raw[key].toString() : raw[key] ?? '';
      if (value is! String || value.length > 128 || value.trim() != value)
        return null;
      fields[key] = value;
      final name = raw['${key}Name'];
      if (value.isNotEmpty && name is String && name.trim().isNotEmpty)
        names.add(name.trim());
    }
    if (fields['room']!.isEmpty) return null;
    return CardLocation(
      fields,
      names.isEmpty ? '学校默认电表' : names.join(' / '),
      next: null,
      end: true,
    );
  }

  static List<CardLocation> choices(CardLocation parent, CardJson data) {
    String? field(Object? raw) {
      final value = raw == 'subarea' ? 'subArea' : raw;
      return cardLocationFields.contains(value) ? value as String : null;
    }

    final type = field(data['locationType']);
    final end = data['end'];
    final next = end == true ? null : field(data['nextLocationType']);
    if (type == null ||
        end is! bool ||
        parent.fields[type] != '' ||
        (!end && (next == null || next == type || parent.fields[next] != '')) ||
        data['locationList'] is! List) {
      throw const CardFailure('invalid_response', '电表位置层级异常。');
    }
    final seen = <String>{};
    return (data['locationList'] as List).map((raw) {
      final row = cardMap(raw), name = raw['name'];
      final id = row['id'] is int ? row['id'].toString() : row['id'];
      if (row.isEmpty ||
          id is! String ||
          id.isEmpty ||
          id.length > 128 ||
          id.trim() != id ||
          !seen.add(id) ||
          name is! String ||
          name.trim().isEmpty ||
          (end && type != 'room' && parent.fields['room']!.isEmpty)) {
        throw const CardFailure('invalid_response', '电表选项格式异常。');
      }
      return CardLocation(
        {...parent.fields, type: id},
        [if (parent.label.isNotEmpty) parent.label, name.trim()].join(' / '),
        next: next,
        end: end,
        steps: List.unmodifiable([
          ...parent.steps,
          {'type': type, 'id': id},
        ]),
      );
    }).toList();
  }
}

typedef CardMeterLine = ({String name, String value, String unit});

String? meterCircuit(String name) {
  final air = name.contains('空调');
  final socket = RegExp('插座|照明|普通用电|生活用电').hasMatch(name);
  return air == socket
      ? null
      : air
      ? '空调'
      : '插座';
}

class CardReading {
  CardReading._(this.address, List<CardMeterLine> values, {this.location})
    : meters = List.unmodifiable(values) {
    if (!values.any(
      (v) => v.name.endsWith('剩余电量') || v.name.endsWith('电费余额'),
    )) {
      throw const CardFailure('missing_reading', '学校未返回有效电量或电费余额。');
    }
  }
  final String address;
  // Native reads retain the verified IDs solely to match a paired circuit.
  final CardLocation? location;
  final List<CardMeterLine> meters;
  String? _single(String name) =>
      meters.where((m) => m.name == name).singleOrNull?.value;
  String? get quantity => _single('剩余电量');
  String? get price => _single('电价');
  String? get balance => _single('电费余额');
  String? get estimate => _single('估算电费');
  static final _energy = RegExp(
    r'^(?:度|千瓦时|kW[·⋅\s]?h)$',
    caseSensitive: false,
  );
  static final _wallet = RegExp('校园卡|一卡通余额|钱包|卡余额');
  static bool _visible(Object? value) =>
      value == null || const {true, 1, '1', 'true'}.contains(value);

  static CardReading fromApi(CardJson data) {
    final address = data['roomName'];
    final rows = data['meters'];
    if (rows is! List || address != null && address is! String) {
      throw const CardFailure('invalid_response', '电表读数格式异常。');
    }
    final values = <CardMeterLine>[];
    for (final item in rows) {
      final row = cardMap(item);
      final name = row['name'],
          value = cardDecimal(row['value']),
          unit = row['unit'];
      if (name is! String ||
          value == null ||
          unit is! String ||
          _wallet.hasMatch(name))
        continue;
      if ((name.endsWith('剩余电量') && _energy.hasMatch(unit)) ||
          (name.endsWith('电价') &&
              unit.startsWith('元/') &&
              _energy.hasMatch(unit.substring(2))) ||
          ((name.endsWith('电费余额') || name.endsWith('估算电费')) && unit == '元')) {
        values.add((name: name, value: value, unit: unit));
      }
    }
    return CardReading._(
      address is String && address.isNotEmpty ? address : '学校默认电表',
      values,
    );
  }

  static CardReading parse(CardLocation room, CardJson data) {
    for (final field in cardLocationFields) {
      if (data[field] != null && data[field].toString() != room.fields[field]) {
        throw const CardFailure('room_mismatch', '学校返回的电表与所选房间不一致。');
      }
    }
    final rows = data['templateList'];
    if (rows is! List)
      throw const CardFailure('invalid_response', '学校未返回电表读数。');
    final values = <CardMeterLine>[];
    void group(List items, [String? groupName]) {
      final prefix = groupName == null || groupName.isEmpty
          ? ''
          : '$groupName · ';
      final quantities = <String>[], prices = <String>[];
      var tagged = false;
      var balance = false;
      for (final item in items.whereType<Map>()) {
        final label = item['name'] is String
            ? (item['name'] as String).trim()
            : '';
        if (!_visible(item['show']) ||
            _wallet.hasMatch(label) ||
            item['code'] == 'ykt_balance')
          continue;
        final unit = item['unit'], value = cardDecimal(item['value']);
        if (unit is String && value != null) {
          String? title;
          if (item['code'] == 'quantity' && _energy.hasMatch(unit)) {
            title = '剩余电量';
            quantities.add(value);
          } else if (item['code'] == 'price' &&
              unit.startsWith('元/') &&
              _energy.hasMatch(unit.substring(2))) {
            title = '电价';
            prices.add(value);
          } else if (item['code'] == 'balance' && unit == '元') {
            title = '电费余额';
            balance = true;
          }
          if (title != null && prefix.isEmpty && meterCircuit(label) != null)
            tagged = true;
          if (title != null)
            values.add((
              name: prefix.isEmpty && meterCircuit(label) != null
                  ? '${meterCircuit(label)} · $title'
                  : '$prefix$title',
              value: value,
              unit: unit,
            ));
        }
        if (groupName == null && item['children'] is List)
          group(item['children'], label);
      }
      // Estimate only within one meter. Never combine readings across rooms or wallets.
      if (!balance &&
          !tagged &&
          quantities.length == 1 &&
          prices.length == 1 &&
          !prices.single.startsWith('-') &&
          RegExp('[1-9]').hasMatch(prices.single)) {
        values.add((
          name: '${prefix}估算电费',
          value: estimateFee(quantities.single, prices.single),
          unit: '元',
        ));
      }
    }

    group(rows);
    return CardReading._(room.label, values, location: room);
  }
}

String estimateFee(String quantity, String price) {
  int scale(String text) =>
      text.contains('.') ? text.split('.').last.length : 0;
  final denominator = BigInt.from(10).pow(scale(quantity) + scale(price));
  final product =
      BigInt.parse(quantity.replaceFirst('.', '')) *
      BigInt.parse(price.replaceFirst('.', ''));
  final cents =
      (product.abs() * BigInt.from(100) + denominator ~/ BigInt.two) ~/
      denominator;
  return '${product.isNegative && cents != BigInt.zero ? '-' : ''}${cents ~/ BigInt.from(100)}.${(cents % BigInt.from(100)).toString().padLeft(2, '0')}';
}

class CardProfile {
  const CardProfile(this.balance, this.details, this.wallets);
  final String? balance;
  final Map<String, String> details;
  final List<({String name, String? balance})> wallets;
  static CardProfile parse(Object? raw, String account) {
    final user = cardMap(cardMap(raw)['user']);
    if (user['idSerial'] != null && user['idSerial'].toString() != account)
      throw const CardFailure('identity_mismatch', '一卡通返回的学号与当前账号不一致。');
    const labels = {
      'username': '姓名',
      'accStatusName': '账户状态',
      'departName': '部门',
      'positionName': '身份',
      'effectDate': '有效期',
    };
    return CardProfile(
      cardDecimal(user['balance']),
      {
        for (final entry in labels.entries)
          if (user[entry.key] is String &&
              (user[entry.key] as String).isNotEmpty)
            entry.value: user[entry.key] as String,
      },
      [
        if (user['accTypes'] is List)
          for (final row in (user['accTypes'] as List).whereType<Map>())
            if (row['typeName'] is String)
              (
                name: row['typeName'] as String,
                balance: cardDecimal(row['balance']),
              ),
      ],
    );
  }
}
