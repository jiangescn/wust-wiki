import 'package:flutter/material.dart';

import 'navigation_catalog.dart';
import 'tab_deck.dart';
import 'wiki_dock.dart';
import 'wiki_motion.dart';
import 'wiki_style.dart';

/// Sample content only. The deck, gesture handling and card layout are the
/// production controls. No shortcut, store read or account is needed here.
class MotionPreview extends StatefulWidget {
  const MotionPreview({
    required this.design,
    required this.theme,
    required this.scene,
    required this.revision,
    required this.disabled,
    super.key,
  });
  final WikiDesign design;
  final ThemeData theme;
  final MotionScene? scene;
  final int revision;
  final bool disabled;

  @override
  State<MotionPreview> createState() => _MotionPreviewState();
}

class _MotionPreviewState extends State<MotionPreview> {
  final deck = GlobalKey<WikiTabDeckState>();
  WikiTab selected = WikiTab.home;
  bool expanded = false;
  bool get tabs => widget.scene == null || widget.scene == MotionScene.tabs;

  @override
  void didUpdateWidget(MotionPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) {
      // The deck must resolve the new effect before beginning the sample.
      final revision = widget.revision;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && revision == widget.revision) replay();
      });
    }
  }

  void replay() {
    setState(() {
      if (tabs) {
        final slots = const DockOrder().slots;
        selected =
            slots[(const DockOrder().indexOf(selected) + 1) % slots.length]
                .tab!;
      } else {
        expanded = !expanded;
      }
    });
  }

  Widget face(WikiTab tab) {
    final c = widget.theme.colorScheme;
    final (title, detail, fill, ink) = switch (tab) {
      WikiTab.home => (
        '今日课表',
        '线性代数 · 08:00',
        c.primaryContainer,
        c.onPrimaryContainer,
      ),
      WikiTab.schedule => (
        '第 17 周',
        '周三 · 3 节课',
        c.tertiaryContainer,
        c.onTertiaryContainer,
      ),
      WikiTab.campus => (
        '校园指南',
        '住宿生活 · 校园地图',
        c.secondaryContainer,
        c.onSecondaryContainer,
      ),
      WikiTab.profile => ('个人', '配色与样式', c.primary, c.onPrimary),
      WikiTab.wallet => (
        '钱包',
        '余额与电费',
        c.secondaryContainer,
        c.onSecondaryContainer,
      ),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 3),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: FittedBox(
                  alignment: AlignmentDirectional.centerStart,
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: widget.theme.textTheme.titleLarge?.copyWith(
                          color: ink,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        detail,
                        style: widget.theme.textTheme.bodyMedium?.copyWith(
                          color: ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Icon(tab.activeIcon, size: 35, color: ink),
            ],
          ),
        ),
      ),
    );
  }

  Widget sample(BuildContext context) {
    if (tabs) {
      return Column(
        children: [
          Expanded(
            child: ClipRect(
              child: WikiTabDeck(key: deck, selected: selected, page: face),
            ),
          ),
          WikiDock(
            index: const DockOrder().indexOf(selected),
            preview: true,
            onSelected: (i) =>
                setState(() => selected = const DockOrder().slots[i].tab!),
            onScrub: (slot) => deck.currentState?.scrub(slot),
            onScrubEnd: (slot, v) => deck.currentState?.finish(slot, v),
          ),
        ],
      );
    }
    if (widget.scene == MotionScene.pages) {
      return InkWell(
        onTap: replay,
        child: WikiSlidingPanes(
          showSecond: expanded,
          first: face(WikiTab.home),
          second: face(WikiTab.schedule),
        ),
      );
    }
    final c = Theme.of(context).colorScheme;
    Widget exam(bool open) => Material(
      color: open ? c.tertiaryContainer : c.primaryContainer,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '近期考试',
                    style: TextStyle(
                      color: open
                          ? c.onTertiaryContainer
                          : c.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  open ? Icons.expand_less : Icons.expand_more,
                  color: open ? c.onTertiaryContainer : c.onPrimaryContainer,
                ),
              ],
            ),
            if (open) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '线性代数',
                      style: TextStyle(color: c.onTertiaryContainer),
                    ),
                  ),
                  Text('09:00', style: TextStyle(color: c.onTertiaryContainer)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: replay,
          child: WikiSwap(
            showSecond: expanded,
            first: exam(false),
            second: exam(true),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.design;
    // The global sample must not be masked by a personal bottom-bar override.
    final settings = widget.scene == null
        ? draft.transitions.withScene(MotionScene.tabs, null)
        : draft.transitions;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 470),
        child: WikiStyle(
          design: draft.copyWith(
            dock: const DockOrder(),
            transitions: settings,
          ),
          look: WikiStyle.of(context),
          child: Theme(
            data: widget.theme,
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                padding: EdgeInsets.zero,
                textScaler: TextScaler.noScaling,
                disableAnimations:
                    widget.disabled || draft.motion == MotionChoice.off,
              ),
              child: HeroMode(
                enabled: false,
                child: Material(
                  key: const ValueKey('motion-sample'),
                  color: widget.theme.scaffoldBackgroundColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: BorderSide(
                      color: widget.theme.colorScheme.outlineVariant,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: SizedBox(
                    height: tabs ? 178 : 136,
                    child: Builder(builder: sample),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
