import 'package:flutter/material.dart';

import 'card_components.dart';

/// The two filters share the same school calendar and compact date header.
/// Transactions and reports still validate their own supported ranges.
Future<DateTimeRange?> pickCardDates(
  BuildContext context,
  DateTimeRange initial, {
  bool report = false,
}) => showDateRangePicker(
  context: context,
  firstDate: DateTime(2000),
  lastDate: DateTime.now(),
  initialDateRange: initial,
  helpText: report ? '统计日期' : '查询日期',
  saveText: report ? '查看' : '查询',
  confirmText: report ? '查看' : '查询',
  calendarDelegate: const CardCalendar(),
  builder: datePickerHeader,
);

/// Balance and meter widgets are reused when only the period or pagination
/// changes. An account, privacy or layout update builds a fresh parent.
class ReportSummary {
  ReportSummary(this.balance, this._buildMeter);
  final Widget? balance;
  final Widget Function({required bool wide})? _buildMeter;
  late final _wide = _buildMeter!(wide: true);
  late final _compact = _buildMeter!(wide: false);
  Widget Function({required bool wide})? get meter => _buildMeter == null
      ? null
      : ({required bool wide}) => wide ? _wide : _compact;
}
