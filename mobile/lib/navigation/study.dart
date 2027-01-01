import 'package:flutter/material.dart' show Icons;

import 'tool.dart';

const studyTools = <ToolDefinition>[
  ToolDefinition(
    (label: '绩点计算', path: '/tools/gpa', icon: Icons.calculate_outlined),
    shortLabel: '绩点',
    hue: 266,
  ),
  ToolDefinition((
    label: '成绩查询',
    path: '/study/grades',
    icon: Icons.bar_chart_outlined,
  ), shortLabel: '成绩'),
  ToolDefinition((
    label: '平均分',
    path: '/study/course-grade-stats',
    icon: Icons.query_stats_outlined,
  )),
  ToolDefinition(
    (label: '主修进度', path: '/study/credits', icon: Icons.fact_check_outlined),
    shortLabel: '进度',
    resource: 'credits',
    hue: 177,
  ),
  ToolDefinition(
    (label: '培养方案', path: '/study/status', icon: Icons.school_outlined),
    shortLabel: '方案',
    hue: 266,
  ),
  ToolDefinition(
    (label: '竞赛查询', path: '/tools/contests', icon: Icons.emoji_events_outlined),
    shortLabel: '竞赛',
    hue: 32,
  ),
  ToolDefinition((
    label: '上课时间',
    path: '/tools/times',
    icon: Icons.schedule_outlined,
  ), shortLabel: '作息'),
  ToolDefinition(
    (
      label: '第二课堂',
      path: '/services/second-class',
      icon: Icons.volunteer_activism_outlined,
    ),
    shortLabel: '二课',
    resource: 'second-class',
  ),
  ToolDefinition(
    (
      label: '图书馆',
      path: '/services/library',
      icon: Icons.local_library_outlined,
    ),
    resource: 'library',
    hue: 177,
  ),
];
