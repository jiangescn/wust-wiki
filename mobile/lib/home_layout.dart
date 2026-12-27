import 'exam_schedule.dart';

import 'dart:convert';

// Routes, saved shortcuts and their colors must migrate together.
const toolRedirects = {
  '/services/electricity': '/services/campus-card',
  '/study/exams': '/tools/countdown',
};
String currentToolPath(String path) => toolRedirects[path] ?? path;

enum HomePanel {
  schedule('今日课表'),
  exams('考试'),
  study('学习'),
  life('生活');

  const HomePanel(this.title);
  final String title;
}

enum ClockFace {
  flower('花瓣原款'),
  cardinal('四向数字'),
  clover('四叶草'),
  calendar('日期窗'),
  square('方圆刻线'),
  digital('上下叠字'),
  capsule('横排胶囊'),
  progress('课程进度'),
  dial('简约表盘'),
  orbit('分钟圆环'),
  flip('翻页时钟'),
  hidden('隐藏时钟');

  const ClockFace(this.title);
  final String title;
}

/// A draft stays local to the editor until Done. Use stable IDs for storage:
/// new sections and tools appear automatically after an app update.
class HomeLayout {
  const HomeLayout({
    this.face,
    this.clockLeading = false,
    this.clockSize = 1,
    this.timeline = true,
    this.exams = const HomeExamFilter(),
    this.hiddenPanels = const {},
    this.hiddenTools = const {},
    this.columns = const {},
    this.panels = HomePanel.values,
    this.toolOrder = const [],
  });

  final ClockFace? face;
  final bool clockLeading, timeline;
  final double clockSize;
  final HomeExamFilter exams;
  final Set<HomePanel> hiddenPanels;
  final Set<String> hiddenTools;
  final Map<HomePanel, int> columns;
  final List<HomePanel> panels;
  final List<String> toolOrder;

  ClockFace clock({required bool classic}) =>
      face ?? (classic ? ClockFace.hidden : ClockFace.flower);

  factory HomeLayout.restore(Object? encoded, Object? pins) {
    Map<String, dynamic> data = const {};
    if (encoded is String) {
      try {
        final value = jsonDecode(encoded);
        if (value is Map<String, dynamic>) data = value;
      } on FormatException {
        // An unreadable layout should not affect pins or academic data.
      }
    }
    List<String> strings(Object? value) => value is List
        ? value.whereType<String>().where((s) => s.isNotEmpty).toSet().toList()
        : [];
    final byName = {for (final panel in HomePanel.values) panel.name: panel};
    final columns = data['columns'];
    final size = data['size'];
    return HomeLayout(
      face: ClockFace.values.where((f) => f.name == data['face']).firstOrNull,
      clockLeading: data['leading'] == true,
      clockSize: size is num && size.isFinite
          ? size.toDouble().clamp(.7, 1.35)
          : 1,
      timeline: data['timeline'] != false,
      exams: HomeExamFilter.restore(data['exams']),
      hiddenPanels: Set.unmodifiable({
        for (final id in strings(data['hidden']))
          if (byName[id] case final panel?) panel,
      }),
      hiddenTools: Set.unmodifiable(
        strings(data['hiddenTools']).map(currentToolPath),
      ),
      columns: Map.unmodifiable({
        if (columns is Map)
          for (final panel in [HomePanel.study, HomePanel.life])
            if (columns[panel.name] case final int count
                when count >= 1 && count <= 4)
              panel: count,
      }),
      panels: List.unmodifiable(<HomePanel>{
        for (final id in strings(data['panels']))
          if (byName[id] case final panel?) panel,
        ...HomePanel.values,
      }),
      // Import old pinned items first, once. They can now move freely.
      toolOrder: List.unmodifiable(<String>{
        ...strings(pins is String ? pins.split('\n') : null)
            .map(currentToolPath),
        ...strings(data['tools']).map(currentToolPath),
      }),
    );
  }

  Map<String, String> get preferences => {
    'pinnedHomeTools': '',
    'homeLayout': jsonEncode({
      if (face != null) 'face': face!.name,
      'leading': clockLeading,
      'size': clockSize,
      'timeline': timeline,
      'exams': exams.toJson(),
      'hidden': [for (final panel in hiddenPanels) panel.name],
      'hiddenTools': hiddenTools.toList(),
      'columns': {for (final e in columns.entries) e.key.name: e.value},
      'panels': [for (final panel in panels) panel.name],
      'tools': toolOrder,
    }),
  };

  HomeLayout copyWith({
    ClockFace? face,
    bool? clockLeading,
    double? clockSize,
    bool? timeline,
    HomeExamFilter? exams,
    Set<HomePanel>? hiddenPanels,
    Set<String>? hiddenTools,
    Map<HomePanel, int>? columns,
    List<HomePanel>? panels,
    List<String>? toolOrder,
  }) => HomeLayout(
    face: face ?? this.face,
    clockLeading: clockLeading ?? this.clockLeading,
    clockSize: clockSize ?? this.clockSize,
    timeline: timeline ?? this.timeline,
    exams: exams ?? this.exams,
    hiddenPanels: hiddenPanels == null
        ? this.hiddenPanels
        : Set.unmodifiable(hiddenPanels),
    hiddenTools: hiddenTools == null
        ? this.hiddenTools
        : Set.unmodifiable(hiddenTools),
    columns: columns == null ? this.columns : Map.unmodifiable(columns),
    panels: panels == null ? this.panels : List.unmodifiable(panels),
    toolOrder: toolOrder == null
        ? this.toolOrder
        : List.unmodifiable(toolOrder),
  );

  HomeLayout togglePanel(HomePanel panel) {
    final hidden = hiddenPanels.toSet();
    if (!hidden.remove(panel)) hidden.add(panel);
    return copyWith(hiddenPanels: hidden);
  }

  HomeLayout toggleTool(String path) {
    final hidden = hiddenTools.toSet();
    if (!hidden.remove(path)) hidden.add(path);
    return copyWith(hiddenTools: hidden);
  }

  HomeLayout withColumns(HomePanel panel, int? count) {
    final next = Map.of(columns);
    if (count == null) {
      next.remove(panel);
    } else {
      next[panel] = count;
    }
    return copyWith(columns: next);
  }

  HomeLayout movePanel(int from, int to) {
    final next = panels.toList();
    next.insert(to, next.removeAt(from));
    return copyWith(panels: next);
  }

  List<String> ordered(Iterable<String> paths) {
    final available = paths.toSet();
    return <String>{
      ...toolOrder.where(available.contains),
      ...available,
    }.toList();
  }

  HomeLayout moveTool(String from, String to, Iterable<String> group) {
    final paths = group.toSet();
    if (from == to || !paths.contains(from) || !paths.contains(to)) return this;
    final order = <String>{...toolOrder, ...paths}.toList();
    final index = order.indexOf(to);
    order.remove(from);
    order.insert(index, from);
    return copyWith(toolOrder: order);
  }
}
