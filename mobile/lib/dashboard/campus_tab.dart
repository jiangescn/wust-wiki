import 'package:flutter/material.dart';

import '../campus_directory.dart';
import '../navigation_catalog.dart';
import '../responsive_layout.dart';
import '../wiki_style.dart';
import 'section.dart';

class CampusTab extends StatelessWidget {
  const CampusTab({
    super.key,
    required this.controller,
    required this.status,
    required this.onOpen,
    required this.onNavigate,
    required this.bottomSpace,
  });
  final ScrollController controller;
  final Widget status;
  final ValueChanged<Entry> onOpen;
  final void Function(String path, String title) onNavigate;
  final double bottomSpace;

  void openDirectory() => onOpen((
    label: '武科大导航',
    path: '/navigation',
    icon: Icons.explore_outlined,
  ));

  @override
  Widget build(BuildContext context) {
    final panes = WikiPageWidth.tablet(context);
    final classic = WikiStyle.classic(context);
    final colors = Theme.of(context).colorScheme;
    return DashboardSection(
      status: status,
      appBar: dashboardBar(
        context,
        zone: ColorZone.campusBar,
        title: WikiTab.campus.title,
        panes: panes,
        customTitle: panes
            ? (bar) => WikiPageWidth(
                maxWidth: WikiPageWidth.dashboard,
                child: CampusDirectory.panes(
                  Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: dashboardHeading(context, WikiTab.campus.title, bar),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: dashboardHeading(context, '武科大导航', bar),
                  ),
                ),
              )
            : null,
        actions: [
          if (!panes)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: classic
                  ? TextButton.icon(
                      onPressed: openDirectory,
                      icon: const Icon(Icons.explore_outlined, size: 18),
                      label: const Text('武科大导航'),
                    )
                  : FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(64, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        backgroundColor: colors.primaryContainer,
                        foregroundColor: colors.onPrimaryContainer,
                      ),
                      onPressed: openDirectory,
                      icon: const Icon(Icons.explore_outlined, size: 18),
                      label: const Text('武科大导航'),
                    ),
            ),
        ],
      ),
      child: CampusDirectory(
        controller: controller,
        onOpen: onOpen,
        onNavigate: onNavigate,
        bottomSpace: bottomSpace,
      ),
    );
  }
}
