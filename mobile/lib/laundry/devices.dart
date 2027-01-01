import '../academic/campus_source.dart';
import '../json_types.dart';

List<Json> laundryRows(Object? value) => value is List
    ? value
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList()
    : [];
String laundryText(Object? value) =>
    value is String || value is num ? '$value' : '';

class LaundryDevices {
  Json? result;
  bool busy = false;
  String? error;
}

/// Overview and follow picker must merge the same confirmed inventory.
/// Do not infer an active cycle for an absent device.
Future<Json> readLaundryDevices(LaundrySource store, Json options) async {
  final result = await store.queryService('laundry-devices', options: options);
  if (result['availableDevices'] is! List) throw const FormatException();
  final display = await store.rememberLaundryDevices(
    laundryText(options['shopId']),
    laundryRows(result['availableDevices']),
    all: result['allDevices'] is List
        ? laundryRows(result['allDevices'])
        : null,
  );
  return {...result, 'displayDevices': display};
}
