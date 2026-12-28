import 'dart:convert';

typedef RecordData = Map<String, dynamic>;
int? termOrder(String value) {
  final m = RegExp(
    r'^(\d{4})\s*[-–—/]\s*\d{4}\s*(?:学年)?\s*[-–—/ ]\s*(?:第)?([123一二三])(?:学期)?$',
  ).firstMatch(value.trim());
  if (m == null) return null;
  return int.parse(m[1]!) * 10 +
      ({'一': 1, '二': 2, '三': 3}[m[2]] ?? int.parse(m[2]!));
}

String gradeAttemptTerm(RecordData row) {
  final makeup = (row['makeupTerm'] ?? '').toString().trim();
  final useMakeup = makeup.isNotEmpty && !RegExp(r'^[-—–/]+$').hasMatch(makeup);
  return useMakeup ? makeup : (row['term'] ?? '').toString().trim();
}

int? latestAttempt(List<RecordData> rows) {
  if (rows.length == 1) return 0;
  final terms = <int>[];
  for (final r in rows) {
    final t = termOrder(gradeAttemptTerm(r));
    if (t == null) return null;
    terms.add(t);
  }
  final latest = terms.reduce((a, b) => a > b ? a : b);
  final candidates = [
    for (int i = 0; i < terms.length; i++)
      if (terms[i] == latest) i,
  ];
  final repeats = candidates
      .where((i) => RegExp('重修|补考|补修').hasMatch(rows[i]['attempt'] ?? ''))
      .toList();
  final pool = repeats.isEmpty ? candidates : repeats;
  return pool.every((i) => jsonEncode(rows[i]) == jsonEncode(rows[pool.first]))
      ? pool.first
      : null;
}

/// Keep the interactive calculator and the read-only charts on the same rules.
Map<String, List<RecordData>> gradeGroups(List<RecordData> courses) {
  final groups = <String, List<RecordData>>{};
  for (final (i, row) in courses.indexed) {
    final code = (row['code'] ?? '').toString().trim();
    (groups[code.isEmpty ? 'row-$i' : 'code-$code'] ??= []).add(row);
  }
  return groups;
}

double? _number(Object? raw) {
  final value = double.tryParse(raw?.toString() ?? '');
  return value != null && value.isFinite && value >= 0 ? value : null;
}

typedef GradeAverage = ({double? value, double credits, int count});

GradeAverage gradeAverage(Iterable<RecordData> rows, {bool score = false}) {
  double sum = 0, credits = 0;
  var count = 0;
  for (final row in rows) {
    final credit = _number(row['credit']);
    final value = _number(row[score ? 'score' : 'point']);
    if (credit == null ||
        credit == 0 ||
        value == null ||
        (score && value > 100)) {
      continue;
    }
    sum += credit * value;
    credits += credit;
    count++;
  }
  return (
    value: count == 0 ? null : sum / credits,
    credits: credits,
    count: count,
  );
}

class GradePeriod {
  GradePeriod(this.year, this.semester, this.courses)
    : average = gradeAverage(courses);

  final int year;
  final int? semester;
  final List<RecordData> courses;
  final GradeAverage average;

  String get title =>
      '$year–${year + 1} 学年${semester == null ? '' : ' · 第 $semester 学期'}';
  String label(int firstYear) {
    final index = year - firstYear;
    const years = ['大一', '大二', '大三', '大四', '大五', '大六'];
    final prefix = index >= 0 && index < years.length ? years[index] : '$year';
    return prefix +
        switch (semester) {
          1 => '上',
          2 => '下',
          3 => '·3',
          _ => '',
        };
  }
}

/// A snapshot of all terms. Group means are recomputed from course credits,
/// never by averaging the already rounded semester values.
class GradeStatistics {
  GradeStatistics(List<RecordData> courses) {
    final terms = <int, List<RecordData>>{}, years = <int, List<RecordData>>{};
    final points = <double, List<RecordData>>{};
    final chosen = <RecordData>[];
    int? earliest;
    void remember(int? term) {
      if (term == null) return;
      final year = term ~/ 10;
      if (earliest == null || year < earliest!) earliest = year;
    }

    for (final attempts in gradeGroups(courses).values) {
      for (final attempt in attempts) {
        remember(termOrder((attempt['term'] ?? '').toString()));
      }
      final index = latestAttempt(attempts);
      if (index == null) {
        ambiguous++;
        continue;
      }
      final row = attempts[index];
      chosen.add(row);
      final point = _number(row['point']);
      if (point == null || (_number(row['credit']) ?? 0) == 0) continue;
      (points[point] ??= []).add(row);
      final term = termOrder(gradeAttemptTerm(row));
      if (term == null) {
        unknownTerm++;
        continue;
      }
      remember(term);
      (terms[term] ??= []).add(row);
      (years[term ~/ 10] ??= []).add(row);
    }
    firstYear = earliest;
    gpa = gradeAverage(chosen);
    score = gradeAverage(chosen, score: true);
    byPoint = [
      for (final point in points.keys.toList()..sort((a, b) => b.compareTo(a)))
        (point: point, courses: points[point]!),
    ];
    semesters = [
      for (final term in terms.keys.toList()..sort())
        GradePeriod(term ~/ 10, term % 10, terms[term]!),
    ];
    schoolYears = [
      for (final year in years.keys.toList()..sort())
        GradePeriod(year, null, years[year]!),
    ];
  }

  late final GradeAverage gpa, score;
  late final int? firstYear;
  late final List<({double point, List<RecordData> courses})> byPoint;
  late final List<GradePeriod> semesters, schoolYears;
  int ambiguous = 0, unknownTerm = 0;
}
