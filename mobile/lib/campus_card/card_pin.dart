import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../balanced_text.dart';
import '../wiki_motion.dart';
import '../wiki_style.dart';
import 'access.dart';

/// One editable value keeps hardware input, accessibility and the keypad in
/// sync. Six independent text fields would split backspace and paste events.
class CardPinInput extends StatefulWidget {
  const CardPinInput({
    required this.controller,
    required this.enabled,
    required this.tones,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final bool enabled;
  final AreaColors tones;
  final VoidCallback onSubmit;

  @override
  State<CardPinInput> createState() => _CardPinState();
}

class _CardPinState extends State<CardPinInput> {
  final _focus = FocusNode();
  bool _visible = false;
  ModalRoute<bool>? _sheet;
  bool _opening = false;

  @override
  void dispose() {
    _focus.dispose();
    // A school identity change may remove the form while the sheet is up.
    final route = _sheet;
    if (route != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) route.navigator?.removeRoute(route);
      });
    }
    super.dispose();
  }

  @override
  void didUpdateWidget(CardPinInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) _visible = false;
  }

  static final _format = TextInputFormatter.withFunction((oldValue, next) {
    final text = next.text.toUpperCase();
    if (text.length > cardPinLength || !RegExp(r'^[0-9X]*$').hasMatch(text)) {
      return oldValue;
    }
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  });

  Future<void> _open() async {
    if (!widget.enabled || _opening) return;
    _opening = true;
    if (_visible) setState(() => _visible = false);
    _focus.unfocus();
    try {
      final submit = await showWikiSheet<bool>(context, (context) {
        _sheet = ModalRoute.of<bool>(context);
        if (!mounted) return const SizedBox.shrink();
        return _PinPad(controller: widget.controller, tones: widget.tones);
      });
      if (mounted &&
          widget.enabled &&
          submit == true &&
          widget.controller.text.length == cardPinLength) {
        widget.onSubmit();
      }
    } finally {
      _sheet = null;
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: widget.controller,
    builder: (context, value, _) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: BalancedText(
                  '一卡通密码',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: _visible ? '隐藏密码' : '显示密码',
                color: widget.tones.muted,
                icon: Icon(
                  _visible
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
                onPressed: widget.enabled
                    ? () => setState(() => _visible = !_visible)
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 56,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _PinCells(
                  input: value.text,
                  visible: _visible,
                  tones: widget.tones,
                ),
                // Keep one real field for hardware input and accessibility. The
                // visible boxes are presentation only and never speak the PIN.
                Semantics(
                  label: '六位一卡通密码',
                  hint: '点按打开密码键盘',
                  child: Opacity(
                    opacity: 0,
                    alwaysIncludeSemantics: true,
                    child: TextField(
                      key: const ValueKey('card-pin-field'),
                      controller: widget.controller,
                      focusNode: _focus,
                      enabled: widget.enabled,
                      obscureText: true,
                      enableInteractiveSelection: false,
                      showCursor: false,
                      autocorrect: false,
                      enableSuggestions: false,
                      enableIMEPersonalizedLearning: false,
                      keyboardType: TextInputType.none,
                      textInputAction: TextInputAction.done,
                      inputFormatters: [_format],
                      decoration: null,
                      onSubmitted: (value) {
                        if (widget.enabled && value.length == cardPinLength)
                          widget.onSubmit();
                      },
                      onTap: _open,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _PinCells extends StatelessWidget {
  const _PinCells({
    required this.input,
    required this.tones,
    required this.visible,
    this.sheet = false,
  });
  final String input;
  final AreaColors tones;
  final bool visible, sheet;
  @override
  Widget build(BuildContext context) {
    final prefix = sheet ? 'card-sheet' : 'card-pin';
    final style = Theme.of(context).textTheme.titleLarge;
    final duration = WikiMotion.reduced(context)
        ? Duration.zero
        : WikiMotion.contact;
    final design = context.design;
    return ExcludeSemantics(
      child: Row(
        children: [
          for (int i = 0; i < cardPinLength; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: AnimatedContainer(
                key: ValueKey('$prefix-slot-$i'),
                duration: duration,
                decoration: BoxDecoration(
                  color: input.length > i
                      ? tones.tint
                      : Color.alphaBlend(
                          tones.ink.withValues(alpha: .055),
                          tones.fill,
                        ),
                  borderRadius: BorderRadius.circular(design.corner(13)),
                  border: Border.all(
                    width: 2,
                    color: i == input.length
                        ? tones.emphasis
                        : Colors.transparent,
                  ),
                ),
                alignment: Alignment.center,
                child: i >= input.length
                    ? null
                    : (visible || input[i] == 'X')
                    ? FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          input[i],
                          key: ValueKey('$prefix-digit-$i'),
                          style: style?.copyWith(
                            color: tones.onTint,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    : Icon(
                        Icons.circle,
                        key: ValueKey('$prefix-mask-$i'),
                        size: 11,
                        color: tones.onTint,
                      ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PinPad extends StatefulWidget {
  const _PinPad({required this.controller, required this.tones});
  final TextEditingController controller;
  final AreaColors tones;
  @override
  State<_PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<_PinPad> {
  bool _visible = false;
  void _key(String key) {
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final current = widget.controller.text;
    final erase = key == 'backspace';
    if (erase ? current.isEmpty : current.length >= cardPinLength) return;
    final next = erase
        ? current.substring(0, current.length - 1)
        : current + key;
    widget.controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
  }

  Widget _button(BuildContext context, String key, String input) {
    final erase = key == 'backspace', tones = widget.tones;
    final disabled = (erase ? input.isEmpty : input.length == cardPinLength);
    final special = key == 'X' || erase;
    return Expanded(
      child: TextButton(
        key: ValueKey('card-pin-key-$key'),
        style: TextButton.styleFrom(
          foregroundColor: special ? tones.onTint : tones.ink,
          disabledForegroundColor: tones.muted,
          backgroundColor: special
              ? tones.tint
              : Color.alphaBlend(tones.ink.withValues(alpha: .045), tones.fill),
          minimumSize: Size.zero,
          padding: const EdgeInsets.symmetric(vertical: 5),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(context.design.corner(18)),
          ),
          textStyle: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        onPressed: disabled ? null : () => _key(key),
        onLongPress: erase && !disabled ? widget.controller.clear : null,
        child: erase
            ? const Icon(
                Icons.backspace_outlined,
                semanticLabel: '退格',
                size: 23,
              )
            : FittedBox(fit: BoxFit.scaleDown, child: Text(key)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tones = widget.tones;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 8),
      child: LayoutBuilder(
        builder: (context, c) {
          // On short displays keep every key visible without scrolling.
          final side = c.maxHeight < 390 && c.maxWidth >= 480;
          final height = side
              ? math.min(260.0, c.maxHeight)
              : math.min(398.0, c.maxHeight);
          final gap = height < 320 ? 4.0 : 8.0;
          return SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: ValueListenableBuilder(
                valueListenable: widget.controller,
                builder: (context, value, _) {
                  const keys = [
                    '1',
                    '2',
                    '3',
                    '4',
                    '5',
                    '6',
                    '7',
                    '8',
                    '9',
                    'X',
                    '0',
                    'backspace',
                  ];
                  final full = value.text.length == cardPinLength;
                  final header = Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '一卡通密码',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: _visible ? '隐藏密码' : '显示密码',
                        onPressed: () => setState(() => _visible = !_visible),
                        icon: Icon(
                          _visible
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                      ),
                      if (!side) const SizedBox(width: 4),
                      FilledButton(
                        key: const ValueKey('card-pin-confirm'),
                        onPressed: full
                            ? () => Navigator.of(context).pop(true)
                            : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: tones.accentChanged
                              ? tones.accent
                              : null,
                          foregroundColor: tones.accentChanged
                              ? tones.onAccent
                              : null,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                        ),
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('登录'),
                        ),
                      ),
                    ],
                  );
                  final cells = Semantics(
                    label: '已输入 ${value.text.length} 位，共 6 位',
                    liveRegion: true,
                    child: SizedBox(
                      height: height < 320 ? 44 : 54,
                      child: _PinCells(
                        input: value.text,
                        visible: _visible,
                        tones: tones,
                        sheet: true,
                      ),
                    ),
                  );
                  final pad = Column(
                    children: [
                      for (int row = 0; row < 4; row++) ...[
                        if (row > 0) SizedBox(height: gap),
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (int col = 0; col < 3; col++) ...[
                                if (col > 0) const SizedBox(width: 8),
                                _button(
                                  context,
                                  keys[row * 3 + col],
                                  value.text,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  );
                  if (side)
                    return Row(
                      children: [
                        Expanded(
                          flex: 4,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              header,
                              SizedBox(height: gap),
                              cells,
                            ],
                          ),
                        ),
                        const SizedBox(width: 18),
                        Expanded(flex: 5, child: pad),
                      ],
                    );
                  return Column(
                    children: [
                      header,
                      SizedBox(height: gap),
                      cells,
                      SizedBox(height: gap + 4),
                      Expanded(child: pad),
                    ],
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}
