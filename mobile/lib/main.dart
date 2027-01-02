import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'dashboard/dashboard.dart';
import 'expressive.dart';
import 'foundation/debug_probe.dart';
import 'foundation/system_probe.dart';
import 'navigation_catalog.dart';
import 'wiki_page.dart' show wikiTransitionsFor;
import 'wiki_popup_menu.dart';
import 'wiki_settings.dart';
import 'wiki_style.dart';

export 'dashboard/dashboard.dart' show Dashboard;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final route = WidgetsBinding.instance.platformDispatcher.defaultRouteName;
  if (kDebugMode && route.startsWith('/foundation-auth-probe/')) {
    runApp(
      route.endsWith('/files')
          ? FoundationSystemProbe()
          : FoundationAuthProbe(route.split('/').last),
    );
  } else {
    runApp(const WikiApp());
  }
}

class WikiApp extends StatefulWidget {
  const WikiApp({this.now = DateTime.now, super.key});
  final DateTime Function() now;
  ThemeData theme(Brightness brightness, {Color? systemSeed}) =>
      expressiveTheme(brightness, systemSeed: systemSeed);

  @override
  State<WikiApp> createState() => _WikiAppState();
}

class _WikiAppState extends State<WikiApp> {
  final appearance = WikiAppearance();
  late final Future<void> _restoredAppearance;

  @override
  void initState() {
    super.initState();
    // Retain the Android launch surface until the saved theme is known.
    final binding = WidgetsBinding.instance;
    binding.deferFirstFrame();
    _restoredAppearance = appearance.restore().whenComplete(
      binding.allowFirstFrame,
    );
  }

  @override
  void dispose() {
    appearance.dispose();
    super.dispose();
  }

  ThemeData theme(Brightness brightness) {
    final design = appearance.design;
    final theme = appearance.classicStyle
        ? classicTheme(brightness, customSeed: appearance.personalSeed)
        : widget.theme(brightness, systemSeed: appearance.seed);
    final base =
        appearance.classicStyle &&
            design.transitions.forScene(MotionScene.pages) ==
                PageEffect.automatic &&
            !appearance.motionOff &&
            design.transitions.speed == 1
        ? theme
        : theme.copyWith(
            pageTransitionsTheme: wikiTransitionsFor(
              design,
              disabled: appearance.motionOff,
            ),
          );
    final bar = design.resolve(
      ColorZone.appBar,
      base.colorScheme,
      fill: base.scaffoldBackgroundColor,
    );
    if (!bar.changed) return base;
    return base.copyWith(
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: bar.fill,
        foregroundColor: bar.ink,
        iconTheme: IconThemeData(color: bar.ink),
        actionsIconTheme: IconThemeData(
          color: bar.accentChanged ? bar.emphasis : bar.ink,
        ),
        titleTextStyle: base.appBarTheme.titleTextStyle?.copyWith(
          color: bar.ink,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _restoredAppearance,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const SizedBox.shrink();
      }
      return ListenableBuilder(
        listenable: appearance,
        child: Dashboard(
          now: widget.now,
          appearance: appearance,
          initialTab: appearance.openScheduleOnLaunch
              ? WikiTab.schedule
              : WikiTab.home,
        ),
        builder: (context, home) => MaterialApp(
          title: 'WUST Wiki',
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('zh', 'CN')],
          debugShowCheckedModeBanner: false,
          theme: theme(Brightness.light),
          darkTheme: theme(Brightness.dark),
          themeMode: appearance.theme,
          themeAnimationDuration:
              !appearance.animatePalette || appearance.motionOff
              ? Duration.zero
              : const Duration(milliseconds: 160),
          builder: (context, child) {
            final media = MediaQuery.of(context);
            return WikiStyle(
              look: appearance.look,
              design: appearance.design,
              child: MediaQuery(
                data: appearance.motionOff
                    ? media.copyWith(disableAnimations: true)
                    : media,
                child: WikiPopupHost(child: child!),
              ),
            );
          },
          home: home,
        ),
      );
    },
  );
}
