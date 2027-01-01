import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../area_picker.dart';
import '../balanced_text.dart';
import '../dashboard_edit.dart';
import '../expressive.dart';
import '../responsive_layout.dart';
import '../style_preview_frame.dart';
import '../third_party/flclash_dashboard_edit.dart';
import '../wiki_motion.dart';
import '../wiki_style.dart';
import 'card_components.dart';
import 'style_sample.dart';

class WalletEditor extends StatefulWidget {
  const WalletEditor({
    super.key,
    required this.initial,
    required this.preview,
    required this.onCancel,
    required this.onDone,
    required this.saving,
  });

  final WikiDesign initial;
  final Widget Function(WikiDesign)? preview;
  final VoidCallback onCancel;
  final ValueChanged<WikiDesign> onDone;
  final bool saving;

  @override
  State<WalletEditor> createState() => _WalletEditorState();
}

class _WalletEditorState extends State<WalletEditor>
    with SingleTickerProviderStateMixin {
  late WikiDesign draft = widget.initial;
  WalletLayout get layout => draft.wallet;
  late final sway = AnimationController(
    vsync: this,
    duration: DashboardEditSway.loop * .1,
  );
  late final phase = Tween<double>(begin: 0, end: .1).animate(sway);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (WikiMotion.reduced(context) || draft.motion != MotionChoice.full) {
      sway.value = 1;
    } else if (sway.isDismissed) {
      sway.forward();
    }
  }

  @override
  void dispose() {
    sway.dispose();
    super.dispose();
  }

  void change(WalletLayout next) => setState(() {
    draft = draft.copyWith(wallet: next);
  });

  void reset() => setState(() {
    draft = draft.copyWith(wallet: const WalletLayout());
    for (final panel in WalletPanel.values) {
      draft = draft.paint(panel.area, const AreaStyle());
    }
  });

  Future<void> paint(WalletPanel panel) async {
    final next = await pickAreaColors(
      context,
      panel.title,
      draft.style(panel.area),
      scheme: Theme.of(context).colorScheme,
      area: panel.area,
      design: draft,
      preview: (design, theme) => StylePreviewFrame(
        theme: theme,
        design: design,
        content: (context) => walletStyleSample(context, design, panel),
      ),
    );
    if (mounted && next != null) {
      setState(() => draft = draft.paint(panel.area, next));
    }
  }

  Widget _options(WalletPanel panel, AreaColors tones) {
    final quiet = Color.alphaBlend(
      tones.ink.withValues(alpha: .055),
      tones.fill,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 2,
        children: [
          for (final field in WalletField.values.where((f) => f.panel == panel))
            FilterChip(
              key: ValueKey('wallet-field-${field.name}'),
              label: Text(field.label),
              labelStyle: TextStyle(
                fontWeight: FontWeight.w600,
                color: layout.includes(field) ? tones.onTint : tones.muted,
              ),
              backgroundColor: quiet,
              selectedColor: tones.tint,
              checkmarkColor: tones.onTint,
              side: BorderSide.none,
              selected: layout.includes(field),
              onSelected: (_) => change(layout.toggleField(field)),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final classic = WikiStyle.classic(context);
    final preview = WikiPageWidth.tablet(context) ? widget.preview : null;
    final reduced =
        WikiMotion.reduced(context) || draft.motion != MotionChoice.full;
    return AbsorbPointer(
      absorbing: widget.saving,
      child: Scaffold(
        appBar: dashboardEditBar(
          title: '编辑钱包',
          saving: widget.saving,
          onCancel: widget.onCancel,
          onReset: reset,
          onDone: () => widget.onDone(draft),
        ),
        body: SafeArea(
          top: false,
          child: CardPageWidth(
            width: preview != null ? WikiPageWidth.dashboard : 760,
            child: Row(
              children: [
                Expanded(
                  child: ReorderableListView.builder(
                    key: const ValueKey('wallet-edit-list'),
                    padding: EdgeInsets.fromLTRB(16, classic ? 12 : 4, 16, 24),
                    buildDefaultDragHandles: false,
                    proxyDecorator: dashboardEditProxy(reduced),
                    header: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
                      child: BalancedText(
                        '拖动排序，点眼睛显示或隐藏板块',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    itemCount: layout.order.length,
                    onReorderItem: (from, to) => change(layout.move(from, to)),
                    itemBuilder: (context, index) {
                      final panel = layout.order[index];
                      final scheme = theme.colorScheme;
                      final tones = panel.colors(
                        draft,
                        scheme,
                        classic ? scheme.surface : scheme.panel,
                      );
                      return KeyedSubtree(
                        key: ValueKey(panel),
                        child: dashboardEditSection(
                          context,
                          name: panel.name,
                          title: panel.title,
                          index: index,
                          seed: panel.index,
                          hidden: !layout.shows(panel),
                          reduced: reduced,
                          tones: tones,
                          sway: sway,
                          phase: phase,
                          onToggle: () => change(layout.toggle(panel)),
                          onPaint: () => paint(panel),
                          child: _options(panel, tones),
                        ),
                      );
                    },
                  ),
                ),
                if (preview != null)
                  Expanded(
                    child: WikiStyle(
                      look: WikiStyle.of(context),
                      design: draft,
                      child: Column(
                        key: const ValueKey('wallet-draft-preview'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                            child: ArchiveText(
                              '实时预览',
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                          Expanded(
                            child: HeroMode(
                              enabled: false,
                              child: preview(draft),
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
      ),
    );
  }
}
