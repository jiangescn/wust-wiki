// Dart VM responsiveness probe using only generated document data.
import 'dart:async';

import '../lib/foundation/academic_queries.dart';
import '../test/foundation/academic_queries_checks.dart';
import '../test/foundation/academic_fixtures.dart';

Future<void> main() async {
  final paragraphs = List.generate(
    340,
    (i) =>
        '<p style="font-family:Calibri">合成段落 $i ${'测试长篇方案中的普通段落与教学目标。' * 8}</p>',
  ).join();
  final source =
      '<html><body>$academicMixedPlanFixture$paragraphs</body></html>';
  if (source.length < 32000)
    throw StateError('document must cover the worker path');
  Future<void> run() async {
    final fake = AcademicFakeTransport([AcademicReply(source)]);
    try {
      final data = await AcademicQueries(fake).query('training-plan');
      expect(
        (data['blocks'] as List).length > 340 && fake.sent == 1,
        'whole document',
      );
    } finally {
      fake.close();
    }
  }

  await run();
  final costs = <int>[], gaps = <int>[];
  final sw = Stopwatch()..start();
  for (var i = 0; i < 7; i++) {
    var previous = sw.elapsedMicroseconds, longest = 0;
    void sample() {
      final now = sw.elapsedMicroseconds;
      if (now - previous > longest) longest = now - previous;
      previous = now;
    }

    final watch = Timer.periodic(
      const Duration(milliseconds: 1),
      (_) => sample(),
    );
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final start = sw.elapsedMicroseconds;
    await run();
    costs.add(sw.elapsedMicroseconds - start);
    sample();
    watch.cancel();
    gaps.add(longest);
  }
  costs.sort();
  gaps.sort();
  print(
    'PLAN_PARSE chars=${source.length} n=${gaps.length} vm-gap-us=$gaps total-us=$costs',
  );
}
