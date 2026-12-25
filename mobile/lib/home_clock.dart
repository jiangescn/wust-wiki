import 'wiki_style.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'daily_timeline.dart';
import 'expressive.dart';
import 'home_layout.dart';

/// The clock and timeline use the same continuous class periods. A scheduled
/// break between two non-contiguous blocks never counts as class time.
({double fraction, String label}) lessonProgress(
  List<DailySegment> periods,
  int minute,
) {
  DailySegment? current;
  int? next;
  for (final p in periods) {
    if (p.end <= p.start) continue;
    if (minute >= p.start &&
        minute < p.end &&
        (current == null || p.end < current.end)) {
      current = p;
    }
    if (p.start > minute && (next == null || p.start < next)) next = p.start;
  }
  if (current != null) {
    return (
      fraction: (minute - current.start) / (current.end - current.start),
      label: '余 ${current.end - minute} 分',
    );
  }
  if (next != null) return (fraction: 0.0, label: '距上课 ${next - minute} 分');
  return (
    fraction: periods.isEmpty ? 0.0 : 1.0,
    label: periods.isEmpty ? '暂无时段' : '今日已结束',
  );
}

class HomeClock extends StatelessWidget {
  const HomeClock(
    this.face,
    this.time, {
    required this.side,
    this.segments = const [],
    this.dialColor,
    super.key,
  });
  final ClockFace face;
  final DateTime time;
  final double side;
  final List<DailySegment> segments;
  final Color? dialColor;

  @override
  Widget build(BuildContext context) {
    if (face == ClockFace.hidden) return const SizedBox.shrink();
    final c = Theme.of(context).colorScheme;
    final custom = context.design.style(ColorZone.clock).accent;
    final accent = dialColor ?? (custom == null ? c.primary : opaque(custom));
    final dark =
        ThemeData.estimateBrightnessForColor(accent) == Brightness.dark;
    final ink = readableInk(
      accent,
      dark ? Colors.white : const Color(0xff101b32),
    );
    final second = readableInk(
      accent,
      dark ? const Color(0xffffdfca) : const Color(0xff76350a),
    );
    final minute = time.hour * 60 + time.minute;
    final label = clockLabel(minute);
    final hh = label.substring(0, 2), mm = label.substring(3);
    final progress = lessonProgress(segments, minute);
    final isClass = face == ClockFace.progress;
    Widget text(
      String value,
      double fraction,
      Color color, {
      double width = .92,
    }) => SizedBox(
      height: side * fraction,
      width: side * width,
      child: FittedBox(
        fit: BoxFit.contain,
        child: Text(
          value,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: 64,
            height: 1,
            fontWeight: FontWeight.w900,
            color: color,
            letterSpacing: -1.5,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
    Widget pill(Widget child, double width, double height) => Center(
      child: Container(
        width: side * width,
        height: side * height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: accent,
          borderRadius: BorderRadius.circular(side * .31),
        ),
        child: child,
      ),
    );
    Widget leaf(String value, Color paper, Color foreground) => Expanded(
      child: Container(
        height: side * .64,
        decoration: BoxDecoration(
          color: paper,
          borderRadius: BorderRadius.circular(side * .09),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            text(value, .35, foreground, width: .425),
            ColoredBox(
              color: paper.withValues(alpha: .70),
              child: SizedBox(
                height: math.max(1, side * .014),
                width: double.infinity,
              ),
            ),
          ],
        ),
      ),
    );
    return Semantics(
      label: '北京时间 $label${isClass ? '，${progress.label}' : ''}',
      excludeSemantics: true,
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: side,
          child: switch (face) {
            ClockFace.digital => pill(
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  text(hh, .39, ink, width: .48),
                  text(mm, .39, second, width: .48),
                ],
              ),
              .72,
              1,
            ),
            ClockFace.capsule => pill(text(label, .31, ink, width: .8), 1, .55),
            ClockFace.progress || ClockFace.orbit => CustomPaint(
              painter: _ProgressDial(
                accent,
                second,
                isClass ? progress.fraction : time.minute / 60,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  text(label, .26, ink, width: .68),
                  if (isClass) ...[
                    SizedBox(height: side * .045),
                    text(progress.label, .13, ink, width: .6),
                  ],
                ],
              ),
            ),
            ClockFace.flip => Row(
              children: [
                leaf(hh, accent, ink),
                SizedBox(width: side * .035),
                leaf(mm, c.tertiary, c.onTertiary),
              ],
            ),
            ClockFace.hidden => const SizedBox.shrink(),
            _ => CustomPaint(
              painter: _CampusClock(
                time.hour,
                time.minute,
                time.day,
                c,
                face,
                accent,
                ink,
                second,
              ),
            ),
          },
        ),
      ),
    );
  }
}

class _ProgressDial extends CustomPainter {
  const _ProgressDial(this.face, this.accent, this.progress);
  final Color face, accent;
  final double progress;
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final center = size.center(Offset.zero);
    final ring = Rect.fromCircle(center: center, radius: r * .85);
    final pen = Paint()..color = face;
    canvas.drawCircle(center, r, pen);
    pen
      ..style = PaintingStyle.stroke
      ..strokeWidth = .102 * r
      ..strokeCap = StrokeCap.round
      ..color = accent.withValues(alpha: .24);
    canvas.drawOval(ring, pen);
    const top = -math.pi * .5;
    final sweep = 2 * math.pi * progress;
    if (sweep > 0) canvas.drawArc(ring, top, sweep, false, pen..color = accent);
    final dot = center + Offset.fromDirection(top + sweep, r * .85);
    canvas.drawCircle(
      dot,
      .103 * r,
      pen
        ..style = PaintingStyle.fill
        ..color = face,
    );
    canvas.drawCircle(dot, .071 * r, pen..color = accent);
  }

  @override
  bool shouldRepaint(_ProgressDial old) =>
      face != old.face || accent != old.accent || progress != old.progress;
}

class _CampusClock extends CustomPainter {
  const _CampusClock(
    this.hour,
    this.minute,
    this.day,
    this.colors,
    this.face,
    this.accent,
    this.ink,
    this.second,
  );
  final int hour, minute, day;
  final ColorScheme colors;
  final ClockFace face;
  final Color accent, ink, second;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final center = size.center(Offset.zero);
    final dial = face == ClockFace.dial;
    final faceColor = dial ? colors.surfaceContainerLowest : accent;
    final foreground = dial ? colors.onSurface : ink;
    final minuteHand = dial ? readableInk(faceColor, accent) : second;
    final pen = Paint()
      ..color = faceColor
      ..strokeCap = StrokeCap.round;
    Offset hand(double turns, double length) =>
        center + Offset.fromDirection(math.pi * (turns * 2 - .5), length * r);
    void number(String text, Offset at, double em, Color color) {
      final painter = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: 'Roboto',
            fontSize: em * r,
            height: 1,
            fontWeight: FontWeight.w900,
            color: color,
          ),
        ),
      )..layout();
      painter.paint(canvas, at - painter.size.center(Offset.zero));
      painter.dispose();
    }

    switch (face) {
      case ClockFace.flower:
        ExpressiveShape(accent, lobes: 12, depth: .05).paint(canvas, size);
      case ClockFace.clover:
        for (final dx in [-1, 1]) {
          for (final dy in [-1, 1]) {
            canvas.drawCircle(
              center + Offset(dx * .43 * r, dy * .43 * r),
              r * .57,
              pen,
            );
          }
        }
        canvas.drawCircle(center, r * .58, pen);
      case ClockFace.square:
        canvas.drawRRect(
          RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(.54 * r)),
          pen,
        );
      default:
        canvas.drawCircle(center, r, pen);
    }
    for (int i = 0; i < (dial ? 60 : 12); i++) {
      final major = i % (dial ? 5 : 3) == 0;
      final t = i / (dial ? 60 : 12);
      final color = foreground.withValues(alpha: major ? 1 : .58);
      pen.color = color;
      if (dial || face == ClockFace.square || face == ClockFace.calendar) {
        if (face == ClockFace.calendar && i == 3) {
          final at = hand(.25, .72);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: at, width: r * .365, height: r * .32),
              Radius.circular(.085 * r),
            ),
            pen..color = colors.secondaryContainer,
          );
          number('$day', at, .225, colors.onSecondaryContainer);
          continue;
        }
        final outer = face == ClockFace.square && !major ? .995 : .89;
        final len = (dial && !major
            ? .064
            : major
            ? .15
            : .084);
        canvas.drawLine(
          hand(t, outer - len),
          hand(t, outer),
          pen..strokeWidth = (dial ? (major ? .043 : .018) : .052) * r,
        );
      } else if (face == ClockFace.cardinal && major) {
        number(i == 0 ? '12' : '$i', hand(t, .765), .325, foreground);
      } else {
        canvas.drawCircle(
          hand(t, face == ClockFace.clover ? .70 : .78),
          (major ? .046 : .024) * r,
          pen,
        );
      }
    }
    final small =
        face == ClockFace.clover ||
        face == ClockFace.cardinal ||
        face == ClockFace.calendar;
    final shortEnd = hand((hour + minute / 60) / 12, .39);
    canvas.drawLine(
      center,
      shortEnd,
      pen
        ..color = foreground
        ..strokeWidth = .135 * r,
    );
    if (face == ClockFace.calendar) {
      canvas.drawLine(
        center,
        shortEnd,
        pen
          ..color = faceColor
          ..strokeWidth = .072 * r,
      );
    }
    canvas.drawLine(
      center,
      hand(minute / 60, small ? .533 : .62),
      pen
        ..color = minuteHand
        ..strokeWidth = .083 * r,
    );
    canvas.drawCircle(center, .090 * r, pen..color = foreground);
    canvas.drawCircle(center, .04 * r, pen..color = faceColor);
  }

  @override
  bool shouldRepaint(_CampusClock old) =>
      hour != old.hour ||
      minute != old.minute ||
      day != old.day ||
      colors != old.colors ||
      face != old.face ||
      accent != old.accent;
}
