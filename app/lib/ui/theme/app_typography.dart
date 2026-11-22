/// Typography scale for Lexi Loom.
///
/// Three font roles:
///   - **UI font** ([kPlusJakartaSans]): Plus Jakarta Sans (OFL-1.1), a
///     geometric humanist sans-serif.  Applied to all title, body, and label
///     styles.  Weights Regular (400), Medium (500), SemiBold (600), Bold (700)
///     are bundled as assets.
///   - **Display serif** ([kFraunces]): Fraunces (OFL-1.1), a variable
///     optical-size serif.  Applied to headword cards, large kana display, and
///     section headings inside the dictionary.
///   - **Kana font** ([kZenMaruGothic]): Zen Maru Gothic (OFL-1.1), kana-only
///     subset (67 KB) covering hiragana, katakana, and their phonetic
///     extensions.  Kanji fall back to the system CJK font.
///
/// No fonts are downloaded at runtime: all three are declared as assets in
/// pubspec.yaml and bundled with the APK.  OFL license texts are stored in
/// assets/fonts/licenses/ and registered via [LicenseRegistry] in
/// font_licenses.dart.
///
/// Architecture position: ui/theme layer — imported by [AppTheme].
library;

import 'package:flutter/material.dart';

// ── Font family name constants ────────────────────────────────────────────────

/// Family name for the Plus Jakarta Sans UI font (must match pubspec.yaml).
const String kPlusJakartaSans = 'PlusJakartaSans';

/// Family name for the Fraunces display serif (must match pubspec.yaml).
const String kFraunces = 'Fraunces';

/// Family name for the Zen Maru Gothic kana subset (must match pubspec.yaml).
const String kZenMaruGothic = 'ZenMaruGothic';

// ── TextTheme builder ─────────────────────────────────────────────────────────

/// Provides the app-wide [TextTheme] with per-role font assignments:
///   - display / headline → [kFraunces]
///   - title / body / label → [kPlusJakartaSans]
///   - kana text → apply [kZenMaruGothic] via [TextStyle.copyWith] at the
///     call site (not in the theme, because it must only wrap kana characters).
abstract final class AppTypography {
  /// Returns a [TextTheme] derived from [base] (Material 3 defaults) with
  /// Fraunces on display/headline roles and Plus Jakarta Sans on all other
  /// roles.
  ///
  /// Call [ThemeData.copyWith(textTheme: AppTypography.textTheme(base))] when
  /// building [ThemeData].
  static TextTheme textTheme(TextTheme base) {
    TextStyle serif(TextStyle? s) =>
        (s ?? const TextStyle()).copyWith(fontFamily: kFraunces);
    TextStyle sans(TextStyle? s) =>
        (s ?? const TextStyle()).copyWith(fontFamily: kPlusJakartaSans);

    return base.copyWith(
      // Display — large kana / splash text, word-of-the-day headers.
      displayLarge: serif(base.displayLarge),
      displayMedium: serif(base.displayMedium),
      displaySmall: serif(base.displaySmall),
      // Headline — headword cards, section headers in word detail.
      headlineLarge: serif(base.headlineLarge),
      headlineMedium: serif(base.headlineMedium),
      headlineSmall: serif(base.headlineSmall),
      // Title / body / label — UI chrome, settings, navigation.
      titleLarge: sans(base.titleLarge),
      titleMedium: sans(base.titleMedium),
      titleSmall: sans(base.titleSmall),
      bodyLarge: sans(base.bodyLarge),
      bodyMedium: sans(base.bodyMedium),
      bodySmall: sans(base.bodySmall),
      labelLarge: sans(base.labelLarge),
      labelMedium: sans(base.labelMedium),
      labelSmall: sans(base.labelSmall),
    );
  }
}
