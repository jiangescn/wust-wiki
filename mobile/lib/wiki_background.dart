import 'package:flutter/widgets.dart';

import 'wiki_style.dart';

/// Paint inside each opaque tab plane so the photo stays fixed as content
/// scrolls. A shared MemoryImage key lets the tabs reuse one decoded bitmap.
class WikiBackgroundSurface extends StatelessWidget {
  const WikiBackgroundSurface({required this.child, this.radius, super.key});

  final Widget child;
  final BorderRadius? radius;

  @override
  Widget build(BuildContext context) {
    final photo = context.design.background;
    final visible = photo != null && !MediaQuery.highContrastOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        image: visible
            ? DecorationImage(
                image: MemoryImage(photo.bytes),
                fit: BoxFit.cover,
                opacity: photo.opacity / 100,
                // If a local file is damaged the original surface still works.
                onError: (_, _) {},
              )
            : null,
      ),
      child: child,
    );
  }
}
