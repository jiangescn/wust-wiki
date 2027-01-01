import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'wiki_motion.dart';
import 'wiki_style.dart';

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
