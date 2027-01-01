import '../json_types.dart';
import '../laundry_follow.dart';
import 'laundry_preferences.dart';
import 'query_source.dart';

abstract interface class CampusServiceSource implements SchoolQuerySource {
  void cancelServiceQuery();
  LaundryPreferences get laundryPreferences;
  LaundryShop? get laundryShop;
}

abstract interface class LaundrySource implements CampusServiceSource {
  List<LaundryFollow> get laundryFollows;
  Future<List<Json>> rememberLaundryDevices(
    String shopId,
    List<Json> available, {
    List<Json>? all,
  });
  Future<void> addLaundryFollow(LaundryFollow follow);
  Future<void> removeLaundryFollow(String id);
}
