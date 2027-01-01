import 'color_values.dart' show readRgb;

enum CoursePalette {
  original('原版'),
  ocean('晴海', [
    0xbddcff,
    0xbcebe7,
    0xcdd8fc,
    0xace4f2,
    0xdadcfc,
    0xcfedda,
    0xabc9ec,
    0xbdd6df,
  ]),
  meadow('青苔', [
    0xbfdfbc,
    0xe5e9b4,
    0xaadcd4,
    0xd9e7cf,
    0xf5d9ab,
    0xb9daca,
    0xe8e4cf,
    0xc6d9e8,
  ]),
  peach('杏桃', [
    0xffd1c6,
    0xffe0ac,
    0xf7cbdf,
    0xe0d4fa,
    0xeecab9,
    0xffe7bf,
    0xf7c7ba,
    0xedcadd,
  ]),
  dusk('暮色', [
    0xd8ceff,
    0xeccff5,
    0xbdcef7,
    0xf6d2de,
    0xd4e2f7,
    0xcbcaed,
    0xe9dcf1,
    0xc7d8ff,
  ]),
  theme('主题色'),
  custom('自定义');

  const CoursePalette(this.label, [this.swatches = const []]);
  final String label;
  final List<int> swatches;
}

enum CourseInk {
  original('默认'),
  mono('黑白'),
  color('彩色'),
  tonal('跟随底色');

  const CourseInk(this.label);
  final String label;
}

enum CourseWrap {
  balanced('均衡换行'),
  separate('逐项分行'),
  compact('单行省略');

  const CourseWrap(this.label);
  final String label;
}

/// Only presentation data is stored here. Course aliases can contain hard
/// line breaks and are never used as imported course IDs or time records.
class CoursePreferences {
  const CoursePreferences({
    this.palette = CoursePalette.original,
    this.swatches = const [],
    this.ink = CourseInk.original,
    this.color = 0x2251bc,
    this.wrap = CourseWrap.balanced,
    this.showName = true,
    this.sections = false,
    this.otherWeeks = true,
    this.aliases = const {},
  });

  final CoursePalette palette;
  final List<int> swatches;
  final CourseInk ink;
  final int color;
  final CourseWrap wrap;
  final bool showName, sections, otherWeeks;
  final Map<String, String> aliases;
  static const count = 8;

  CoursePreferences copyWith({
    CoursePalette? palette,
    List<int>? swatches,
    CourseInk? ink,
    int? color,
    CourseWrap? wrap,
    bool? showName,
    bool? sections,
    bool? otherWeeks,
    Map<String, String>? aliases,
  }) => CoursePreferences(
    palette: palette ?? this.palette,
    swatches: swatches == null ? this.swatches : List.unmodifiable(swatches),
    ink: ink ?? this.ink,
    color: color ?? this.color,
    wrap: wrap ?? this.wrap,
    showName: showName ?? this.showName,
    sections: sections ?? this.sections,
    otherWeeks: otherWeeks ?? this.otherWeeks,
    aliases: aliases == null ? this.aliases : Map.unmodifiable(aliases),
  );

  CoursePreferences named(String name, String label) {
    final next = Map.of(aliases);
    final text = label.trim();
    if (text.isEmpty || text == name) {
      next.remove(name);
    } else {
      next[name] = text;
    }
    return copyWith(aliases: next);
  }

  Map<String, Object> toJson() => {
    'palette': palette.name,
    if (swatches.isNotEmpty) 'swatches': swatches,
    'ink': ink.name,
    'color': color,
    'wrap': wrap.name,
    'name': showName,
    'sections': sections,
    'otherWeeks': otherWeeks,
    if (aliases.isNotEmpty) 'aliases': aliases,
  };

  factory CoursePreferences.restore(Object? value) {
    if (value is! Map) return const CoursePreferences();
    T read<T extends Enum>(String key, List<T> values) =>
        values.where((v) => v.name == value[key]).firstOrNull ?? values.first;
    final entries = value['swatches'], labels = value['aliases'];
    final valid =
        entries is List &&
        entries.length == count &&
        entries.every((v) => readRgb(v) != null);
    final palette = read('palette', CoursePalette.values);
    return CoursePreferences(
      palette: palette == CoursePalette.custom && !valid
          ? CoursePalette.original
          : palette,
      swatches: valid ? List<int>.unmodifiable(entries) : const [],
      ink: read('ink', CourseInk.values),
      color: readRgb(value['color']) ?? 0x2251bc,
      wrap: read('wrap', CourseWrap.values),
      showName: value['name'] != false,
      sections: value['sections'] == true,
      otherWeeks: value['otherWeeks'] != false,
      aliases: Map.unmodifiable({
        if (labels is Map)
          for (final entry in labels.entries)
            if (entry.key is String &&
                entry.value is String &&
                (entry.value as String).trim().isNotEmpty)
              entry.key as String: (entry.value as String).trim(),
      }),
    );
  }
}
