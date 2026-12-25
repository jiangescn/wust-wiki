List<int>? rangeList(String text, int limit) {
  if (!RegExp(r'^\d+(?:-\d+)?(?:,\d+(?:-\d+)?)*$').hasMatch(text)) return null;
  final values = <int>{};
  for (final g in text.split(',')) {
    final pair = g.split('-').map(int.tryParse).toList();
    final start = pair.first, end = pair.last;
    if (start == null || end == null || start < 1 || end < start || end > limit)
      return null;
    for (int i = start; i <= end; i++) {
      values.add(i);
    }
  }
  return values.toList()..sort();
}

/// The timetable parser and both local and web-backed snapshots share this rule.
List<int>? scheduleWeeks(String s, {int limit = 60}) {
  if (s.isEmpty || s.length > 300) return null;
  s = s
      .replaceAll(RegExp(r'[\s()（）周]'), '')
      .replaceAll(RegExp('[，、]'), ',')
      .replaceAll(RegExp('[–—~～至]'), '-');
  List<int>? group(String part) {
    final last = part.endsWith('单')
        ? 1
        : part.endsWith('双')
        ? 0
        : null;
    final parsed = rangeList(
      last == null ? part : part.substring(0, part.length - 1),
      limit,
    );
    return parsed?.where((week) => last == null || week % 2 == last).toList();
  }

  // A single trailing qualifier applies to a comma-separated set, as in
  // the Wiki parser. Interior qualifiers mark individual week ranges.
  if (!RegExp(r'[单双],').hasMatch(s)) return group(s);
  final result = <int>{};
  for (final part in s.split(',')) {
    final parsed = group(part);
    if (parsed == null) return null;
    result.addAll(parsed);
  }
  return result.toList()..sort();
}
