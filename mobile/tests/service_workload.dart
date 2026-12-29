// Run with dart run tests/service_workload.dart. No accounts, HTTP or disk fixtures.
import 'dart:io';

import 'package:wust_wiki/school_service_result.dart';

final _sample = {
  'html': List.generate(40, (i) => '<h3>第$i节</h3><p>校园通知示例 $i</p>').join(),
  'rows': List.generate(
    16,
    (i) => {'title': '通知 $i', 'html': '<div>示例<p>第 $i 条</p></div>'},
  ),
};

({int micros, int characters}) measure({required bool reuse}) {
  final watch = Stopwatch()..start();
  final result = ServiceResult(_sample, '通知');
  var characters = 0;
  for (var step = 0; step < 24; step++) {
    final view = reuse ? result : ServiceResult(_sample, '通知');
    characters += view.body.length;
    for (final row in view.rows) {
      characters += view.rowBody(row).length;
    }
  }
  return (micros: watch.elapsedMicroseconds, characters: characters);
}

void main() {
  final fresh = <int>[], reused = <int>[];
  for (var i = 0; i < 11; i++) {
    final a = measure(reuse: i.isEven);
    final b = measure(reuse: !i.isEven);
    if (a.characters == 0 || a.characters != b.characters) {
      throw StateError('The two workloads returned different text.');
    }
    if (i < 2) continue; // Warm up both paths first.
    fresh.add(i.isEven ? b.micros : a.micros);
    reused.add(i.isEven ? a.micros : b.micros);
  }
  fresh.sort();
  reused.sort();
  print(
    'SERVICE workload=24 samples=9 fresh-median-us=${fresh[4]} '
    'cached-median-us=${reused[4]} runtime=${Platform.version.split(' ').first}',
  );
}
