import 'access.dart';
import 'models.dart';

/// The school can put the circuit in a building, floor, room or final
/// sub-area. We only pair unambiguous options from one returned location list.
/// Their original paths (including leading zeros) remain separate throughout.
class MeterPlace {
  const MeterPlace(this.label, this.first, {this.circuit, this.cooling});
  final String label;
  final CardLocation first;
  final String? circuit;
  final CardLocation? cooling;
  bool get end => first.end;
  String get name => label.split(' / ').last;

  static final _tag = RegExp(r'(?:插座|照明|普通用电|生活用电|空调)(?:用电|电表|电费|电量|表|电)?');
  static final _trim = RegExp(r'^[\s·()（）【】\[\]_-]+|[\s·()（）【】\[\]_-]+$');

  static (String, String?) _parts(CardLocation item) {
    final name = item.label.split(' / ').last;
    final matches = _tag.allMatches(name);
    if (matches.length != 1) return (name, null);
    final tag = matches.single.group(0)!;
    final stem = name.replaceFirst(tag, '').replaceAll(_trim, '').trim();
    return (stem, tag.startsWith('空调') ? '空调' : '插座');
  }

  // Old dorms use 1 + floor + two digits. Qinhu uses 2 + the socket
  // label, including the extra 9 on B/D and both floor digits on A/C.
  // Only normalize display labels, never the IDs submitted to the school.
  static bool _qinhuWing(String building, String wing) =>
      building == '沁湖一舍AB栋' && (wing == 'A栋' || wing == 'B栋') ||
      building == '沁湖一舍CD栋' && (wing == 'C栋' || wing == 'D栋');

  static String? _airRoomPrefix(MeterPlace? parent) {
    if (parent?.cooling == null || parent!.first.next != 'room') return null;
    final parts = parent.first.label.split(' / ');
    final match = RegExp(r'^([A-D]栋)?照明([1-9]|1[0-3])层$')
        .firstMatch(parts.last);
    if (match == null) return null;
    final wing = match[1] ?? '';
    final floor = match[2]!;
    final air = parent.cooling!.label.split(' / ').last;
    final base = '$wing${floor}层';
    if (air != '$base（空调）' && air != '$base(空调)') return null;
    if (wing.isEmpty) return floor.length == 1 ? '1$floor' : null;
    if (parts.length < 2 || !_qinhuWing(parts[parts.length - 2], wing))
      return null;
    return wing == 'B栋' || wing == 'D栋' ? '29$floor' : '2$floor';
  }

  static List<MeterPlace> _merge(
    MeterPlace? parent,
    List<CardLocation> items, {
    List<CardLocation>? parallel,
  }) {
    final path = parent?.label;
    final prefix = _airRoomPrefix(parent);
    final literalRooms = {
      if (prefix != null)
        for (final item in items) item.label.split(' / ').last,
    };
    final groups =
        <(String, String?, bool, String?), List<(CardLocation, String?)>>{};
    void collect(List<CardLocation> list, String? inherited) {
      for (final item in list) {
        final (name, tag) = _parts(item);
        final circuit = tag ?? inherited;
        final type = item.steps.lastOrNull?['type'];
        final prefixed =
            prefix != null &&
            inherited == '空调' &&
            tag == null &&
            type == 'room' &&
            item.end &&
            name.startsWith(prefix) &&
            !literalRooms.contains(name) &&
            RegExp(r'^[0-9]{2}房间$').hasMatch(name.substring(prefix.length));
        final stem = prefixed ? name.substring(1) : name;
        final key = (stem, type, item.end, item.next);
        (groups[key] ??= []).add((item, circuit));
      }
    }

    collect(items, parent?.circuit);
    if (parallel != null) collect(parallel, '空调');
    String join(String label) =>
        [if (path != null && path.isNotEmpty) path, label].join(' / ');
    final out = <MeterPlace>[];
    for (final entry in groups.entries) {
      final stem = entry.key.$1;
      final group = entry.value;
      final normal = group.where((e) => e.$2 == '插座').singleOrNull;
      final air = group.where((e) => e.$2 == '空调').singleOrNull;
      if (group.length == 2 && normal != null && air != null) {
        out.add(
          MeterPlace(
            join(stem.isEmpty ? '插座和空调' : stem),
            normal.$1,
            circuit: '插座',
            cooling: air.$1,
          ),
        );
      } else {
        for (final (item, role) in group) {
          final original = item.label.split(' / ').last;
          out.add(
            MeterPlace(
              join(
                parallel != null && role != null && _parts(item).$2 == null
                    ? '$original（$role）'
                    : original,
              ),
              item,
              circuit: role,
            ),
          );
        }
      }
    }
    return out;
  }

  static Future<List<MeterPlace>> choices(
    CardAccess client,
    MeterPlace? parent,
    bool Function() active,
  ) async {
    if (!active()) return const [];
    final first = await client.locations(parent?.first ?? CardLocation({}, ''));
    if (!active()) return const [];
    final other = parent?.cooling;
    final cooling = other == null ? null : await client.locations(other);
    return active() ? _merge(parent, first, parallel: cooling) : const [];
  }

  /// The selected room may be followed by a final circuit selector. Do not
  /// silently choose among different rooms, floors, or unrelated utilities.
  bool get isCircuitPair =>
      end &&
      cooling != null &&
      first.steps.lastOrNull?['type'] == 'subArea' &&
      first.fields['room']!.isNotEmpty &&
      first.fields['room'] == cooling!.fields['room'];

  static const _unavailable = {
    'temporary_failure',
    'school_timeout',
    'school_unavailable',
    'missing_reading',
    'reading_missing',
  };

  // The default meter can be one branch only. Follow its actual address and
  // validate every returned ID before reading a peer. Reuse the first result.
  static Future<MeterSnapshot?> current(
    CardAccess client,
    bool Function() active,
  ) async {
    final reading = await client.currentReading();
    if (reading == null || !active()) return null;
    final initial = MeterSnapshot(reading.address, MeterAccount.split(reading));
    final parts = reading.address.split(' / ');
    if (initial.accounts.length != 1 ||
        parts.length < 3 ||
        parts.length > cardLocationFields.length ||
        meterCircuit(parts[parts.length - 2]) == null ||
        !RegExp(r'^[0-9]+房间$').hasMatch(parts.last))
      return initial;
    final source = reading.location;
    MeterPlace? parent;
    int start = 0;
    // The local transport already has the building's verified identifiers.
    // The Wiki transport instead validates the full path returned by locations.
    if (source != null &&
        source.fields['level']!.isNotEmpty &&
        source.fields['building']!.isNotEmpty &&
        source.fields['subArea']!.isEmpty) {
      start = parts.length - 2;
      final building = parts.take(start).join(' / ');
      parent = MeterPlace(
        building,
        CardLocation(
          {...source.fields, 'level': '', 'room': ''},
          building,
          next: 'level',
        ),
      );
    }
    try {
      for (int i = start; i < parts.length; i++) {
        if (!active()) return null;
        final list = await choices(client, parent, active);
        final partial = parts.take(i + 1).join(' / ');
        final match = list
            .where(
              (p) => p.first.label == partial || p.cooling?.label == partial,
            )
            .singleOrNull;
        if (match == null || match.end != (i == parts.length - 1))
          return initial;
        final location = match.first.label == partial
            ? match.first
            : match.cooling!;
        if (source != null &&
            location.fields.entries.any(
              (e) => e.value.isNotEmpty && e.value != source.fields[e.key],
            ))
          return initial;
        if (i == parts.length - 2 && match.cooling == null) return initial;
        parent = match;
      }
      if (parent == null || parent.cooling == null) return initial;
      return await parent.read(client, active, known: reading);
    } on CardFailure catch (e) {
      // A missing optional list should not hide a valid default reading.
      if (!client.authenticated ||
          !const {
            'no_locations',
            ..._unavailable,
            'invalid_path',
            'location_missing',
            'room_missing',
            'invalid_response',
          }.contains(e.code))
        rethrow;
      return initial;
    }
  }

  Future<MeterSnapshot?> read(
    CardAccess client,
    bool Function() active, {
    CardReading? known,
  }) async {
    final accounts = <MeterAccount>[];
    final failed = <String>[];
    for (final (location, name) in [
      (first, circuit),
      if (cooling != null) (cooling!, '空调'),
    ]) {
      if (!active()) return null;
      try {
        final result = known != null && known.address == location.label
            ? known
            : await client.reading(location);
        if (!active()) return null;
        accounts.addAll(MeterAccount.split(result, circuit: name));
      } on CardFailure catch (e) {
        // Stale paths, session failures and identity mismatches must stop the
        // batch. A missing reading on one valid circuit does not hide its peer.
        if (cooling == null ||
            !client.authenticated ||
            !_unavailable.contains(e.code))
          rethrow;
        failed.add(name!);
      }
    }
    if (accounts.isEmpty)
      throw const CardFailure('missing_reading', '学校暂未返回电表读数。');
    return MeterSnapshot(label, accounts, missing: failed);
  }
}

class MeterSnapshot {
  const MeterSnapshot(this.address, this.accounts, {this.missing = const []});
  final String address;
  final List<MeterAccount> accounts;
  final List<String> missing;

  /// Display only. The full path and the original meter IDs stay intact.
  String get shortAddress {
    final parts = address.split(' / ');
    if (parts.length < 3) return address;
    final room = parts.removeLast().trim();
    final wing = RegExp(r'^([A-D]栋)(?:照明)?\d+层(?:[（(]空调[）)])?$')
        .firstMatch(parts.last)?[1];
    if (wing != null && MeterPlace._qinhuWing(parts[parts.length - 2], wing)) {
      parts.removeLast();
      parts.last = '沁湖一舍$wing';
    } else if (parts.length > 2 &&
        RegExp(r'^(?:照明|插座|空调)?第?[\d一二三四五六七八九十]+(?:楼|层|F)(?:[（(].*?[）)])?$')
            .hasMatch(parts.last)) {
      parts.removeLast();
    }
    final building = parts.last
        .replaceFirst(RegExp(r'^.+?校区\s*'), '')
        .replaceFirst('学生公寓', '公寓')
        .replaceFirst('学生宿舍', '宿舍')
        .trim();
    final number = room.replaceFirst(RegExp(r'\s*(?:号\s*)?房间$'), '室');
    if (building.isEmpty || building.endsWith('校区')) return number;
    return '$building · $number';
  }
}

/// Only use the published residential rate when the school gave no rate.
/// Both lighting and air conditioning are listed at this rate in the WUST
/// logistics guide https://www.wust.edu.cn/info/1501/404861.htm .
const referenceElectricityRate = '0.57';

class MeterAccount {
  MeterAccount(this.name, List<CardMeterLine> lines)
    : values = List.unmodifiable(lines);
  final String name;
  final List<CardMeterLine> values;

  static List<MeterAccount> split(CardReading reading, {String? circuit}) {
    final groups = <String, List<CardMeterLine>>{};
    for (final line in reading.meters) {
      // The Wiki route can return both "空调 · 剩余电量" and "空调剩余电量".
      // Keep the original group as the key to avoid mixing two socket meters.
      final key = const [
        '剩余电量',
        '电费余额',
        '电价',
        '估算电费',
      ].firstWhere(line.name.endsWith);
      final label = line.name
          .substring(0, line.name.length - key.length)
          .replaceFirst(RegExp(r'\s*·?\s*$'), '');
      final group = label.isEmpty
          ? circuit ?? meterCircuit(reading.address) ?? ''
          : label;
      (groups[group] ??= []).add((
        name: key,
        value: line.value,
        unit: line.unit,
      ));
    }
    final names = <String, int>{};
    for (final key in groups.keys) {
      final name = meterCircuit(key) ?? key;
      names[name] = (names[name] ?? 0) + 1;
    }
    final out = <MeterAccount>[];
    for (final g in groups.entries) {
      if (!g.value.any((m) => m.name == '剩余电量' || m.name == '电费余额')) continue;
      final name = meterCircuit(g.key) ?? g.key;
      out.add(MeterAccount(names[name] == 1 ? name : g.key, g.value));
    }
    return out;
  }

  CardMeterLine? _one(String key) =>
      values.where((m) => m.name == key).singleOrNull;
  bool get ambiguous =>
      values.map((m) => m.name).toSet().length != values.length;
  CardMeterLine? get quantity => _one('剩余电量');
  CardMeterLine? get price => _one('电价');
  CardMeterLine? get balance => _one('电费余额');

  String? get estimate {
    if (ambiguous || balance != null || quantity == null) return null;
    final schoolEstimate = _one('估算电费');
    if (schoolEstimate != null) return schoolEstimate.value;
    final rate = price?.value ?? referenceElectricityRate;
    if (rate.startsWith('-') || !RegExp('[1-9]').hasMatch(rate)) return null;
    return estimateFee(quantity!.value, rate);
  }
}
