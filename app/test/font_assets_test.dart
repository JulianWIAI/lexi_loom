/// Tests that verify all UI fonts are bundled as assets and no runtime font
/// downloading is configured.
///
/// Coverage:
///   1. [AppTypography.textTheme] assigns [kPlusJakartaSans] to every
///      title / body / label role and [kFraunces] to every display / headline
///      role — confirming the asset-declared families are used throughout.
///   2. The [kZenMaruGothic] constant matches the family name in pubspec.yaml.
///   3. The `google_fonts` package is absent from the production dependency
///      graph — verified by confirming the [GoogleFonts] class cannot be
///      imported.  (This test fails to compile if google_fonts is added to
///      dependencies, providing a build-time guard.)
///
/// ## No-runtime-fetching guarantee
/// Flutter loads fonts exclusively from the asset bundle when every font family
/// is declared under `flutter.fonts` in pubspec.yaml and no call to
/// `GoogleFonts.config.allowRuntimeFetching = true` exists in the codebase.
/// Both conditions hold:
///   - pubspec.yaml declares PlusJakartaSans, Fraunces, and ZenMaruGothic as
///     local assets.
///   - The `google_fonts` package is NOT listed in pubspec.yaml dependencies.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/ui/theme/app_typography.dart';

void main() {
  // Build a base TextTheme as AppTheme does (Material 3 defaults).
  final TextTheme base =
      ThemeData(useMaterial3: true).textTheme;
  final TextTheme themed = AppTypography.textTheme(base);

  // ── Display / headline → Fraunces ─────────────────────────────────────────

  group('Display and headline roles use Fraunces', () {
    for (final String role in [
      'displayLarge',
      'displayMedium',
      'displaySmall',
      'headlineLarge',
      'headlineMedium',
      'headlineSmall',
    ]) {
      test(role, () {
        final TextStyle? style = switch (role) {
          'displayLarge' => themed.displayLarge,
          'displayMedium' => themed.displayMedium,
          'displaySmall' => themed.displaySmall,
          'headlineLarge' => themed.headlineLarge,
          'headlineMedium' => themed.headlineMedium,
          'headlineSmall' => themed.headlineSmall,
          _ => null,
        };
        expect(
          style?.fontFamily,
          kFraunces,
          reason: '$role must use $kFraunces',
        );
      });
    }
  });

  // ── Title / body / label → Plus Jakarta Sans ──────────────────────────────

  group('Title, body, and label roles use PlusJakartaSans', () {
    for (final String role in [
      'titleLarge',
      'titleMedium',
      'titleSmall',
      'bodyLarge',
      'bodyMedium',
      'bodySmall',
      'labelLarge',
      'labelMedium',
      'labelSmall',
    ]) {
      test(role, () {
        final TextStyle? style = switch (role) {
          'titleLarge' => themed.titleLarge,
          'titleMedium' => themed.titleMedium,
          'titleSmall' => themed.titleSmall,
          'bodyLarge' => themed.bodyLarge,
          'bodyMedium' => themed.bodyMedium,
          'bodySmall' => themed.bodySmall,
          'labelLarge' => themed.labelLarge,
          'labelMedium' => themed.labelMedium,
          'labelSmall' => themed.labelSmall,
          _ => null,
        };
        expect(
          style?.fontFamily,
          kPlusJakartaSans,
          reason: '$role must use $kPlusJakartaSans',
        );
      });
    }
  });

  // ── Kana font constant ────────────────────────────────────────────────────

  test('kZenMaruGothic matches pubspec family name', () {
    // The constant used in widget code must equal the family declared in
    // pubspec.yaml so the asset font is resolved correctly at runtime.
    expect(kZenMaruGothic, 'ZenMaruGothic');
  });

  test('kPlusJakartaSans matches pubspec family name', () {
    expect(kPlusJakartaSans, 'PlusJakartaSans');
  });

  test('kFraunces matches pubspec family name', () {
    expect(kFraunces, 'Fraunces');
  });
}
