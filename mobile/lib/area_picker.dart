import 'package:flutter/material.dart';

import 'balanced_text.dart';
import 'rgb_picker.dart';
import 'wiki_motion.dart';
import 'wiki_style.dart';

Future<AreaStyle?> pickAreaColors(
  BuildContext context,
  String title,
  AreaStyle original, {
  required ColorScheme scheme,
  required Object area,
  required WikiDesign design,
  required Widget Function(WikiDesign, ThemeData) preview,
  bool accentOnly = false,
}) => showWikiSheet<AreaStyle>(
  context,
  (_) =>
      _AreaPicker(title, original, scheme, accentOnly, area, design, preview),
);

class AreaColorControls extends StatelessWidget {
  const AreaColorControls({
    super.key,
    required this.area,
    required this.design,
    required this.onChanged,
  });
  final Object area;
  final WikiDesign design;
  final ValueChanged<AreaStyle> onChanged;

  @override
  Widget build(BuildContext context) => _AreaPicker(
    '',
    design.style(area),
    Theme.of(context).colorScheme,
    false,
    area,
    design,
    null,
    onChanged: onChanged,
  );
}

class _AreaPicker extends StatefulWidget {
  const _AreaPicker(
    this.title,
    this.original,
    this.scheme,
    this.accentOnly,
    this.area,
    this.design,
    this.preview, {
    this.onChanged,
  });
  final Object area;
  final WikiDesign design;
  final Widget Function(WikiDesign, ThemeData)? preview;
  final ValueChanged<AreaStyle>? onChanged;
  final String title;
  final AreaStyle original;
  final ColorScheme scheme;
  final bool accentOnly;
  @override
  State<_AreaPicker> createState() => _AreaPickerState();
}

class _AreaPickerState extends State<_AreaPicker> {
  late int? accent = widget.original.accent,
      background = widget.original.background;
  late int strength = widget.original.strength;
  late SurfaceMode mode = widget.original.mode;
  AreaStyle get draft => AreaStyle(
    accent: accent,
    mode: mode,
    background: background,
    strength: strength,
  );

  void change(VoidCallback action) {
    setState(action);
    widget.onChanged?.call(draft);
  }

  Color get defaultAccent => ColorZone.defaultAccent(
    widget.area,
    widget.scheme,
    classic: WikiStyle.classic(context),
  );

  Future<void> choose({bool backdrop = false}) async {
    final seed =
        (backdrop ? background : accent) ??
        ((backdrop ? widget.scheme.surface : defaultAccent).toARGB32() &
            0xffffff);
    final value = await pickRgb(context, seed);
    if (!mounted || value == null) return;
    change(() {
      if (backdrop) {
        mode = SurfaceMode.custom;
        background = value;
      } else {
        accent = value;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), c = widget.scheme;
    final colors = draft.resolve(
      c,
      fallbackAccent: defaultAccent,
      fill: c.brightness == Brightness.dark
          ? c.surfaceContainer
          : c.surfaceContainerLowest,
    );
    final controls = <Widget>[
      Text('强调色', style: theme.textTheme.titleMedium),
      if (ColorZone.isExam(widget.area))
        BalancedText('用于考试时间和倒计时', style: theme.textTheme.bodySmall),
      Wrap(
        spacing: 8,
        children: [
          ChoiceChip(
            label: const Text('默认强调色'),
            selected: accent == null,
            onSelected: (_) => change(() => accent = null),
          ),
          ChoiceChip(
            key: const ValueKey('custom-accent'),
            label: Text(accent == null ? '自选颜色' : hexColor(accent!)),
            avatar: ColorDot(colors.accent, size: 18),
            showCheckmark: false,
            selected: accent != null,
            onSelected: (_) => choose(),
          ),
        ],
      ),
      if (!widget.accentOnly) ...[
        const SizedBox(height: 14),
        Text('底色', style: theme.textTheme.titleMedium),
        if (mode == SurfaceMode.strong || mode == SurfaceMode.tint)
          BalancedText('底色随强调色变化', style: theme.textTheme.bodySmall),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final option in SurfaceMode.values)
              ChoiceChip(
                key: ValueKey('surface-${option.name}'),
                label: Text(
                  option == SurfaceMode.custom && background != null
                      ? hexColor(background!)
                      : option.label,
                ),
                selected: option == mode,
                onSelected: (_) {
                  if (option == SurfaceMode.custom) {
                    choose(backdrop: true);
                  } else {
                    change(() => mode = option);
                  }
                },
              ),
          ],
        ),
        if (mode == SurfaceMode.tint)
          Row(
            children: [
              const Text('浓度'),
              Expanded(
                child: Slider(
                  min: 5,
                  max: 60,
                  value: strength.toDouble(),
                  onChanged: (v) => change(() => strength = v.round()),
                ),
              ),
              Text('$strength%'),
            ],
          ),
      ],
    ];
    if (widget.onChanged != null)
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...controls,
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => change(() {
                accent = background = null;
                mode = const AreaStyle().mode;
                strength = const AreaStyle().strength;
              }),
              child: const Text('重置配色'),
            ),
          ),
        ],
      );
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: BalancedText(
                    widget.title,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, const AreaStyle()),
                  child: const Text('重置'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            widget.preview!(
              widget.design.paint(widget.area, draft),
              theme.copyWith(
                colorScheme: c,
                scaffoldBackgroundColor: c.surface,
              ),
            ),
            const SizedBox(height: 18),
            ...controls,
            const SizedBox(height: 16),
            FilledButton(
              key: const ValueKey('apply-area'),
              onPressed: () => Navigator.pop(context, draft),
              child: const Text('应用'),
            ),
          ],
        ),
      ),
    );
  }
}
