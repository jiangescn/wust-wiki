import 'package:flutter/material.dart';

import 'area_picker.dart';
import 'responsive_layout.dart';
import 'page_effect.dart';
import 'delayed_loading.dart';
import 'third_party/flclash_dashboard_edit.dart';
import 'wiki_motion.dart';
import 'wiki_style.dart';

AppBar dashboardEditBar({
  required String title,
  required bool saving,
  required VoidCallback onCancel,
  required VoidCallback onReset,
  required VoidCallback onDone,
}) => AppBar(
  leading: IconButton(
    tooltip: '取消',
    onPressed: onCancel,
    icon: const Icon(Icons.close_rounded),
  ),
  titleSpacing: 0,
  title: FittedBox(fit: BoxFit.scaleDown, child: Text(title)),
  actions: [
    IconButton(
      tooltip: '恢复默认',
      onPressed: onReset,
      icon: const Icon(Icons.restart_alt_rounded),
    ),
    Padding(
      padding: const EdgeInsets.only(right: 12),
      child: FilledButton(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
        onPressed: onDone,
        child: BusyLabel(
          busy: saving,
          message: '正在保存',
          child: const Text('完成'),
        ),
      ),
    ),
  ],
);

/// One app bar on the same timeline as the cards. The title never receives
/// a page transition or a fresh text-reveal animation during a reversal.
class DashboardToolbar extends StatelessWidget implements PreferredSizeWidget {
  const DashboardToolbar({
    super.key,
    required this.normal,
    required this.editor,
    required this.editing,
    this.wallet = false,
  });
  final AppBar normal, editor;
  final bool editing, wallet;

  @override
  Size get preferredSize => normal.preferredSize;

  @override
  Widget build(BuildContext context) {
    final progress = DashboardMorph.progressOf(context);
    final start = normal.toolbarHeight ?? kToolbarHeight;
    final end = editor.toolbarHeight ?? kToolbarHeight;
    return LayoutBuilder(
      builder: (context, bounds) {
        final side = normal.titleSpacing ?? NavigationToolbar.kMiddleSpacing;
        // Keep the date on its original line while the edit actions grow.
        final restingWidth =
            (bounds.maxWidth -
                    side * 2 -
                    56 -
                    (normal.actionsPadding?.horizontal ?? 0))
                .clamp(1.0, bounds.maxWidth);
        return AnimatedBuilder(
          animation: progress,
          builder: (context, _) {
            final t = progress.value;
            final height = start + (end - start) * t;
            Widget layer(
              Widget child, {
              required bool active,
              required double opacity,
            }) => IgnorePointer(
              ignoring: !active,
              child: ExcludeSemantics(
                excluding: !active,
                child: Opacity(opacity: opacity, child: child),
              ),
            );

            final title = wallet
                ? FittedBox(
                    alignment: Alignment.centerLeft,
                    fit: BoxFit.scaleDown,
                    child: ClipRect(
                      child: Align(
                        alignment: Alignment.centerRight,
                        widthFactor: t == 0 ? 1 : .5 + .5 * t,
                        child: Text(
                          t == 0 ? '钱包' : '编辑钱包',
                          key: const ValueKey('wallet-title'),
                          style: TextStyle(
                            fontWeight: FontWeight.lerp(
                              FontWeight.w600,
                              FontWeight.w700,
                              t,
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                : Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      if (t < 1)
                        Transform.scale(
                          key: const ValueKey('dashboard-normal-title'),
                          scale: 1 - .12 * t,
                          alignment: Alignment.centerLeft,
                          child: layer(
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: SizedBox(
                                width: restingWidth,
                                child: normal.title!,
                              ),
                            ),
                            active: !editing,
                            opacity: 1 - t,
                          ),
                        ),
                      if (t > 0 || editing)
                        Transform.scale(
                          key: const ValueKey('dashboard-editor-title'),
                          scale: .88 + .12 * t,
                          alignment: Alignment.centerLeft,
                          child: layer(
                            editor.title!,
                            active: editing,
                            opacity: t,
                          ),
                        ),
                    ],
                  );
            return AppBar(
              toolbarHeight: height,
              automaticallyImplyLeading: false,
              backgroundColor: normal.backgroundColor,
              foregroundColor: normal.foregroundColor,
              iconTheme: normal.iconTheme,
              actionsIconTheme: normal.actionsIconTheme,
              centerTitle: false,
              titleSpacing: 0,
              title: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  Padding(
                    padding: EdgeInsets.only(left: side + (56 - side) * t),
                    child: title,
                  ),
                  if (t > 0 || editing)
                    SizedBox(
                      width: 56,
                      child: layer(
                        editor.leading!,
                        active: editing,
                        opacity: t,
                      ),
                    ),
                ],
              ),
              actions: [
                if (t < 1)
                  ClipRect(
                    child: Align(
                      widthFactor: 1 - t,
                      alignment: Alignment.centerRight,
                      child: layer(
                        Padding(
                          padding: normal.actionsPadding ?? EdgeInsets.zero,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: normal.actions ?? const [],
                          ),
                        ),
                        active: !editing,
                        opacity: 1 - t,
                      ),
                    ),
                  ),
                if (t > 0 || editing)
                  ClipRect(
                    child: Align(
                      widthFactor: t,
                      alignment: Alignment.centerRight,
                      child: layer(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: editor.actions!,
                        ),
                        active: editing,
                        opacity: t,
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

ReorderItemProxyDecorator dashboardEditProxy(bool reduced) => reduced
    ? (child, index, animation) => child
    : (child, index, animation) => AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (context, child) => DashboardEditLift(
          lift: Curves.easeOut.transform(animation.value) * .46,
          child: child!,
        ),
      );

/// Provide room below the last card only while an inspector is open.
class DashboardEditList extends StatefulWidget {
  const DashboardEditList({
    super.key,
    required this.listKey,
    required this.itemCount,
    required this.itemBuilder,
    required this.onReorder,
    required this.reduced,
    required this.padding,
    this.controller,
    this.header,
  });
  final Key listKey;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final ReorderCallback onReorder;
  final bool reduced;
  final EdgeInsets padding;
  final ScrollController? controller;
  final Widget? header;
  @override
  State<DashboardEditList> createState() => _DashboardEditListState();
}

class _DashboardEditListState extends State<DashboardEditList> {
  // A secondary palette can open over the current inspector. Keep the
  // original card in place until both routes have closed.
  int _openSheets = 0;
  bool get inspecting => _openSheets > 0;
  void reveal(BuildContext anchor, bool reduce) {
    setState(() => _openSheets++);
    if (_openSheets > 1) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !anchor.mounted || !inspecting) return;
      Scrollable.ensureVisible(
        anchor,
        alignment: 0,
        duration: reduce ? Duration.zero : WikiMotion.enter,
        curve: Curves.easeOutCubic,
      );
    });
  }

  void finish() {
    if (mounted) setState(() => _openSheets--);
  }

  @override
  Widget build(BuildContext context) => ReorderableListView.builder(
    key: widget.listKey,
    scrollController: widget.controller,
    padding: widget.padding.copyWith(
      bottom:
          widget.padding.bottom +
          (inspecting ? MediaQuery.sizeOf(context).height * .56 : 0),
    ),
    header: widget.header,
    buildDefaultDragHandles: false,
    proxyDecorator: dashboardEditProxy(widget.reduced),
    itemCount: widget.itemCount,
    itemBuilder: widget.itemBuilder,
    onReorderItem: widget.onReorder,
  );
}

Future<T?> showDashboardSheet<T>(
  BuildContext anchor,
  WidgetBuilder builder,
) async {
  final list = WikiPageWidth.tablet(anchor)
      ? null
      : anchor.findAncestorStateOfType<_DashboardEditListState>();
  list?.reveal(anchor, WikiMotion.menusOff(anchor));
  try {
    return await showModalBottomSheet<T>(
      context: anchor,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      showDragHandle: false,
      barrierColor: Colors.black.withValues(alpha: .14),
      constraints: const BoxConstraints(maxWidth: double.infinity),
      sheetAnimationStyle: WikiMotion.menuStyle(anchor, surface: true),
      builder: (context) {
        final wide = WikiPageWidth.tablet(context);
        final size = MediaQuery.sizeOf(context);
        return Align(
          heightFactor: 1,
          alignment: wide ? Alignment.bottomLeft : Alignment.bottomCenter,
          child: SizedBox(
            width: wide ? size.width * .5 : size.width,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight:
                    size.height * (wide ? .88 : .56) +
                    MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: Material(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(context.design.corner(28)),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      margin: const EdgeInsets.symmetric(vertical: 10),
                      width: 34,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.outlineVariant,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    Flexible(child: builder(context)),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  } finally {
    list?.finish();
  }
}

/// Edits go to the page draft. Only the dashboard's Done button persists it.
Future<bool> dashboardSettings(
  BuildContext anchor, {
  required String title,
  required Object area,
  required WikiDesign Function() design,
  required ValueChanged<WikiDesign> onDesign,
  Widget Function(BuildContext, VoidCallback)? settings,
}) async {
  final original = design();
  final look = WikiStyle.of(anchor);
  final accepted = await showDashboardSheet<bool>(
    anchor,
    (context) => StatefulBuilder(
      builder: (context, rebuild) {
        final draft = design();
        return WikiStyle(
          look: look,
          design: draft,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      FilledButton(
                        key: const ValueKey('apply-area'),
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('应用'),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (settings != null) ...[
                          settings(context, () => rebuild(() {})),
                          const Divider(height: 24),
                        ],
                        AreaColorControls(
                          area: area,
                          design: draft,
                          onChanged: (next) {
                            onDesign(design().paint(area, next));
                            rebuild(() {});
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  if (accepted != true) onDesign(original);
  return accepted == true;
}

class DashboardAction extends StatelessWidget {
  const DashboardAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.small = false,
  });
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool small;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final size = small ? 28.0 : 34.0;
    return IconButton(
      tooltip: label,
      onPressed: onTap,
      padding: EdgeInsets.zero,
      constraints: BoxConstraints.tightFor(
        width: small ? 36 : 42,
        height: small ? 36 : 42,
      ),
      icon: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          shape: BoxShape.circle,
          border: Border.all(
            color: Theme.of(context).scaffoldBackgroundColor,
            width: 2,
          ),
        ),
        child: SizedBox.square(
          dimension: size,
          child: Icon(icon, size: small ? 16 : 18, color: colors.onSurface),
        ),
      ),
    );
  }
}

/// One reversible timeline for every row. Keep the editor mounted while
/// closing so the gaps shrink before the resting controls take over.
class DashboardMorph extends StatefulWidget {
  const DashboardMorph({
    super.key,
    required this.editing,
    required this.builder,
  });
  final bool editing;
  final Widget Function(BuildContext, bool) builder;

  static Animation<double> progressOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_DashboardProgress>()
          ?.progress ??
      const AlwaysStoppedAnimation(1);

  @override
  State<DashboardMorph> createState() => _DashboardMorphState();
}

class _DashboardMorphState extends State<DashboardMorph>
    with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
    vsync: this,
    value: widget.editing ? 1 : 0,
  );
  late final progress = controller.drive(
    CurveTween(curve: Curves.easeInOutCubic),
  );

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = pageEffectOf(context, MotionScene.cards) == PageEffect.none;
    final transitions = context.design.transitions;
    final target = widget.editing ? 1.0 : 0.0;
    if (reduced) {
      if (controller.isAnimating || controller.value != target) {
        controller.value = target;
      }
    } else if (widget.editing != controller.isForwardOrCompleted) {
      controller.duration = transitions.duration(
        const Duration(milliseconds: 320),
      );
      controller.reverseDuration = transitions.duration(
        const Duration(milliseconds: 260),
      );
      if (widget.editing) {
        controller.forward();
      } else {
        controller.reverse().then((_) {
          if (mounted && !widget.editing) setState(() {});
        });
      }
    }
    return _DashboardProgress(
      progress: progress,
      child: Builder(
        builder: (context) =>
            widget.builder(context, widget.editing || !controller.isDismissed),
      ),
    );
  }
}

class _DashboardProgress extends InheritedWidget {
  const _DashboardProgress({required this.progress, required super.child});
  final Animation<double> progress;
  @override
  bool updateShouldNotify(_DashboardProgress old) => old.progress != progress;
}

Widget dashboardEditSection(
  BuildContext context, {
  required String name,
  required String title,
  required int index,
  required bool hidden,
  required ValueChanged<BuildContext> onEdit,
  required VoidCallback onToggle,
  required Widget child,
  bool interactive = false,
  bool editing = true,
  bool alreadyTitled = false,
}) {
  final theme = Theme.of(context);
  final colors = theme.colorScheme;
  final progress = DashboardMorph.progressOf(context);
  final existing = alreadyTitled && !hidden;
  final normal = (WikiStyle.classic(context) && interactive
      ? theme.textTheme.titleMedium
      : theme.textTheme.titleLarge)!;
  final compact = theme.textTheme.titleMedium!;
  final titleColor = hidden ? colors.onSurfaceVariant : colors.onSurface;
  final header = AnimatedBuilder(
    animation: progress,
    builder: (context, _) {
      final t = progress.value;
      final style = TextStyle.lerp(
        normal.copyWith(fontWeight: FontWeight.w800),
        compact.copyWith(fontWeight: FontWeight.w700),
        t,
      )!;
      Widget control(Widget button) => ClipRect(
        child: Align(
          alignment: Alignment.centerLeft,
          widthFactor: t,
          heightFactor: existing ? t : 1,
          child: Opacity(opacity: t, child: button),
        ),
      );
      return Padding(
        padding: EdgeInsets.only(
          left: existing && (!interactive || !WikiStyle.classic(context))
              ? 4 * (1 - t)
              : 0,
          top: existing ? (interactive ? 16 : 8) * (1 - t) : 0,
          bottom: existing ? 8 - 2 * t : 6,
        ),
        child: Row(
          key: ValueKey('section-header-$name'),
          children: [
            control(
              editing
                  ? ReorderableDragStartListener(
                      index: index,
                      key: ValueKey('drag-$name'),
                      child: Semantics(
                        label: '拖动$title',
                        child: SizedBox.square(
                          dimension: 44,
                          child: Icon(
                            Icons.drag_handle_rounded,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            Expanded(
              child: Semantics(
                header: true,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      title,
                      key: ValueKey('section-title-$name'),
                      maxLines: 1,
                      style: style.copyWith(color: titleColor),
                    ),
                  ),
                ),
              ),
            ),
            if (editing && !hidden)
              control(
                Builder(
                  builder: (anchor) => DashboardAction(
                    key: ValueKey('edit-$name'),
                    label: '编辑$title',
                    icon: Icons.edit_outlined,
                    onTap: () => onEdit(anchor),
                  ),
                ),
              ),
            if (editing)
              control(
                DashboardAction(
                  key: ValueKey('toggle-$name'),
                  label: '${hidden ? '显示' : '隐藏'}$title',
                  icon: hidden ? Icons.add_rounded : Icons.remove_rounded,
                  onTap: onToggle,
                ),
              ),
          ],
        ),
      );
    },
  );
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (existing)
        header
      else if (editing)
        SizeTransition(
          sizeFactor: progress,
          alignment: Alignment.bottomCenter,
          child: header,
        )
      else
        const SizedBox.shrink(),
      if (!hidden)
        HeroMode(
          key: ValueKey('section-face-$name'),
          enabled: !editing,
          child: IgnorePointer(
            ignoring: editing && !interactive,
            child: ExcludeFocus(
              excluding: editing && !interactive,
              child: child,
            ),
          ),
        ),
    ],
  );
}
