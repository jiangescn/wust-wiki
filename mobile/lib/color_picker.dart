import 'style_example.dart';
import 'home_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'balanced_text.dart';
import 'wiki_style.dart';
import 'wiki_motion.dart';

class ColorDot extends StatelessWidget {
  const ColorDot(
    this.color, {
    this.selected = false,
    this.size = 32,
    this.icon,
    super.key,
  });
  final Color color;
  final bool selected;
  final double size;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      height: size,
      width: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: c.onSurface.withValues(alpha: .15)),
      ),
      child: selected || icon != null
          ? Icon(
              icon ?? Icons.check_rounded,
              size: size * .58,
              color: readableInk(color, Colors.white),
            )
          : null,
    );
  }
}

class ColorSwatches extends StatelessWidget {
  const ColorSwatches({
    required this.selected,
    required this.onChanged,
    super.key,
  });
  final int? selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final n = (bounds.maxWidth / 44).floor().clamp(1, 6);
      final width = (bounds.maxWidth / n).floorToDouble();
      return Wrap(
        alignment: WrapAlignment.center,
        children: [
          for (final rgb in paletteSeeds)
            Semantics(
              selected: selected == rgb,
              button: true,
              child: Tooltip(
                message: hexColor(rgb),
                child: InkWell(
                  key: ValueKey('swatch-$rgb'),
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => onChanged(rgb),
                  child: SizedBox(
                    width: width,
                    height: 48,
                    child: Center(
                      child: ColorDot(
                        opaque(rgb),
                        selected: selected == rgb,
                        size: 36,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

Future<int?> pickRgb(BuildContext context, int initial) =>
    showWikiSheet<int>(context, (_) => _RgbPicker(initial));

class _RgbPicker extends StatefulWidget {
  const _RgbPicker(this.initial);
  final int initial;
  @override
  State<_RgbPicker> createState() => _RgbPickerState();
}

class _RgbPickerState extends State<_RgbPicker> {
  late int value = widget.initial;
  late final input = TextEditingController(text: hexColor(value));
  int? get parsed {
    final code = input.text.trim().replaceFirst(RegExp('^#'), '');
    return RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(code)
        ? int.tryParse(code, radix: 16)
        : null;
  }

  void select(int rgb) => setState(() {
    value = rgb;
    input.text = hexColor(rgb);
  });
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  ColorDot(opaque(value), size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      key: const ValueKey('rgb-input'),
                      controller: input,
                      textCapitalization: TextCapitalization.characters,
                      autocorrect: false,
                      enableSuggestions: false,
                      inputFormatters: [LengthLimitingTextInputFormatter(7)],
                      decoration: InputDecoration(
                        labelText: '色值',
                        hintText: '#2455CE',
                        errorText: parsed == null ? '请输入六位色值' : null,
                      ),
                      onChanged: (_) => setState(() => value = parsed ?? value),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ColorSwatches(selected: value, onChanged: select),
              const SizedBox(height: 8),
              for (final (shift, label, ink) in const [
                (16, '红', Color(0xffbf4b40)),
                (8, '绿', Color(0xff26905e)),
                (0, '蓝', Color(0xff375dcc)),
              ])
                Row(
                  children: [
                    Text(label, style: theme.textTheme.titleSmall),
                    Expanded(
                      child: Slider(
                        activeColor: ink,
                        min: 0,
                        max: 255,
                        value: ((value >> shift) & 255).toDouble(),
                        onChanged: (v) => select(
                          (value & ~(255 << shift)) | (v.round() << shift),
                        ),
                      ),
                    ),
                    Text(
                      '${(value >> shift) & 255}'.padLeft(3),
                      style: const TextStyle(
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('apply-rgb'),
                  onPressed: parsed == null
                      ? null
                      : () => Navigator.pop(context, value),
                  child: const Text('使用此颜色'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<AreaStyle?> pickAreaStyle(
  BuildContext context,
  String title,
  AreaStyle original, {
  required ColorScheme scheme,
  required Object area,
  required WikiDesign design,
  required HomeLayout layout,
  bool accentOnly = false,
}) => showWikiSheet<AreaStyle>(
  context,
  (_) => _AreaPicker(title, original, scheme, accentOnly, area, design, layout),
);

class _AreaPicker extends StatefulWidget {
  const _AreaPicker(
    this.title,
    this.original,
    this.scheme,
    this.accentOnly,
    this.area,
    this.design,
    this.layout,
  );
  final Object area;
  final WikiDesign design;
  final HomeLayout layout;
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
    setState(() {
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
            StyleExample(
              design: widget.design.paint(widget.area, draft),
              layout: widget.layout,
              area: widget.area,
              title: widget.title,
              theme: theme.copyWith(
                colorScheme: c,
                scaffoldBackgroundColor: c.surface,
              ),
            ),
            const SizedBox(height: 18),
            Text('强调色', style: theme.textTheme.titleMedium),
            if (ColorZone.isExam(widget.area))
              BalancedText('用于考试时间和倒计时', style: theme.textTheme.bodySmall),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('默认强调色'),
                  selected: accent == null,
                  onSelected: (_) => setState(() => accent = null),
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
                          setState(() => mode = option);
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
                        onChanged: (v) => setState(() => strength = v.round()),
                      ),
                    ),
                    Text('$strength%'),
                  ],
                ),
            ],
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
