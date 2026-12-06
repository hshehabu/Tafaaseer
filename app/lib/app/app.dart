import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/l10n/app_language.dart';
import '../core/l10n/app_strings.dart';
import '../features/quran/presentation/pages/home_page.dart';
import '../features/settings/presentation/settings_providers.dart';
import 'startup/app_startup.dart';
import 'theme/app_theme.dart';

class TafaseerApp extends ConsumerStatefulWidget {
  const TafaseerApp({super.key});

  @override
  ConsumerState<TafaseerApp> createState() => _TafaseerAppState();
}

class _TafaseerAppState extends ConsumerState<TafaseerApp> {
  /// Every text comes from AppStrings, not from an inherited widget, so a new
  /// language rebuilds everything on screen (each page and sheet keeps its state).
  void _rebuildAll(Element element) {
    element.markNeedsBuild();
    element.visitChildren(_rebuildAll);
  }

  @override
  Widget build(BuildContext context) {
    final language = ref.watch(settingsProvider.select((s) => s.language)) ?? AppLanguage.ofPhone;
    if (language != AppLanguage.current) {
      AppLanguage.current = language;
      (context as Element).visitChildren(_rebuildAll);
    }
    final (light, dark, mode) = AppTheme.forPreference(ref.watch(settingsProvider.select((s) => s.theme)));
    return MaterialApp(
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      // Right to left in Arabic, left to right in English. The Quran and the tafsirs are always Arabic.
      locale: Locale(language.code),
      supportedLocales: [for (final l in AppLanguage.values) Locale(l.code)],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: light,
      darkTheme: dark,
      themeMode: mode,
      home: const StartupGate(child: HomePage()),
    );
  }
}
