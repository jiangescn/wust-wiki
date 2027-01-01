import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../responsive_layout.dart';
import '../wiki_style.dart';
import 'week_labels.dart';

class WeekDateHeader extends StatelessWidget {
  final double axis;
  final DateTime? start;
  final DateTime today;
  final ValueChanged<int> openDay;
  const WeekDateHeader({
    required this.openDay,
    required this.axis,
    required this.start,
    required this.today,
  });
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        children: [
          SizedBox(
            width: axis,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ArchiveText(
                  start != null ? '${start!.month}月' : '节次',
                  maxLines: 1,
                  style: TextStyle(
                    color: c.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ),
          for (int d = 0; d < 7; d++)
            Expanded(
              child: Builder(
                builder: (_) {
                  final date = start?.add(Duration(days: d)),
                      active = date == today;
                  final col = active ? c.onPrimary : c.onSurface;
                  return Tooltip(
                    message: '查看${weekDayLabels[d]}全天课程',
                    child: InkWell(
                      onTap: () => openDay(d + 1),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        margin: const EdgeInsets.symmetric(
                          horizontal: 1,
                          vertical: 2,
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: 6,
                          horizontal: 1,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? c.primary
                              : WikiStyle.classic(context)
                              ? null
                              : c.surfaceContainer,
                          borderRadius: BorderRadius.circular(
                            WikiStyle.classic(context)
                                ? 10
                                : active
                                ? 28
                                : 14,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: ArchiveText(
                                weekDayLabels[d],
                                style: TextStyle(
                                  color: col,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            if (date != null)
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: ArchiveText(
                                  '${date.month}/${date.day}',
                                  style: TextStyle(
                                    color: active ? col : c.onSurfaceVariant,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class WeekTimeRange extends StatelessWidget {
  final int first, end;
  final List times;
  const WeekTimeRange({
    required this.first,
    required this.end,
    required this.times,
  });
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    Widget label(String value) => FittedBox(
      fit: BoxFit.scaleDown,
      child: ArchiveText(
        value,
        maxLines: 1,
        style: TextStyle(
          color: c.onSurfaceVariant,
          fontSize: WikiPageWidth.wide(context) ? 13 : 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    return Semantics(
      label: '第 ${first + 1} 至 ${end + 1} 节',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            label(first < times.length ? times[first][0] : '第${first + 1}节'),
            Container(
              width: 1,
              height: 10,
              color: c.outlineVariant,
              margin: const EdgeInsets.symmetric(vertical: 3),
            ),
            label(end < times.length ? times[end][1] : '第${end + 1}节'),
          ],
        ),
      ),
    );
  }
}
