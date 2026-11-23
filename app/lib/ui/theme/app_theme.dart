/// Material 3 [ThemeData] for Lexi Loom — paper (light) and night loom (dark).
///
/// ## Paper theme (light)
/// Warm cream surfaces (#FBF6EC / #FFFBF4) with emerald-ink primary
/// (#0E5A45) and ember-orange accent (#F26B2A).  Evokes physical language
/// study materials: paper, ink, a wooden desk.
///
/// ## Night loom theme (dark)
/// Very dark emerald-tinted surfaces (#0D1510) so the app is comfortable for
/// late-night study without the harshness of pure black.  Primary lightens
/// to #4CAE88 to maintain contrast on the dark canvas.
///
/// ## Typography
/// Display and headline roles use the Fraunces optical-size serif (bundled,
/// OFL-1.1).  All other roles use the system UI font (Roboto on Android).
/// Kana text uses [kZenMaruGothic] where applied directly in widgets.
///
/// ## Elevation
/// Material 3 tinted elevation is used throughout — [ColorScheme.surfaceTint]
/// is set to the primary brand color so elevated cards pick up a warm
/// green tint instead of grey.  No hard shadows on interactive surfaces.
///
/// Architecture position: ui/theme layer — imported via core/theme.dart.
library;

import 'package:flutter/material.dart';

import 'app_color_extension.dart';
import 'app_colors.dart';
import 'app_typography.dart';

/// Provides the [light] (paper) and [dark] (night loom) [ThemeData] instances.
abstract final class AppTheme {
  /// Light "paper" [ThemeData].
  static ThemeData get light {
    final ColorScheme cs = const ColorScheme(
      brightness: Brightness.light,
      // ── Primary (emerald) ──────────────────────────────────────────────────
      primary: lightPrimary,
      onPrimary: lightOnPrimary,
      primaryContainer: lightPrimaryContainer,
      onPrimaryContainer: lightOnPrimaryContainer,
      // ── Secondary (ember orange) ───────────────────────────────────────────
      secondary: lightSecondary,
      onSecondary: lightOnSecondary,
      secondaryContainer: lightSecondaryContainer,
      onSecondaryContainer: lightOnSecondaryContainer,
      // No distinct tertiary — reuse secondary palette so the accent family
      // stays consistent.
      tertiary: lightSecondary,
      onTertiary: lightOnSecondary,
      tertiaryContainer: lightSecondaryContainer,
      onTertiaryContainer: lightOnSecondaryContainer,
      // ── Error (garnet) ─────────────────────────────────────────────────────
      error: lightError,
      onError: lightOnError,
      errorContainer: lightErrorContainer,
      onErrorContainer: lightOnErrorContainer,
      // ── Surfaces (cream paper) ─────────────────────────────────────────────
      surface: lightSurface,
      onSurface: lightInk,
      surfaceContainerHighest: lightSurfaceVariant,
      onSurfaceVariant: lightOnSurfaceVariant,
      // ── Outline / divider ──────────────────────────────────────────────────
      outline: lightOutline,
      outlineVariant: lightOutline,
      // ── Utility ────────────────────────────────────────────────────────────
      shadow: Color(0xFF000000),
      scrim: Color(0xFF000000),
      inverseSurface: Color(0xFF313030),
      onInverseSurface: Color(0xFFF4EDE4),
      inversePrimary: darkPrimary,
      // surfaceTint drives Material 3's tinted-elevation layers.
      surfaceTint: lightPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      scaffoldBackgroundColor: lightBackground,
      textTheme: AppTypography.textTheme(
        ThemeData(useMaterial3: true, colorScheme: cs).textTheme,
      ),
      // Disable the Material 3 tinted-elevation effect on AppBars so the bar
      // stays the same cream color whether or not the user has scrolled.
      // Individual AppBars in feature screens do not need a surfaceTint override.
      appBarTheme: const AppBarTheme(surfaceTintColor: Colors.transparent),
      extensions: const <ThemeExtension<dynamic>>[AppColorExtension.light],
    );
  }

  /// Dark "night loom" [ThemeData].
  static ThemeData get dark {
    final ColorScheme cs = const ColorScheme(
      brightness: Brightness.dark,
      // ── Primary (lighter emerald for dark canvas) ──────────────────────────
      primary: darkPrimary,
      onPrimary: darkOnPrimary,
      primaryContainer: darkPrimaryContainer,
      onPrimaryContainer: darkOnPrimaryContainer,
      // ── Secondary (lighter ember for dark canvas) ──────────────────────────
      secondary: darkSecondary,
      onSecondary: darkOnSecondary,
      secondaryContainer: darkSecondaryContainer,
      onSecondaryContainer: darkOnSecondaryContainer,
      tertiary: darkSecondary,
      onTertiary: darkOnSecondary,
      tertiaryContainer: darkSecondaryContainer,
      onTertiaryContainer: darkOnSecondaryContainer,
      // ── Error (lighter garnet for dark canvas) ─────────────────────────────
      error: darkError,
      onError: darkOnError,
      errorContainer: darkErrorContainer,
      onErrorContainer: darkOnErrorContainer,
      // ── Surfaces (deep dark emerald-black) ────────────────────────────────
      surface: darkSurface,
      onSurface: darkInk,
      surfaceContainerHighest: darkSurfaceVariant,
      onSurfaceVariant: darkOnSurfaceVariant,
      // ── Outline / divider ──────────────────────────────────────────────────
      outline: darkOutline,
      outlineVariant: darkOutline,
      // ── Utility ────────────────────────────────────────────────────────────
      shadow: Color(0xFF000000),
      scrim: Color(0xFF000000),
      inverseSurface: lightSurface,
      onInverseSurface: lightInk,
      inversePrimary: lightPrimary,
      // surfaceTint: emerald tint on elevated dark cards.
      surfaceTint: darkPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      scaffoldBackgroundColor: darkSurface,
      textTheme: AppTypography.textTheme(
        ThemeData(useMaterial3: true, colorScheme: cs).textTheme,
      ),
      appBarTheme: const AppBarTheme(surfaceTintColor: Colors.transparent),
      extensions: const <ThemeExtension<dynamic>>[AppColorExtension.dark],
    );
  }
}
