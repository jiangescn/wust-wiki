import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'delayed_loading.dart';
import 'expressive.dart';
import 'wiki_motion.dart';

class ArticleReader extends StatefulWidget {
  final String path;
  final ValueChanged<String> open;
  const ArticleReader({required this.path, required this.open, super.key});
  @override
  State<ArticleReader> createState() => _ReaderState();
}

class _ReaderState extends State<ArticleReader> {
  MethodChannel? channel;
  bool? dark;
  bool presenting = false, ready = false, failed = false;
  bool get entered => ModalRoute.of(context)?.animation?.isCompleted ?? true;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextDark = Theme.of(context).brightness == Brightness.dark;
    if (ready && WikiMotion.reduced(context)) {
      channel?.invokeMethod('reduceMotion');
    }
    if (dark != null && dark != nextDark)
      channel?.invokeMethod('theme', nextDark);
    dark = nextDark;
  }

  @override
  void dispose() {
    channel?.setMethodCallHandler(null);
    super.dispose();
  }

  Map<String, bool> get preferences => {
    'dark': dark!,
    'reduce': WikiMotion.reduced(context),
  };

  Future<void> connect(int id) async {
    final ch = MethodChannel('wiki/article/$id');
    channel = ch;
    ch.setMethodCallHandler((call) async {
      if (!mounted) return;
      if (call.method == 'open') {
        if (entered &&
            ready &&
            !failed &&
            ModalRoute.of(context)?.isCurrent == true) {
          widget.open(call.arguments as String);
        }
      } else if (call.method == 'prepared' && !failed && !presenting) {
        presenting = true;
        await ch.invokeMethod('playText', WikiMotion.reduced(context));
      } else if (call.method == 'ready' && presenting && !failed && !ready) {
        setState(() => ready = true);
      } else if (call.method == 'error') {
        setState(() {
          presenting = false;
          failed = true;
          ready = false;
        });
      }
    });
    await ch.invokeMethod('start', preferences);
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      // Prepare the first WebView frame while the existing page slides in.
      // Keep gestures and accessibility focus on the route until it settles.
      AnimatedBuilder(
        animation:
            ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation,
        builder: (context, child) => IgnorePointer(
          ignoring: !ready || !entered,
          child: ExcludeSemantics(excluding: !ready || !entered, child: child),
        ),
        child: AndroidView(
          viewType: 'wiki/article',
          creationParamsCodec: const StandardMessageCodec(),
          creationParams: {'path': widget.path, 'dark': dark},
          onPlatformViewCreated: connect,
        ),
      ),
      if (failed)
        ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: Center(
            child: TextButton(
              onPressed: () {
                setState(() => failed = false);
                channel?.invokeMethod('retry', preferences);
              },
              child: const Text('重新加载正文'),
            ),
          ),
        )
      else if (!ready)
        // Blend into the page during the transition, keeping an unpainted
        // WebView texture out of sight. Most offline reads need no indicator.
        ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: DelayedLoading(
            delay: const Duration(seconds: 1),
            child: Center(
              child: Semantics(
                liveRegion: true,
                label: '正在加载正文',
                excludeSemantics: true,
                child: const ExpressiveLoader(size: 28),
              ),
            ),
          ),
        ),
    ],
  );
}
