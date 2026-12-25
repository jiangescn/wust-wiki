// SPDX-License-Identifier: GPL-3.0-only
// FlClash contributors, lib/views/dashboard/edit.dart at 3bd22c49e6.
// WUST Wiki, 2026-12-24. Retain the original sway and width-limited lift.
// Use the app's own Material surface for the drag shadow. See licenses/FlClash-NOTICE.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

const _swayLoop = Duration(milliseconds: 5120);
const _turnsPerLoop = 20;
const _shiftsPerLoop = (x: 19, y: 18);
const _swayPhaseStep = 1.7;
const _swayTurn = 0.0075;
const _swayShift = 0.1;
const _liftGrowth = 0.1;
const _liftReach = 16.0;

class DashboardEditSway extends AnimatedWidget {
  const DashboardEditSway({
    super.key,
    required Animation<double> sway,
    required this.seed,
    this.strength = 1,
    required this.child,
  }) : super(listenable: sway);

  static const loop = _swayLoop;

  final int seed;
  final double strength;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final loop = (listenable as Animation<double>).value * 2 * math.pi;
    final phase = seed * _swayPhaseStep;
    double swing(int perLoop, int turn) =>
        math.sin(loop * perLoop + phase * turn);
    return Transform.translate(
      offset:
          Offset(swing(_shiftsPerLoop.x, 2), swing(_shiftsPerLoop.y, 3)) *
          (_swayShift * strength),
      child: Transform.rotate(
        angle: swing(_turnsPerLoop, 1) * _swayTurn * strength,
        child: child,
      ),
    );
  }
}

class DashboardEditLift extends StatelessWidget {
  const DashboardEditLift({super.key, required this.lift, required this.child});

  final double lift;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => Transform.scale(
        scale:
            1 +
            math.min(_liftGrowth, 2 * _liftReach / constraints.maxWidth) * lift,
        child: child,
      ),
    );
  }
}
