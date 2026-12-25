import 'package:flutter/material.dart';

/// Keep the original text, copy value and accessibility label intact. When
/// a Chinese label ends in a one-character line, try a slightly narrower
/// measure without increasing the number of lines or shrinking the type.
class BalancedText extends StatelessWidget {
  const BalancedText(
    this.data, {
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.textScaler,
    this.strutStyle,
    super.key,
  });

  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextScaler? textScaler;
  final StrutStyle? strutStyle;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      data,
      style: style,
      textAlign: textAlign,
      textScaler: textScaler,
      maxLines: maxLines,
      overflow: overflow,
      strutStyle: strutStyle,
    );
    if (maxLines == 1 || data.length < 4 || data.contains('\n')) return text;
    final type = DefaultTextStyle.of(context).style.merge(style);
    final scale = textScaler ?? MediaQuery.textScalerOf(context);
    final em = scale.scale(type.fontSize ?? 14);
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        if (!width.isFinite ||
            width < 2 * em ||
            width > data.length * (em + 2)) {
          return text;
        }
        final measurer = TextPainter(
          text: TextSpan(text: data, style: type),
          textScaler: scale,
          locale: Localizations.maybeLocaleOf(context),
          textDirection: Directionality.of(context),
          strutStyle: strutStyle,
          maxLines: maxLines,
        );
        try {
          measurer.layout(maxWidth: width);
          if (measurer.didExceedMaxLines) return text;
          final lines = measurer.computeLineMetrics();
          if (lines.length < 2 || lines.last.width > em * 1.18) return text;
          final last = measurer.getLineBoundary(
            TextPosition(offset: data.length - 1),
          );
          if (data.substring(last.start, last.end).trim().length > 1)
            return text;
          final longest = lines.fold<double>(
            0,
            (x, line) => x > line.width ? x : line.width,
          );
          for (final reduction in [.32, .85, 1.45, 2.1]) {
            final target = (longest - reduction * em).floorToDouble();
            if (target < 2 * em) break;
            measurer.layout(maxWidth: target);
            final changed = measurer.computeLineMetrics();
            if (measurer.didExceedMaxLines || changed.length > lines.length)
              break;
            if (changed.last.width <= em * 1.18) continue;
            return Align(
              alignment: textAlign == TextAlign.center
                  ? Alignment.center
                  : AlignmentDirectional.centerStart,
              widthFactor: 1,
              heightFactor: 1,
              child: SizedBox(width: target, child: text),
            );
          }
          return text;
        } finally {
          measurer.dispose();
        }
      },
    );
  }
}
