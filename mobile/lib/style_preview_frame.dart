import 'package:flutter/material.dart';

import 'wiki_style.dart';

class StylePreviewFrame extends StatelessWidget {
  const StylePreviewFrame({
    super.key,
    required this.theme,
    required this.design,
    required this.content,
    this.liveDock = false,
  });
  final ThemeData theme;
  final WikiDesign design;
  final WidgetBuilder content;
  final bool liveDock;
  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return WikiStyle(
      look: WikiStyle.of(context),
      design: design,
      child: Theme(
        data: theme,
        child: MediaQuery(
          data: media.copyWith(
            padding: EdgeInsets.zero,
            textScaler: TextScaler.noScaling,
            disableAnimations:
                media.disableAnimations || design.motion == MotionChoice.off,
          ),
          child: HeroMode(
            enabled: false,
            child: Material(
              color: theme.scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(24),
              clipBehavior: liveDock ? Clip.none : Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: LayoutBuilder(
                  builder: (context, bounds) {
                    // Keep a phone-width canvas even inside narrow pickers.
                    // A live lens must use the same logical dimensions as its
                    // hit region and its backdrop. Scale the clock only.
                    if (liveDock || bounds.maxWidth >= 348)
                      return content(context);
                    return FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(width: 348, child: content(context)),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
