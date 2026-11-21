/// Material 3 [ThemeData] for Lexi Loom.
///
/// [AppTheme.light] and [AppTheme.dark] build an explicit [ColorScheme] from
/// the named constants in [app_colors.dart] — not from a single seed — so
/// every token is deliberate and contrast-verified.  Widgets must never use
/// hard-coded colors; always pull values from [Theme.of(context).colorScheme].
///
/// Architecture position: ui/theme layer — imported by app.dart.
library;

import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Provides [ThemeData] instances for light and dark modes.
///
/// Both themes share the same palette from [app_colors.dart].
abstract final class AppTheme {
  /// Light [ThemeData] with an explicitly constructed [ColorScheme].
  static ThemeData get light => ThemeData(
    useMaterial3: true,
    colorScheme: const ColorScheme(
      brightness: Brightness.light,
      primary: lightPrimary,
      onPrimary: lightOnPrimary,
      primaryContainer: lightPrimaryContainer,
      onPrimaryContainer: lightOnPrimaryContainer,
      secondary: lightSecondary,
      onSecondary: lightOnSecondary,
      secondaryContainer: lightSecondaryContainer,
      onSecondaryContainer: lightOnSecondaryContainer,
      // No distinct tertiary in this palette — reuse the secondary container.
      tertiary: lightSecondary,
      onTertiary: lightOnSecondary,
      tertiaryContainer: lightSecondaryContainer,
      onTertiaryContainer: lightOnSecondaryContainer,
      error: lightError,
      onError: lightOnError,
      errorContainer: lightErrorContainer,
      onErrorContainer: lightOnErrorContainer,
      surface: lightSurface,
      onSurface: lightOnSurface,
      surfaceContainerHighest: lightSurfaceVariant,
      onSurfaceVariant: lightOnSurfaceVariant,
      outline: lightOutline,
      outlineVariant: lightOutline,
      shadow: Color(0xFF000000),
      scrim: Color(0xFF000000),
      inverseSurface: Color(0xFF313033),
      onInverseSurface: Color(0xFFF4EFF4),
      inversePrimary: darkPrimary,
      surfaceTint: lightPrimary,
    ),
  );

  /// Dark [ThemeData] with an explicitly constructed [ColorScheme].
  static ThemeData get dark => ThemeData(
    useMaterial3: true,
    colorScheme: const ColorScheme(
      brightness: Brightness.dark,
      primary: darkPrimary,
      onPrimary: darkOnPrimary,
      primaryContainer: darkPrimaryContainer,
      onPrimaryContainer: darkOnPrimaryContainer,
      secondary: darkSecondary,
      onSecondary: darkOnSecondary,
      secondaryContainer: darkSecondaryContainer,
      onSecondaryContainer: darkOnSecondaryContainer,
      tertiary: darkSecondary,
      onTertiary: darkOnSecondary,
      tertiaryContainer: darkSecondaryContainer,
      onTertiaryContainer: darkOnSecondaryContainer,
      error: darkError,
      onError: darkOnError,
      errorContainer: darkErrorContainer,
      onErrorContainer: darkOnErrorContainer,
      surface: darkSurface,
      onSurface: darkOnSurface,
      surfaceContainerHighest: darkSurfaceVariant,
      onSurfaceVariant: darkOnSurfaceVariant,
      outline: darkOutline,
      outlineVariant: darkOutline,
      shadow: Color(0xFF000000),
      scrim: Color(0xFF000000),
      inverseSurface: lightSurface,
      onInverseSurface: lightOnSurface,
      inversePrimary: lightPrimary,
      surfaceTint: darkPrimary,
    ),
  );
}
