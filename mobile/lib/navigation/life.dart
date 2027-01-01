import 'package:flutter/material.dart' show Icons;

import 'tool.dart';

const lifeTools = <ToolDefinition>[
  ToolDefinition((
    label: '一卡通',
    path: '/services/campus-card',
    icon: Icons.credit_card_rounded,
  ), hue: 177),
  ToolDefinition(
    (label: '查宿舍', path: '/tools/dorm', icon: Icons.apartment_outlined),
    shortLabel: '宿舍',
    hue: 177,
  ),
  ToolDefinition(
    (
      label: '洗衣机',
      path: '/services/laundry',
      icon: Icons.local_laundry_service_outlined,
    ),
    shortLabel: '洗衣',
    resource: 'laundry-shops',
    hue: 266,
  ),
  ToolDefinition(
    (
      label: '学校通知',
      path: '/services/notices',
      icon: Icons.notifications_outlined,
    ),
    shortLabel: '通知',
    resource: 'notices',
    hue: 32,
  ),
  ToolDefinition((
    label: '校车',
    path: '/services/shuttle',
    icon: Icons.directions_bus_outlined,
  ), resource: 'shuttle'),
];
