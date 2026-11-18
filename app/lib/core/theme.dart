/// Material 3 theme definitions for Lexi Loom.
///
/// Exports [AppTheme.light] and [AppTheme.dark], both derived from a single
/// seed color so the palette is consistent across modes. Widgets must never
/// use hard-coded colors; always pull values from [Theme.of(context).colorScheme].
///
/// Architecture position: core layer — imported by app.dart.
library;

import 'package:flutter/material.dart';

/// Seed color used to generate the Material 3 color scheme.
///
/// A warm teal that feels calm and readable — suitable for extended reading
/// sessions. Change this single constant to retheme the entire app.
const Color _kSeedColor = Color(0xFF007A7A);

/// Provides [ThemeData] instances for light and dark modes.
///
/// Both themes share the same seed color and use Material 3.
abstract final class AppTheme {
  /// Light [ThemeData] generated from [_kSeedColor].
  static ThemeData get light => ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: _kSeedColor,
      brightness: Brightness.light,
    ),
  );

  /// Dark [ThemeData] generated from [_kSeedColor].
  static ThemeData get dark => ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: _kSeedColor,
      brightness: Brightness.dark,
    ),
  );
}
