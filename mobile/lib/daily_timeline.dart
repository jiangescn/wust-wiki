import 'dart:math' as math;

import 'wiki_style.dart';

import 'package:flutter/material.dart';

int? clockMinutes(String? value) {
  if (value == null) return null;
  final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(value.trim());
  if (m == null) return null;
  final hour = int.parse(m[1]!), minute = int.parse(m[2]!);
  if (hour > 23 || minute > 59) return null;
  return hour * 60 + minute;
}

String clockLabel(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

typedef DailySegment = ({int start, int end, Color color});

bool periodInProgress(int? start, int? end, int now) =>
    start != null && end != null && start <= now && now < end;

// Decide once for the whole day, before the collapsed list hides any rows.
({int? nextStart, bool inClass}) dailyTiming(
  List<DailySegment> segments,
  int now,
) {
  int? nextStart;
  var inClass = false;
  for (final slot in segments) {
    if (slot.start >= slot.end) continue;
    if (periodInProgress(slot.start, slot.end, now)) inClass = true;
    if (slot.start > now && (nextStart == null || slot.start < nextStart)) {
      nextStart = slot.start;
    }
  }
  return (nextStart: nextStart, inClass: inClass);
}

class DailyTimeline extends StatelessWidget {
  const DailyTimeline({required this.segments, required this.now, super.key});

  final List<DailySegment> segments;
  final int? now;

  @override
  Widget build(BuildContext context) {
    if (segments.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final first = segments.map((segment) => segment.start).reduce(math.min);
    final last = segments.map((segment) => segment.end).reduce(math.max);
    final start = (first - 15).clamp(0, 1440) ~/ 60 * 60;
    final end = ((last + 15 + 59) ~/ 60 * 60).clamp(start + 60, 1440);
    final classic = WikiStyle.classic(context);
    final track = classic
        ? colors.outlineVariant
        : colors.surfaceContainerHighest;
    final now = this.now;
    final current = now != null && now >= start && now <= end;
    final text = theme.textTheme.labelSmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    return Padding(
      padding: classic
          ? const EdgeInsets.only(bottom: 12, top: 4)
          : const EdgeInsets.fromLTRB(10, 0, 10, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (classic && current)
            Text(
              '现在 ${clockLabel(now)}',
              style: text?.copyWith(color: colors.onPrimaryContainer),
            ),
          Semantics(
            label: '课程时间轴，${clockLabel(start)}至${clockLabel(end)}',
            child: LayoutBuilder(
              builder: (context, bounds) {
                double x(int minute) =>
                    (minute - start) / (end - start) * bounds.maxWidth;
                return SizedBox(
                  height: 29,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 13,
                        height: classic ? 3 : 5,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: track,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      for (final segment in segments)
                        Positioned(
                          left: x(segment.start),
                          width: x(segment.end) - x(segment.start),
                          top: 10,
                          height: classic ? 9 : 11,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: now != null && segment.end <= now
                                  ? segment.color.withValues(alpha: .54)
                                  : segment.color,
                              borderRadius: BorderRadius.circular(
                                classic ? 4 : 8,
                              ),
                            ),
                          ),
                        ),
                      if (current)
                        Positioned(
                          left: x(now)
                              .clamp(0, math.max(0, bounds.maxWidth - 2))
                              .toDouble(),
                          top: 3,
                          height: 23,
                          width: 2,
                          child: ColoredBox(color: colors.onSurface),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(clockLabel(start), style: text),
              if (MediaQuery.textScalerOf(context).scale(12) <= 19)
                if (current && !classic)
                  Text(
                    '现在 ${clockLabel(now)}',
                    style: text?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                else if (end - start >= 180)
                  Text(clockLabel((start + end) ~/ 2), style: text),
              Text(clockLabel(end), style: text),
            ],
          ),
        ],
      ),
    );
  }
}
