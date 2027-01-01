import 'package:flutter/material.dart';

import 'academic/campus_source.dart';
import 'academic/lesson_source.dart';
import 'foundation_service_page.dart';
import 'timetable/week_view.dart';
import 'wiki_style.dart';

export 'timetable/course_details.dart' show showCourseDetails;

/// Preserve the standalone timetable entry, including the school export when
/// the caller provides a store with school queries. The view only sees a builder.
class WeekPage extends StatelessWidget {
  final WeekSource store;
  final int todayRequest;
  final Future<void> Function(WikiDesign)? onDesign;
  final WidgetBuilder? exportPage;
  const WeekPage(
    this.store, {
    this.todayRequest = 0,
    this.onDesign,
    this.exportPage,
    super.key,
  });

  WidgetBuilder? get _schoolExport => switch (store) {
    final CampusServiceSource source => (_) => FoundationServicePage(
      store: source,
      resource: 'raw-schedule',
      title: '导出原始课表',
    ),
    _ => null,
  };

  @override
  Widget build(BuildContext context) => TimetableView(
    store,
    todayRequest: todayRequest,
    onDesign: onDesign,
    exportPage: exportPage ?? _schoolExport,
  );
}
