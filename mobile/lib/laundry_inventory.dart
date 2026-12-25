import 'laundry_follow.dart';
import 'foundation/campus_parsers.dart' show compareLaundryWashers;

// Device names observed from public idle responses on 2026-12-10. This is
// a positive catalog, never a numeric range or a cached status response.
// 58 names confirmed across independent responses. The user additionally
// confirmed 南4楼 has devices 1–6 on 2026-12-10, including 南楼4-3.
const _observedNames = <String, List<String>>{
  '202608251409070000019431923484': [
    '北楼1-1',
    '北楼1-2',
    '北楼1-3',
    '北楼1-4',
    '南楼3-1',
    '南楼3-2',
    '南楼3-3',
    '南楼3-4',
    '南楼3-5',
    '南楼3-6',
    '北楼13-1',
    '北楼13-2',
    '北楼12-1',
    '北楼12-2',
    '北11-1',
    '北11-2',
    '北楼10-1',
    '北楼10-2',
    '北楼9-1',
    '北楼9-2',
    '北楼8-1',
    '北楼8-2',
    '北楼7-1',
    '北楼7-2',
    '南楼6-1',
    '南楼6-2',
    '南楼6-3',
    '南楼6-4',
    '南楼6-5',
    '南楼6-6',
    '南5-1',
    '南5-2',
    '南5-3',
    '南5-4',
    '南5-5',
    '南5-6',
    '南楼4-1',
    '南楼4-2',
    '南楼4-3',
    '南楼4-4',
    '南楼4-5',
    '南楼4-6',
    '南楼13-1',
    '南楼13-2',
    '南楼12-1',
    '南楼12-2',
    '南楼11-1',
    '南楼11-2',
    '南楼10-1',
    '南楼10-2',
    '南楼9-1',
    '南楼9-2',
    '南楼8-1',
    '南楼7-1',
    '南楼7-2',
    '南楼1-1',
    '南楼1-2',
    '南楼1-3',
    '南楼1-4',
  ],
};

int? confirmedLaundryBuildingCount(String shopId, String filter) =>
    shopId == '202608251409070000019431923484' &&
        {'南4-', '南5-'}.contains(laundryFilterKey(filter))
    ? 6
    : null;

class LaundryInventory {
  final _names = <String, Map<String, String>>{};

  void restore(Object? value) {
    if (value is! Map) return;
    for (final entry in value.entries) {
      if (entry.key is! String || entry.value is! List) continue;
      _remember(entry.key as String, entry.value as List);
    }
  }

  void _remember(String shopId, Iterable<Object?> values) {
    final names = _names.putIfAbsent(shopId, () => {});
    for (final value in values) {
      if (value is String && value.trim().isNotEmpty && value.length <= 256) {
        names[normalizeLaundryFilter(value)] = value.trim();
      }
    }
  }

  List<Map<String, dynamic>> observe(
    String shopId,
    List<Map<String, dynamic>> available, {
    List<Map<String, dynamic>>? all,
  }) {
    if (all == null) {
      // Seed only a new catalog. A full list (also an empty one) or its
      // persisted snapshot already supersedes the bundled names.
      if (!_names.containsKey(shopId))
        _remember(shopId, _observedNames[shopId] ?? []);
    } else {
      // An authoritative complete list supersedes old names, including removals.
      _names[shopId] = {};
      _remember(shopId, all.map((device) => device['name']));
    }
    _remember(shopId, available.map((device) => device['name']));
    final idle = {
      for (final device in available)
        if (device['name'] is String)
          normalizeLaundryFilter(device['name'] as String),
    };
    return [
      for (final entry in _names[shopId]!.entries)
        <String, dynamic>{
          'name': entry.value,
          'available': idle.contains(entry.key),
          'statusLabel': idle.contains(entry.key) ? '空闲' : '非空闲',
        },
    ]..sort(compareLaundryWashers);
  }

  Map<String, List<String>> toJson() => {
    for (final entry in _names.entries) entry.key: entry.value.values.toList(),
  };
}
