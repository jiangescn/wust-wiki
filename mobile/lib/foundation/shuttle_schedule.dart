import 'package:html/dom.dart';
import 'package:html/parser.dart' as html;

import 'campus/data.dart';
import 'campus/html_text.dart';

String shuttleSignatureInput(String timestamp) =>
    'timestamp=$timestamp,key=lianyi2019';

/// A structured schedule is only returned for explicit departure times.
/// The authenticated card can also be a text announcement, an image, or
/// a replacement layout. Never infer journeys or dates from prose.
Map<String, dynamic> parseShuttle(String input) =>
    _readShuttleTables(_shuttleDocument(input));

DocumentFragment _shuttleDocument(String input) {
  var doc = html.parseFragment(input);
  if (doc.querySelector('table') == null &&
      RegExp(r'&lt;table\b', caseSensitive: false).hasMatch(input)) {
    doc = html.parseFragment(doc.text ?? '');
  }
  for (final element in doc.querySelectorAll(
    'script,style,noscript,form,iframe,object,embed,svg,template,[hidden],input,button',
  )) {
    element.remove();
  }
  return doc;
}

Map<String, dynamic> readShuttleCard(String input) {
  final doc = _shuttleDocument(input);
  try {
    return _readShuttleTables(doc);
  } on CampusParseException catch (error) {
    if (error.code != 'invalid_schedule') rethrow;
    final lines = [for (final node in doc.nodes) ...campusParagraphs(node)];
    final body = lines.join('\n');
    if (RegExp(r'校车|通勤车|班车|发车|停运|停驶|班次|车队管家').hasMatch(body)) {
      return {
        'title': '校车通知',
        'departures': <Map<String, dynamic>>[],
        'notes': <String>[],
        'sourceText': body,
      };
    }
    if (doc.querySelector('img') != null) {
      campusFail('shuttle_image', '学校发布的是图片，请到信息门户查看。');
    }
    if (body.isEmpty) campusFail('shuttle_empty', '信息门户暂未提供校车信息。');
    rethrow;
  }
}

class _ShuttleCell {
  _ShuttleCell(this.row, this.span, this.text);
  final int row, span;
  final String text;
}

List<List<_ShuttleCell?>> _shuttleGrid(Element table) {
  final grid = <List<_ShuttleCell?>>[];
  Element? parentTable(Element node) {
    var parent = node.parent;
    while (parent != null && parent.localName != 'table') {
      parent = parent.parent;
    }
    return parent;
  }

  final rows = table
      .querySelectorAll('tr')
      .where((r) => parentTable(r) == table)
      .toList();
  for (var r = 0; r < rows.length; r++) {
    while (grid.length <= r) {
      grid.add([]);
    }
    var column = 0;
    for (final node in rows[r].children.where(
      (n) => ['td', 'th'].contains(n.localName),
    )) {
      while (column < grid[r].length && grid[r][column] != null) {
        column++;
      }
      final rawSpan = int.tryParse(node.attributes['rowspan']?.trim() ?? '1');
      final rs = rawSpan == 0 ? rows.length - r : rawSpan;
      final cs = int.tryParse(node.attributes['colspan']?.trim() ?? '1');
      if (rs == null ||
          cs == null ||
          rs < 1 ||
          cs < 1 ||
          r + rs > rows.length ||
          cs > 100 ||
          column + cs > 100)
        campusFail('invalid_schedule', '校车表格合并单元格无效。');
      final cell = _ShuttleCell(r, cs, campusParagraphs(node).join(' '));
      for (var y = r; y < r + rs; y++) {
        while (grid.length <= y) {
          grid.add([]);
        }
        while (grid[y].length < column + cs) {
          grid[y].add(null);
        }
        for (var x = column; x < column + cs; x++) {
          if (grid[y][x] != null) campusFail('invalid_schedule', '校车表格单元格重叠。');
          grid[y][x] = cell;
        }
      }
      column += cs;
    }
  }
  return grid;
}

typedef _ShuttleColumns = ({
  int days,
  int origin,
  int destination,
  int direction,
  int time,
  int route,
  int note,
  Map<int, String> campuses,
});

_ShuttleColumns? _shuttleColumns(List<_ShuttleCell?> row) {
  final labels = row
      .map((v) => (v?.text ?? '').replaceAll(RegExp(r'[\s\u200b\ufeff：:]'), ''))
      .toList();
  int index(String pattern) =>
      labels.indexWhere(RegExp('^($pattern)\$').hasMatch);
  final origin = index('起点站?|起始站|始发站?|始发地|发车地点|出发地|出发校区|发车校区|上车地点');
  final destination = index('终点站?|目的地|到达地|到达校区|抵达校区|下车地点');
  final direction = index('方向|运行方向|行车方向|发车方向|起止站点?|起讫点');
  final time = index('发车时[间刻]|发车时间表|出发时间|开车时间|时间|时刻|班次时间');
  final days = index('日期|运行日期|运营日期|运行时间|星期|周次|运行日|工作日|行车日期');
  final route = index('行车路线|行车线路|行车路径|运行线路|运行路线|途经站点|途径站点|线路|路线|途经|途径|停靠站点');
  final note = index('说明|备注');
  final campuses = <int, String>{};
  // Some published holiday tables give only a departure campus per column.
  for (final (i, label) in labels.indexed) {
    final match = RegExp(r'^(.{1,22}校区(?:[（(].{1,16}?[)）])?)发车(?:时[刻间])?$')
        .firstMatch(label);
    if (match != null) campuses[i] = match[1]!;
  }
  if (time >= 0 && (origin >= 0 && destination >= 0 || direction >= 0)) {
    campuses.clear();
  } else if (campuses.isEmpty || days < 0) {
    return null;
  }
  return (
    days: days,
    origin: origin,
    destination: destination,
    direction: direction,
    time: time,
    route: route,
    note: note,
    campuses: campuses,
  );
}

final _shuttleClock = RegExp(r'(?<!\d)(\d{1,2})\s*[:：]\s*(\d{2})(?!\d)');
final _timeSeparator = RegExp(r'^[、,，；;。/\s]+|[、,，；;。/\s]+$');

List<({String time, String detail})> _shuttleTimes(String text) {
  final times = _shuttleClock.allMatches(text).toList();
  if (times.isEmpty || RegExp(r'\d\s*(?:到|至|[-–—－~～])\s*\d').hasMatch(text)) {
    campusFail('invalid_schedule', '请查看学校公布的发车时段。');
  }
  // Preserve qualifiers such as alternate routes. A time range is not
  // a pair of departures, and a stray partial time must not be discarded.
  final prefix = text.substring(0, times.first.start).trim();
  if (RegExp(r'[:：]|下午|晚上|上午').hasMatch(prefix)) {
    campusFail('invalid_schedule', '请查看学校公布的发车时刻。');
  }
  final entries = <({String time, String detail})>[];
  for (final (i, match) in times.indexed) {
    if (int.parse(match[1]!) >= 24 || int.parse(match[2]!) >= 60) {
      campusFail('invalid_schedule', '校车发车时间无效。');
    }
    final end = i + 1 == times.length ? text.length : times[i + 1].start;
    final suffix = text
        .substring(match.end, end)
        .replaceAll(_timeSeparator, '')
        .trim();
    if (RegExp(r'\d\s*[:：]|[:：]\s*\d').hasMatch(suffix))
      campusFail('invalid_schedule', '校车发车时间不完整。');
    entries.add((
      time: '${match[1]}:${match[2]}',
      detail: [
        if (prefix.isNotEmpty) prefix,
        if (suffix.isNotEmpty) suffix,
      ].join(' '),
    ));
  }
  return entries;
}

Map<String, dynamic> _readShuttleTables(DocumentFragment doc) {
  final departures = <Map<String, dynamic>>[];
  final notes = <String>{};
  final used = <Element>[];
  String? title;
  for (final table in doc.querySelectorAll('table')) {
    // A portal layout table may contain the entire card.
    if (table.querySelector('table') != null) continue;
    if (!RegExp(r'发车|开车时间|出发时间|起点|始发|时刻|方向')
        .hasMatch(table.text.replaceAll(RegExp(r'\s'), '')))
      continue;
    final grid = _shuttleGrid(table);
    _ShuttleColumns? columns;
    final headings = <String>[];
    final start = departures.length;
    for (final (r, row) in grid.indexed) {
      final cells = row.nonNulls.toSet();
      if (cells.isEmpty) continue;
      if (cells.length == 1) {
        final single = cells.first;
        if (single.row == r && single.text.isNotEmpty) {
          if (columns == null) {
            headings.add(single.text);
          } else {
            notes.add(single.text);
          }
        }
        continue;
      }
      final header = _shuttleColumns(row);
      if (header != null) {
        columns = header;
        continue;
      }
      if (columns == null) continue;
      final fields = columns;
      String value(int index) =>
          index < 0 || index >= row.length ? '' : row[index]?.text ?? '';
      final days = value(fields.days);
      final route = value(fields.route), note = value(fields.note);
      void record(int index, String from, String to) {
        final raw = value(index);
        final text = cells
            .map((e) => e.text)
            .where((v) => v.isNotEmpty)
            .join(' ');
        if (raw.isEmpty || RegExp(r'^[—–-]+$').hasMatch(raw)) {
          if (fields.campuses.isEmpty && text.isNotEmpty) notes.add(text);
          return;
        }
        if (RegExp(r'停运|取消|停驶|暂停|不发车|不运行|无班次').hasMatch(raw)) {
          notes.add(text);
          return;
        }
        if (from.isEmpty ||
            fields.campuses.isEmpty && to.isEmpty ||
            fields.days >= 0 && days.isEmpty) {
          campusFail('invalid_schedule', '校车班次缺少日期或方向。');
        }
        for (final slot in _shuttleTimes(raw)) {
          departures.add({
            'operatingDays': days,
            'origin': from,
            'destination': to,
            'departureTime': slot.time,
            'route': {
              slot.detail,
              route,
              note,
            }.where((v) => v.isNotEmpty).join(' · '),
          });
        }
      }

      if (fields.campuses.isNotEmpty) {
        for (final e in fields.campuses.entries) {
          record(e.key, e.value, '');
        }
      } else {
        var from = value(fields.origin), to = value(fields.destination);
        if (fields.direction >= 0 && (from.isEmpty || to.isEmpty)) {
          final stops = value(fields.direction)
              .split(RegExp(r'\s*(?:→|->|至|发往|—+)\s*'));
          if (stops.length == 2) {
            from = stops.first.trim();
            to = stops.last.trim();
          }
        }
        record(fields.time, from, to);
      }
    }
    if (departures.length == start) continue;
    final caption = table.querySelector('caption')?.text.trim();
    if (caption != null && caption.isNotEmpty) headings.add(caption);
    for (final heading in headings) {
      if (title == null) {
        title = heading;
      } else if (heading != title) {
        notes.add(heading);
      }
    }
    used.add(table);
  }
  if (departures.isEmpty) campusFail('invalid_schedule', '请到学校信息门户查看校车时刻表。');
  for (final table in used) {
    table.remove();
  }
  for (final node in doc.nodes) {
    notes.addAll(campusParagraphs(node));
  }
  return {
    'title': title ?? '校车时刻表',
    'departures': departures,
    'notes': notes.toList(),
  };
}
