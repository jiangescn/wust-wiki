import 'color_picker.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'daily_timeline.dart';
import 'home/schedule_agenda.dart';
import 'home_clock.dart';
import 'home_layout.dart';
import 'dashboard_edit.dart';
import 'wiki_style.dart';

Future<HomeLayout?> pickClockFace(
  BuildContext context,
  DateTime now,
  HomeLayout layout,
  int? week,
  ValueChanged<WikiDesign> onStyle,
  ValueChanged<HomeLayout> onPreview,
) {
  final design = context.design;
  return showDashboardSheet<HomeLayout>(
    context,
    (_) => _ClockSheet(layout, now, week, design, onStyle, onPreview),
  );
}

/// The adjustable example never writes a time or class into the real agenda.
class _ClockSheet extends StatefulWidget {
  const _ClockSheet(
    this.layout,
    this.now,
    this.week,
    this.design,
    this.onStyle,
    this.onPreview,
  );
  final ValueChanged<HomeLayout> onPreview;
  final WikiDesign design;
  final ValueChanged<WikiDesign> onStyle;
  final HomeLayout layout;
  final DateTime now;
  final int? week;
  @override
  State<_ClockSheet> createState() => _ClockSheetState();
}

class _ClockSheetState extends State<_ClockSheet> {
  late HomeLayout draft = widget.layout;
  late WikiDesign design = widget.design;
  void change(VoidCallback mutate) {
    setState(mutate);
    widget.onStyle(design);
    widget.onPreview(draft);
  }

  static const start = 18 * 60 + 40, end = 20 * 60 + 20;
  int sample = 19 * 60 + 53;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), c = theme.colorScheme;
    final active = draft.clock(classic: WikiStyle.classic(context));
    final day = widget.now;
    final example = DateTime.utc(
      day.year,
      day.month,
      day.day,
      sample ~/ 60,
      sample % 60,
    );
    final periods = [(start: start, end: end, color: c.primary)];
    final scaled = MediaQuery.textScalerOf(context).scale(14);
    return WikiStyle(
      look: WikiStyle.of(context),
      design: design,
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .84,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 18, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        alignment: Alignment.centerLeft,
                        fit: BoxFit.scaleDown,
                        child: Text('时钟样式', style: theme.textTheme.titleLarge),
                      ),
                    ),
                    IconButton(
                      tooltip: '时钟配色',
                      onPressed: () async {
                        final next = await pickAreaStyle(
                          context,
                          '时钟',
                          design.style(ColorZone.clock),
                          scheme: c,
                          area: ColorZone.clock,
                          design: design,
                          layout: draft,
                          accentOnly: true,
                        );
                        if (mounted && next != null)
                          change(
                            () => design = design.paint(ColorZone.clock, next),
                          );
                      },
                      icon: const Icon(Icons.palette_outlined),
                    ),
                    FilledButton(
                      key: const ValueKey('apply-clock'),
                      onPressed: () {
                        widget.onStyle(design);
                        Navigator.pop(context, draft);
                      },
                      child: const Text('应用'),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ExcludeSemantics(
                        child: IgnorePointer(
                          child: ScheduleHeader(
                            now: example,
                            week: widget.week,
                            layout: draft,
                            segments: periods,
                            preview: true,
                            onOpen: () {},
                          ),
                        ),
                      ),
                      if (active != ClockFace.hidden)
                        Row(
                          children: [
                            Text(
                              '示例时间 ${clockLabel(sample)}',
                              style: theme.textTheme.labelLarge,
                            ),
                            if (MediaQuery.sizeOf(context).width > 25 * scaled)
                              Padding(
                                padding: const EdgeInsets.only(left: 10),
                                child: Text(
                                  clockLabel(start),
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                            Expanded(
                              child: Slider(
                                key: const ValueKey('sample-time'),
                                min: start.toDouble(),
                                max: end.toDouble(),
                                value: sample.toDouble(),
                                semanticFormatterCallback: (v) =>
                                    clockLabel(v.round()),
                                onChanged: (value) =>
                                    setState(() => sample = value.round()),
                              ),
                            ),
                            if (MediaQuery.sizeOf(context).width > 25 * scaled)
                              Text(
                                clockLabel(end),
                                style: theme.textTheme.bodySmall,
                              ),
                          ],
                        ),
                      if (active == ClockFace.hidden)
                        const SizedBox(height: 12),
                      LayoutBuilder(
                        builder: (context, box) {
                          final columns =
                              (box.maxWidth / math.max(80.0, scaled * 4 + 16))
                                  .floor()
                                  .clamp(1, 4);
                          const gap = 8.0;
                          final width =
                              (box.maxWidth - gap * (columns - 1)) / columns -
                              .01;
                          final side = math.min(90.0, width - 16);
                          return Wrap(
                            spacing: gap,
                            runSpacing: gap,
                            children: [
                              for (final face in ClockFace.values)
                                SizedBox(
                                  width: width,
                                  child: Semantics(
                                    button: true,
                                    selected: active == face,
                                    label: face.title,
                                    child: Material(
                                      clipBehavior: Clip.antiAlias,
                                      color: face == active
                                          ? c.primaryContainer
                                          : c.surfaceContainerLowest,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(20),
                                        side: face == active
                                            ? BorderSide(
                                                color: c.primary,
                                                width: 2,
                                              )
                                            : BorderSide.none,
                                      ),
                                      child: InkWell(
                                        key: ValueKey('clock-${face.name}'),
                                        onTap: () => change(
                                          () => draft = draft.copyWith(
                                            face: face,
                                          ),
                                        ),
                                        child: ExcludeSemantics(
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 10,
                                            ),
                                            child: Column(
                                              children: [
                                                SizedBox.square(
                                                  dimension: side,
                                                  child:
                                                      face == ClockFace.hidden
                                                      ? Icon(
                                                          Icons
                                                              .visibility_off_outlined,
                                                          size: 30,
                                                          color: c
                                                              .onSurfaceVariant,
                                                        )
                                                      : HomeClock(
                                                          face,
                                                          example,
                                                          side: side,
                                                          segments: periods,
                                                        ),
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  face.title,
                                                  style: theme
                                                      .textTheme
                                                      .labelMedium
                                                      ?.copyWith(
                                                        color: face == active
                                                            ? c.onPrimaryContainer
                                                            : c.onSurface,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                      if (active != ClockFace.hidden)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(
                            children: [
                              Text('大小', style: theme.textTheme.titleSmall),
                              Expanded(
                                child: Slider(
                                  key: const ValueKey('clock-size'),
                                  min: .70,
                                  max: 1.35,
                                  divisions: 13,
                                  value: draft.clockSize,
                                  onChanged: (value) => change(
                                    () => draft = draft.copyWith(
                                      clockSize: value,
                                    ),
                                  ),
                                ),
                              ),
                              Text('${(100 * draft.clockSize).round()}%'),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
