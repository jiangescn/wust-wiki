import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../blog_surface.dart';
import '../json_types.dart';
import '../responsive_layout.dart';
import 'controls.dart';

class CampusTimes extends StatelessWidget {
  const CampusTimes(
    this.data, {
    super.key,
    required this.campus,
    required this.saveCampus,
  });
  final Json data;
  final String campus;
  final Future<void> Function(String campus) saveCampus;
  Future<void> changeCampus(BuildContext context, String value) async {
    try {
      await saveCampus(value);
    } catch (_) {
      if (context.mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('本次作息已切换，未能保存校区偏好。')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    const campuses = {'huangjiahu': '黄家湖校区', 'qingshan': '青山校区'};
    final theme = Theme.of(context);
    Widget periods(String key) {
      final times = d['times'][key] as List;
      final groups = <String, List<int>>{};
      for (final (index, row) in times.indexed) {
        final hour = int.parse(row[0].toString().split(':').first);
        final period = hour < 12
            ? '上午'
            : hour < 18
            ? '下午'
            : '晚上';
        (groups[period] ??= []).add(index);
      }
      return Column(
        children: [
          for (final group in groups.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: BlogPanel(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      group.key,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    for (final i in group.value) ...[
                      if (i != group.value.first) const Divider(height: 1),
                      ArchivePart(
                        start: .055 * i.clamp(0, 6),
                        end: .55 + .07 * i.clamp(0, 6),
                        travel: const Offset(-6, 0),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              Text('第 ${i + 1} 节'),
                              const SizedBox(width: 12),
                              Expanded(
                                child: FittedBox(
                                  alignment: AlignmentDirectional.centerEnd,
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '${times[i][0]} — ${times[i][1]}',
                                    textAlign: TextAlign.end,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                quiet: true,
              ),
            ),
        ],
      );
    }

    if (WikiPageWidth.tablet(context)) {
      return toolList([
        SegmentedButton<String>(
          expandedInsets: EdgeInsets.zero,
          segments: [
            for (final entry in campuses.entries)
              ButtonSegment(value: entry.key, label: Text(entry.value)),
          ],
          selected: {campus},
          onSelectionChanged: (choice) => changeCampus(context, choice.single),
        ),
        const SizedBox(height: 12),
        WikiSections(first: periods('huangjiahu'), second: periods('qingshan')),
      ]);
    }
    return toolList([
      toolSelect(context, campus, campuses, (v) => changeCampus(context, v)),
      const SizedBox(height: 12),
      ContentReveal.sequence(
        periods(campus),
        revision: campus,
        revealFromEdge: true,
      ),
    ]);
  }
}
