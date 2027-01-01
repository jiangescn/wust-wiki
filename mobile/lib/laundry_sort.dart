import 'dart:math' as math;

int compareLaundryWashers(Map<String, dynamic> a, Map<String, dynamic> b) {
  (int, String) key(String value) {
    final match = RegExp(r'^([南北])楼?([0-9].*)$').firstMatch(value);
    return match == null ? (2, value) : (match[1] == '南' ? 0 : 1, match[2]!);
  }

  final left = key('${a['name']}'), right = key('${b['name']}');
  if (left.$1 != right.$1) return left.$1.compareTo(right.$1);
  final l = RegExp(r'[0-9]+|[^0-9]+')
      .allMatches(left.$2)
      .map((m) => m[0]!)
      .toList();
  final r = RegExp(r'[0-9]+|[^0-9]+')
      .allMatches(right.$2)
      .map((m) => m[0]!)
      .toList();
  for (var i = 0; i < math.min(l.length, r.length); i++) {
    final ln = int.tryParse(l[i]), rn = int.tryParse(r[i]);
    final diff = ln != null && rn != null
        ? ln.compareTo(rn)
        : l[i].compareTo(r[i]);
    if (diff != 0) return diff;
  }
  final length = l.length.compareTo(r.length);
  return length == 0 ? '${a['id']}'.compareTo('${b['id']}') : length;
}
