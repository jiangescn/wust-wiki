import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../balanced_text.dart';
import '../blog_surface.dart';
import '../foundation/campus/shuttle_labels.dart' show shuttleDirection;
import '../json_types.dart';
import '../responsive_layout.dart';
import '../school_service_result.dart' as service;

Widget buildShuttleSchedule(BuildContext context, List<Json> departures) {
  final theme = Theme.of(context);
  final colors = theme.colorScheme;
  final directions = <(String, String), List<Json>>{};
  for (final departure in departures) {
    final direction = (
      service.text(departure['origin']),
      service.text(departure['destination']),
    );
    (directions[direction] ??= []).add(departure);
  }
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: WikiResultRows.group(context, [
      for (final (index, entry) in directions.entries.indexed)
        ArchivePart.staggered(
          index,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: BlogPanel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.directions_bus_outlined,
                        color: colors.onPrimaryContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: BalancedText(
                          shuttleDirection(entry.key.$1, entry.key.$2),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final departure in entry.value) ...[
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: ArchiveText(
                                service.text(departure['departureTime']),
                                maxLines: 1,
                                softWrap: false,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: colors.onPrimaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (service
                                    .text(departure['operatingDays'])
                                    .isNotEmpty)
                                  ArchiveText(
                                    service.text(departure['operatingDays']),
                                  ),
                                if (service.text(departure['route']).isNotEmpty)
                                  BalancedText(
                                    service.text(departure['route']),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
    ]),
  );
}
