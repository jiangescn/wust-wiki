import 'dart:convert';

String normalizeLaundryFilter(String value) => value
    .replaceAll(RegExp(r'\s'), '')
    .replaceFirstMapped(RegExp(r'^([南北])楼'), (match) => match[1]!)
    .replaceAll(RegExp(r'[－—–]'), '-')
    .toLowerCase();

final _buildingFilter = RegExp(r'^([南北])(\d+)(?:层|楼|-)?$');
final _washerName = RegExp(r'^([南北])(\d+)-(\d+)$');

String laundryFilterKey(String filter) {
  final value = normalizeLaundryFilter(filter);
  final building = _buildingFilter.firstMatch(value);
  return building == null ? value : '${building[1]}${int.parse(building[2]!)}-';
}

String laundryFilterLabel(String filter) {
  final value = normalizeLaundryFilter(filter);
  if (value == '@other') return '其他设备';
  if (value == '南' || value == '北') return '${value}区';
  final building = _buildingFilter.firstMatch(value);
  return building == null
      ? filter
      : '${building[1]}${int.parse(building[2]!)}楼';
}

bool matchesLaundryFilter(String name, String filter) {
  final value = normalizeLaundryFilter(filter),
      normalized = normalizeLaundryFilter(name);
  final machine = _washerName.firstMatch(normalized);
  if (value == '@other') return machine == null;
  final building = _buildingFilter.firstMatch(value);
  if (building != null) {
    return machine != null &&
        machine[1] == building[1] &&
        int.parse(machine[2]!) == int.parse(building[2]!);
  }
  final exact = _washerName.firstMatch(value);
  if (exact != null) {
    return machine != null &&
        machine[1] == exact[1] &&
        int.parse(machine[2]!) == int.parse(exact[2]!) &&
        int.parse(machine[3]!) == int.parse(exact[3]!);
  }
  return normalized.contains(value.replaceFirst(RegExp(r'(?<=\d)[层楼]$'), '-'));
}

class LaundryFollow {
  const LaundryFollow({
    required this.shopId,
    required this.shopName,
    this.filter = '',
    this.machineCount,
  });
  final String shopId, shopName, filter;
  final int? machineCount;
  String get id => jsonEncode([shopId, laundryFilterKey(filter)]);
  String get title => filter.isEmpty
      ? shopName.replaceFirst(RegExp(r'^武汉科技大学'), '')
      : laundryFilterLabel(filter);
  Map<String, dynamic> toJson() => {
    'shopId': shopId,
    'shopName': shopName,
    'filter': filter,
    if (machineCount != null) 'machineCount': machineCount,
  };
  static LaundryFollow? fromJson(Object? value) {
    if (value is! Map ||
        value['shopId'] is! String ||
        value['shopName'] is! String)
      return null;
    final id = (value['shopId'] as String).trim(),
        name = (value['shopName'] as String).trim();
    if (id.isEmpty || name.isEmpty) return null;
    final count = value['machineCount'];
    return LaundryFollow(
      shopId: id,
      shopName: name,
      filter: value['filter'] is String
          ? (value['filter'] as String).trim()
          : '',
      machineCount: count is int && count >= 0 ? count : null,
    );
  }
}
