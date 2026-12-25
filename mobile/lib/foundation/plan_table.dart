/// A view of either the Word export's expanded grids or the older dataList
/// records. The original document and its server controls stay untouched.
class PlanTable {
  PlanTable(this.columns, this.rows);

  final List<String> columns;
  final List<List<String>> rows;

  late final int name = columns.indexOf('课程名称');
  late final int code = columns.indexOf('课程编号');
  late final int term = columns.indexOf('开设学期');
  late final bool isCourses =
      name >= 0 && code >= 0 && term >= 0 && columns.contains('学分');

  static final _spaces = RegExp(r'[\s\u00a0\u3000]');
  static final _terms = RegExp(r'[,，、;；\s]+');
  static String compact(String value) => value.replaceAll(_spaces, '');
  // Keep positional labels such as "第 7 列" and disambiguated names like
  // "备注 2" when projecting records back into a table.
  static String fieldName(String value) {
    final key = compact(value);
    return courseFields.contains(key) || key == '培养方案' ? key : value.trim();
  }

  static const courseFields = ['课程名称', '课程编号', '学分', '开设学期'];
  static bool _header(List<String> row) {
    final tokens = row.map(compact).toSet();
    return courseFields.every(tokens.contains);
  }

  /// Word uses rowspan for fixed labels and colspan for 学时分类. Consume
  /// both header rows and take the most specific label for each column.
  static PlanTable parse(List<List<String>> grid) {
    final at = grid.indexWhere(_header);
    if (at < 0) {
      final width = grid.fold<int>(0, (m, r) => r.length > m ? r.length : m);
      return PlanTable([for (var i = 0; i < width; i++) '第 ${i + 1} 列'], grid);
    }
    final head = grid[at].map(compact).toList();
    var last = at;
    while (last + 1 < grid.length && _header(grid[last + 1])) {
      last++;
      final next = grid[last];
      for (var i = 0; i < head.length && i < next.length; i++) {
        final label = compact(next[i]);
        if (label.isNotEmpty) head[i] = label;
      }
    }
    final width = grid.fold<int>(
      head.length,
      (m, r) => r.length > m ? r.length : m,
    );
    while (head.length < width) {
      head.add('');
    }
    final names = <String, int>{};
    for (var i = 0; i < head.length; i++) {
      final key = head[i].isEmpty ? '第 ${i + 1} 列' : head[i];
      final n = names[key] = (names[key] ?? 0) + 1;
      head[i] = n > 1 ? '$key $n' : key;
    }
    final rows = <List<String>>[];
    for (final r in grid.skip(last + 1)) {
      if (r.every((v) => v.isEmpty) || _header(r)) continue;
      rows.add(
        List.generate(width, (i) => i < r.length ? r[i] : '', growable: false),
      );
    }
    return PlanTable(head, rows);
  }

  /// Put the most consulted fields first. Keep all other source columns,
  /// including per-category teaching hours, in their original order.
  late final List<int> order = <int>{
    if (isCourses)
      for (final key in const [
        '课程名称',
        '学分',
        '开设学期',
        '完成情况',
        '课程属性',
        '总学时',
        '课程编号',
      ])
        if (columns.contains(key)) columns.indexOf(key),
    for (var i = 0; i < columns.length; i++) i,
  }.toList();

  String value(List<String> row, int index) =>
      index >= 0 && index < row.length ? row[index] : '';

  static const _totals = {'小计', '合计', '总计', '总学分', '总学时'};

  bool summary(List<String> row) =>
      isCourses && _totals.contains(compact(value(row, name)));

  /// The Word grid expands merged total labels into every spanned cell.
  /// Preserve the original record, but only show the label in the frozen cell.
  String cell(List<String> row, int column) {
    final text = value(row, column);
    if (summary(row)) {
      return column != name && compact(text) == compact(value(row, name))
          ? ''
          : text;
    }
    if (column == term) {
      final all = termsOf(row).toList();
      if (all.length >= 3 &&
          all.every((t) => RegExp(r'^[1-9]\d?$').hasMatch(t))) {
        final sorted = all.map(int.parse).toSet().toList()..sort();
        if (sorted.length == all.length &&
            sorted.last - sorted.first + 1 == sorted.length) {
          return '${sorted.first}–${sorted.last}';
        }
      }
    }
    return text;
  }

  Iterable<String> termsOf(List<String> row) => summary(row)
      ? const <String>[]
      : value(row, term).split(_terms).where((s) => s.isNotEmpty);

  List<String> get terms {
    final terms = rows.expand(termsOf).toSet().toList();
    terms.sort((a, b) {
      final x = int.tryParse(a), y = int.tryParse(b);
      return x != null && y != null ? x.compareTo(y) : a.compareTo(b);
    });
    return terms;
  }

  List<List<String>> filter(String query, String? semester) {
    final match = compact(query).toLowerCase();
    if (match.isEmpty && semester == null) return rows;
    return rows
        .where(
          (r) =>
              !summary(r) &&
              (semester == null || termsOf(r).contains(semester)) &&
              (match.isEmpty ||
                  compact(value(r, name)).toLowerCase().contains(match) ||
                  compact(value(r, code)).toLowerCase().contains(match)),
        )
        .toList();
  }
}
