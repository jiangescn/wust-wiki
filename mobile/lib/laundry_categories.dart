import 'laundry_follow.dart';

class LaundryArea {
  const LaundryArea(this.key, this.label, this.buildings);
  final String key, label;
  final List<int> buildings;
}

// Observed through the existing public API on 2026-12-10, not a complete
// inventory or a live status list. Live names extend this positive catalog;
// missing buildings are never inferred from numeric gaps.
const _observedBuildings = <String, Map<String, List<int>>>{
  '202608251409070000019431923484': {
    '南': [1, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13],
    '北': [1, 7, 8, 9, 10, 11, 12, 13],
  },
};

List<LaundryArea> laundryAreas(
  String shopId,
  Iterable<Map<String, dynamic>> devices,
) {
  final buildings = <String, Set<int>>{
    for (final entry in (_observedBuildings[shopId] ?? {}).entries)
      entry.key: {...entry.value},
  };
  var other = false;
  for (final device in devices) {
    final name = device['name'];
    if (name is! String || name.trim().isEmpty) continue;
    final match = RegExp(
      r'^([南北])(\d+)-(\d+)$',
    ).firstMatch(normalizeLaundryFilter(name));
    if (match == null) {
      other = true;
      continue;
    }
    final building = int.tryParse(match[2]!);
    if (building != null && building > 0)
      buildings.putIfAbsent(match[1]!, () => {}).add(building);
  }
  return [
    for (final key in ['南', '北'])
      if (buildings[key]?.isNotEmpty == true)
        LaundryArea(key, '${key}区', buildings[key]!.toList()..sort()),
    if (other && buildings.isNotEmpty) const LaundryArea('@other', '其他设备', []),
  ];
}
