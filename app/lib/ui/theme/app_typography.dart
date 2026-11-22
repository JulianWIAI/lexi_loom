/// Typography scale for Lexi Loom.
///
/// Three font roles:
///   - **UI font**: system default (Roboto on Android, SF Pro on iOS).
///     Used for all body text, labels, and interactive controls.
///   - **Display serif** ([kFraunces]): Fraunces, a variable optical-size
///     serif.  Applied to headword cards, large kana display, and section
///     headings inside the dictionary.  License: OFL-1.1.
///   - **Kana font** ([kZenMaruGothic]): Zen Maru Gothic, kana-only subset
///     (67 KB) covering hiragana, katakana, and their phonetic extensions.
///     Kanji fall back to the system CJK font.  License: OFL-1.1.
///
/// The [AppTypography.textTheme] method returns a [TextTheme] where the
/// display and headline styles use Fraunces, and all other styles use the
/// Material default UI font.  Apply it via [ThemeData.textTheme].
///
/// Both font families are listed on the app's About page.
///
/// Architecture position: ui/theme layer — imported by [AppTheme].
library;

import 'package:flutter/material.dart';

// ── Font family name constants ────────────────────────────────────────────────

/// Family name for the Fraunces display serif (must match pubspec.yaml).
const String kFraunces = 'Fraunces';

/// Family name for the Zen Maru Gothic kana subset (must match pubspec.yaml).
const String kZenMaruGothic = 'ZenMaruGothic';

// ── TextTheme builder ─────────────────────────────────────────────────────────

/// Provides the app-wide [TextTheme] with Fraunces applied to display and
/// headline roles and the system UI font for all other roles.
abstract final class AppTypography {
  /// Returns a [TextTheme] derived from [base] (Material 3 defaults) with:
  ///   - [TextTheme.displayLarge] through [TextTheme.headlineSmall] using
  ///     [kFraunces] at their standard Material 3 sizes.
  ///   - All other styles inherit from [base] (system UI font).
  ///
  /// Call [ThemeData.copyWith(textTheme: AppTypography.textTheme(base))] when
  /// building [ThemeData] so that the system-font fallback chain remains intact.
  static TextTheme textTheme(TextTheme base) {
    // Helper: return the given style with the Fraunces family and optional
    // weight/style overrides while keeping every other property from [base].
    TextStyle serif(TextStyle? style) =>
        (style ?? const TextStyle()).copyWith(fontFamily: kFraunces);

    return base.copyWith(
      // Display styles — large kana / splash text, word-of-the-day headers.
      displayLarge: serif(base.displayLarge),
      displayMedium: serif(base.displayMedium),
      displaySmall: serif(base.displaySmall),
      // Headline styles — headword cards, section headers in word detail.
      headlineLarge: serif(base.headlineLarge),
      headlineMedium: serif(base.headlineMedium),
      headlineSmall: serif(base.headlineSmall),
      // All title / body / label styles stay on the UI (system) font.
    );
  }
}
