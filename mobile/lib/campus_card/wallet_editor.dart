import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../dashboard_edit.dart';
import '../expressive.dart';
import '../responsive_layout.dart';
import '../wiki_motion.dart';
import '../wiki_style.dart';
import 'card_components.dart';

WikiDesign resetWalletDesign(WikiDesign design) {
  var next = design.copyWith(wallet: const WalletLayout());
  for (final panel in WalletPanel.values) {
    next = next.paint(panel.area, const AreaStyle());
  }
  return next;
}

class WalletEditor extends StatefulWidget {
  const WalletEditor({
    super.key,
    required this.draft,
    this.initialOffset = 0,
    required this.onChanged,
    required this.panelBuilder,
    required this.preview,
    required this.saving,
  });
  final double initialOffset;
  final WikiDesign draft;
  final ValueChanged<WikiDesign> onChanged;
  final Widget Function(WikiDesign, WalletPanel, WalletField?)? panelBuilder;
  final Widget Function(WikiDesign)? preview;
  final bool saving;
  @override
  State<WalletEditor> createState() => _WalletEditorState();
}

class _WalletEditorState extends State<WalletEditor> {
  late WikiDesign draft = widget.draft;
  late final scroll = ScrollController(
    initialScrollOffset: widget.initialOffset.clamp(0.0, double.infinity),
    keepScrollOffset: false,
  );

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  WalletLayout get layout => draft.wallet;
  WalletField? focus;
  @override
  void didUpdateWidget(WalletEditor old) {
    super.didUpdateWidget(old);
    draft = widget.draft;
  }

  void update(WikiDesign value) {
    if (!mounted || widget.saving) return;
    draft = value;
    widget.onChanged(value);
  }

  void change(WalletLayout value) => update(draft.copyWith(wallet: value));

  Future<void> configure(BuildContext anchor, WalletPanel panel) async {
    final accepted = await dashboardSettings(
      anchor,
      title: panel.title,
      area: panel.area,
      design: () => draft,
      onDesign: update,
      settings: (context, refresh) {
        final c = Theme.of(context).colorScheme;
        final tones = panel.colors(
          draft,
          c,
          WikiStyle.classic(context) ? c.surface : c.panel,
        );
        return _options(panel, tones, refresh);
      },
    );
    if (!accepted && mounted) setState(() => focus = null);
  }

  Widget _options(WalletPanel panel, AreaColors tones, VoidCallback refresh) {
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
              onSelected: (enabled) {
                if (panel == WalletPanel.report) focus = enabled ? field : null;
                change(layout.toggleField(field));
                refresh();
              },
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
      child: WikiStyle(
        look: WikiStyle.of(context),
        design: draft,
        child: SafeArea(
          top: false,
          child: CardPageWidth(
            width: preview != null ? WikiPageWidth.dashboard : 760,
            child: Row(
              children: [
                Expanded(
                  child: DashboardEditList(
                    listKey: const ValueKey('wallet-edit-list'),
                    controller: scroll,
                    padding: EdgeInsets.fromLTRB(16, classic ? 12 : 4, 16, 24),

                    reduced: reduced,
                    itemCount: layout.order.length,
                    onReorder: (from, to) => change(layout.move(from, to)),
                    itemBuilder: (context, index) {
                      final panel = layout.order[index];
                      return KeyedSubtree(
                        key: ValueKey(panel),
                        child: Padding(
                          padding: EdgeInsets.only(bottom: draft.spacing(12)),
                          child: dashboardEditSection(
                            context,
                            name: panel.name,
                            title: panel.title,
                            index: index,
                            hidden: !layout.shows(panel),
                            alreadyTitled: panel == WalletPanel.report,
                            onToggle: () => change(layout.toggle(panel)),
                            onEdit: (anchor) => configure(anchor, panel),
                            child:
                                widget.panelBuilder?.call(
                                  draft,
                                  panel,
                                  focus,
                                ) ??
                                const SizedBox.shrink(),
                          ),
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
