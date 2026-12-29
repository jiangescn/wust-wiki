import 'dart:convert';

import '../laundry_follow.dart';
import '../laundry_inventory.dart';
import 'models.dart';

typedef LaundryShop = ({String id, String name, String filter});

/// Device preferences only. This does not own a school or laundry login.
/// Follow changes are durable before notification. The public device
/// inventory can still be used if its best-effort write fails.
class LaundryPreferences {
  LaundryPreferences(this._save, this._onFollowChanged);

  final Future<void> Function(Json) _save;
  final void Function() _onFollowChanged;
  LaundryShop? shop;
  List<LaundryFollow> _follows = [];
  List<LaundryFollow> get follows => List.unmodifiable(_follows);
  final _inventory = LaundryInventory();
  Future<void> _followWrite = Future.value();
  Future<void> _inventoryWrite = Future.value();

  void restore(Json raw) {
    if (raw['laundryShopId'] case final String id when id.isNotEmpty) {
      if (raw['laundryShopName'] case final String name when name.isNotEmpty) {
        final filter = raw['laundryShopFilter'];
        shop = (id: id, name: name, filter: filter is String ? filter : '');
      }
    }
    if (raw['laundryFollows'] case final String encoded) {
      try {
        final values = jsonDecode(encoded);
        final seen = <String>{};
        if (values is List) {
          _follows = [
            for (final value in values)
              if (LaundryFollow.fromJson(value) case final follow?)
                if (seen.add(follow.id)) follow,
          ];
        }
      } on FormatException {
        // Other settings remain usable when this preference is malformed.
      }
    }
    if (raw['laundryInventory'] case final String encoded) {
      try {
        _inventory.restore(jsonDecode(encoded));
      } on FormatException {
        // A damaged device catalog does not affect login or other settings.
      }
    }
  }

  Future<void> rememberLaundryShop(
    String id,
    String name, {
    String filter = '',
  }) async {
    shop = (id: id, name: name, filter: filter);
    try {
      await _save({
        'laundryShopId': id,
        'laundryShopName': name,
        'laundryShopFilter': filter,
      });
    } on Exception {
      return;
    }
  }

  Future<List<Json>> rememberLaundryDevices(
    String shopId,
    List<Json> available, {
    List<Json>? all,
  }) {
    final task = _inventoryWrite.catchError((Object _) {}).then((_) async {
      final devices = _inventory.observe(shopId, available, all: all);
      try {
        await _save({'laundryInventory': jsonEncode(_inventory.toJson())});
      } on Exception {
        // Keep the fresh query usable; the in-memory catalog still survives refreshes.
      }
      return devices;
    });
    _inventoryWrite = task.then((_) {});
    return task;
  }

  Future<void> addLaundryFollow(LaundryFollow follow) => _writeLaundryFollows(
    (items) =>
        items.any((item) => item.id == follow.id) ? items : [...items, follow],
  );

  Future<void> removeLaundryFollow(String id) => _writeLaundryFollows(
    (items) => items.where((item) => item.id != id).toList(),
  );

  Future<void> _writeLaundryFollows(
    List<LaundryFollow> Function(List<LaundryFollow>) change,
  ) {
    final task = _followWrite.catchError((Object _) {}).then((_) async {
      final next = change(_follows);
      await _save({
        'laundryFollows': jsonEncode(
          next.map((item) => item.toJson()).toList(),
        ),
      });
      _follows = next;
      _onFollowChanged();
    });
    _followWrite = task;
    return task;
  }
}
