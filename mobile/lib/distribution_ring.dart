import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'wiki_design.dart';

typedef DistributionSlice = ({int value, Color color});

/// Keep the first six category colors consistent with the wallet report.
Color distributionColor(AreaColors tones, int i) {
  if (i == 0) return tones.emphasis;
  final base = HSLColor.fromColor(tones.emphasis);
  final dark = tones.fill.computeLuminance() < .35;
  const turns = [0, -36, -85, 151, 101, 47];
  final turn = i < turns.length ? turns[i] : 197 + 137.508 * (i - turns.length);
  return HSLColor.fromAHSL(
    1,
    (base.hue + turn) % 360,
    .66,
    i < turns.length ? (dark ? .69 : .43) : (dark ? .57 : .35),
  ).toColor();
}

class DistributionRing extends StatelessWidget {
  const DistributionRing({
    required this.slices,
    required this.diameter,
    required this.total,
    required this.selection,
    required this.onSelect,
    required this.child,
    super.key,
  }) : assert(total > 0);

  final List<DistributionSlice> slices;
  final int total;
  final int? selection;
  final double diameter;
  final ValueChanged<int> onSelect;
  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onTapUp: (e) {
      final v = e.localPosition - Offset(diameter / 2, diameter / 2);
      if (v.distance < diameter * .30 || v.distance > diameter * .50) return;
      final angle = (v.direction + math.pi / 2) % (2 * math.pi);
      double end = 0;
      for (int i = 0; i < slices.length; i++) {
        end += slices[i].value / total * 2 * math.pi;
        if (angle < end) {
          onSelect(i);
          return;
        }
      }
    },
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _RingPainter(slices, total, selection),
        child: SizedBox.square(
          dimension: diameter,
          child: Center(
            child: SizedBox(
              width: diameter * .55,
              height: diameter * .45,
              child: FittedBox(fit: BoxFit.scaleDown, child: child),
            ),
          ),
        ),
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.slices, this.total, this.selection);
  final List<DistributionSlice> slices;
  final int total;
  final int? selection;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero), d = size.shortestSide;
    double start = -math.pi / 2;
    for (int i = 0; i < slices.length; i++) {
      final slice = slices[i], angle = 2 * math.pi * slice.value / total;
      final gap = slices.length == 1 ? 0.0 : math.min(angle * .18, .028);
      final active = i == selection;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: d * (active ? .408 : .39)),
        start + gap / 2,
        angle - gap,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = d * (active ? .17 : .14)
          ..color = slice.color,
      );
      start += angle;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.total != total ||
      old.selection != selection ||
      old.slices.length != slices.length ||
      slices.asMap().entries.any((e) => old.slices[e.key] != e.value);
}
