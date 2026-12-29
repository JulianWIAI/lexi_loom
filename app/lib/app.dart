/// Root widget of the Lexi Loom application.
///
/// [LexiLoomApp] builds a [MaterialApp.router] with:
///   - Material 3 light and dark [ThemeData] from core/theme.dart.
///   - Font scale applied via [MediaQuery.textScaler] so every widget in the
///     tree respects the user's chosen scale without individual overrides.
///   - go_router configuration from core/router.dart.
///   - Flutter gen-l10n localization delegates from lib/l10n/.
///   - Live reactions to [themeModeProvider] and [fontScaleProvider] so
///     changing either setting rebuilds only the shell, not the entire widget
///     tree unnecessarily.
///
/// Architecture position: main.dart → app.dart → features/
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/app_media_query.dart';
import 'core/router.dart';
import 'core/theme.dart';
import 'data/settings_providers.dart';
import 'features/learn/daily_study_tracker.dart';
import 'l10n/app_localizations.dart';

/// Root widget of the application.
///
/// Reads [themeModeProvider] and [fontScaleProvider] from Riverpod so that
/// changing either setting in [SettingsScreen] is reflected immediately
/// across the entire app.
class LexiLoomApp extends ConsumerWidget {
  /// Creates the root application widget.
  const LexiLoomApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // These providers load from SharedPreferences on first read; until they
    // resolve the defaults (ThemeMode.system, scale 1.0) are used so the app
    // starts visually clean with no flash of wrong theme.
    final ThemeMode themeMode =
        ref.watch(themeModeProvider).asData?.value ?? ThemeMode.system;
    final double fontScale = ref.watch(fontScaleProvider).asData?.value ?? 1.0;

    return AppMediaQuery(
      // Apply the user's font scale to every widget in the tree while keeping
      // window insets live (see AppMediaQuery).
      fontScale: fontScale,
      child: DailyStudyTracker(
        child: MaterialApp.router(
          title: 'Lexi Loom',
          debugShowCheckedModeBanner: false,

          // Material 3 themes derived from the single seed color in core/theme.dart.
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeMode,

          // go_router handles all routing including the splash → browse transition.
          routerConfig: appRouter,

          // gen-l10n localization delegates; app_en.arb is the template.
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
  }
}
