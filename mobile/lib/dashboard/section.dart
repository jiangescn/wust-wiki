import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../responsive_layout.dart';
import '../wiki_style.dart';

/// Shared geometry for the root tabs. Each tab supplies its own actions.
Widget dashboardBar(
  BuildContext context, {
  required ColorZone zone,
  required String title,
  Widget Function(AreaColors bar)? customTitle,
  List<Widget> actions = const [],
  bool panes = false,
}) {
  final colors = Theme.of(context).colorScheme;
  final classic = WikiStyle.classic(context);
  final bar = context.design.resolve(
    zone,
    colors,
    parent: ColorZone.appBar,
    fill: Theme.of(context).scaffoldBackgroundColor,
  );
  final side = (MediaQuery.sizeOf(context).width - WikiPageWidth.dashboard) / 2;
  return AppBar(
    titleSpacing: panes
        ? 0
        : side > 0
        ? side + 16
        : null,
    actionsPadding: !panes && side > 0
        ? EdgeInsetsDirectional.only(end: side)
        : null,
    backgroundColor: bar.fillChanged
        ? bar.fill
        : WikiStyle.glass(context, GlassArea.dock)
        ? Colors.transparent
        : null,
    foregroundColor: bar.ink,
    iconTheme: IconThemeData(color: bar.ink),
    actionsIconTheme: IconThemeData(
      color: bar.accentChanged ? bar.emphasis : bar.ink,
    ),
    toolbarHeight: classic
        ? kToolbarHeight
        : zone == ColorZone.homeBar &&
              (MediaQuery.textScalerOf(context).scale(16) > 21 ||
                  MediaQuery.sizeOf(context).width < 360)
        ? 92
        : 68,
    title: ArchivePart(
      start: .20,
      end: .94,
      travel: const Offset(-10, 0),

      child: customTitle?.call(bar) ?? dashboardHeading(context, title, bar),
    ),
    actions: actions,
  );
}

Widget dashboardHeading(BuildContext context, String label, AreaColors bar) =>
    Text(
      label,
      style: WikiStyle.classic(context)
          ? TextStyle(color: bar.ink)
          : Theme.of(context).textTheme.headlineLarge?.copyWith(color: bar.ink),
    );

class DashboardSection extends StatelessWidget {
  const DashboardSection({
    super.key,
    required this.appBar,
    required this.status,
    required this.child,
    this.maxWidth = WikiPageWidth.dashboard,
  });
  final Widget appBar, status, child;
  final double maxWidth;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      appBar,
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: status,
      ),
      Expanded(
        child: SafeArea(
          top: false,
          bottom: false,
          child: WikiPageWidth(maxWidth: maxWidth, child: child),
        ),
      ),
    ],
  );
}
