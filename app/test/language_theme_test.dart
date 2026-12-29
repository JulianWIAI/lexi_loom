/// Unit tests for [LanguageTheme] and each language's [LanguageThemeData].
///
/// Covers:
///   - Every supported language code returns a non-null [LanguageThemeData].
///   - Accent colors are non-transparent.
///   - Unknown codes fall back to the English entry.
///   - Each [MotifPainter.shouldRepaint] returns false (stateless guarantee).
///   - Accent colors pass WCAG 4.5:1 contrast for text use: accentLight
///     on the paper surface and accentDark on the night-loom surface.
///
/// Architecture position: test layer.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/ui/theme/language_theme.dart';
import 'package:lexi_loom/ui/theme/app_colors.dart';

// ── Contrast helper (duplicated from theme_contrast_test.dart intentionally;
//    the test layers must not import each other.) ─────────────────────────────

double _linearize(double c) {
  if (c <= 0.04045) return c / 12.92;
  return math.pow((c + 0.055) / 1.055, 2.4).toDouble();
}

double _luminance(Color c) =>
    0.2126 * _linearize(c.r) +
    0.7152 * _linearize(c.g) +
    0.0722 * _linearize(c.b);

double _contrast(Color fg, Color bg) {
  final double l1 = _luminance(fg);
  final double l2 = _luminance(bg);
  final double lighter = l1 > l2 ? l1 : l2;
  final double darker = l1 > l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

// ── Tests ─────────────────────────────────────────────────────────────────────

void main() {
  final List<String> allCodes = LanguageTheme.supportedCodes.toList();

  group('LanguageTheme.of', () {
    test('returns data for every supported code', () {
      for (final String code in allCodes) {
        final LanguageThemeData data = LanguageTheme.of(code);
        expect(data, isNotNull, reason: 'Missing LanguageThemeData for $code');
      }
    });

    test('falls back to en for an unknown code', () {
      final LanguageThemeData unknown = LanguageTheme.of('xx');
      final LanguageThemeData en = LanguageTheme.of('en');
      // The fallback must be the English entry — same accent colors.
      expect(unknown.accentLight, en.accentLight);
      expect(unknown.accentDark, en.accentDark);
    });

    test('all seven expected language codes are registered', () {
      for (final String code in const [
        'en',
        'de',
        'es',
        'fr',
        'it',
        'nl',
        'ja',
      ]) {
        expect(allCodes, contains(code), reason: 'Missing language: $code');
      }
    });
  });

  group('Accent colors are opaque', () {
    for (final String code in const [
      'en',
      'de',
      'es',
      'fr',
      'it',
      'nl',
      'ja',
    ]) {
      test('$code accent is fully opaque', () {
        final LanguageThemeData data = LanguageTheme.of(code);
        expect(
          data.accentLight.a,
          1.0,
          reason: '$code accentLight must be fully opaque',
        );
        expect(
          data.accentDark.a,
          1.0,
          reason: '$code accentDark must be fully opaque',
        );
      });
    }
  });

  group('Accent contrast ≥ 4.5:1 for text use', () {
    // accentLight on cream paper surface; accentDark on night-loom surface.
    for (final String code in const [
      'en',
      'de',
      'es',
      'fr',
      'it',
      'nl',
      'ja',
    ]) {
      test('$code accentLight on paper surface', () {
        final Color accent = LanguageTheme.of(code).accentLight;
        final double ratio = _contrast(accent, lightSurface);
        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason:
              '$code accentLight — ratio ${ratio.toStringAsFixed(2)} '
              '(need ≥ 4.5)',
        );
      });

      test('$code accentDark on night-loom surface', () {
        final Color accent = LanguageTheme.of(code).accentDark;
        final double ratio = _contrast(accent, darkSurface);
        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason:
              '$code accentDark — ratio ${ratio.toStringAsFixed(2)} '
              '(need ≥ 4.5)',
        );
      });
    }
  });

  group('MotifPainter is stateless', () {
    test('shouldRepaint always returns false', () {
      for (final String code in const [
        'en',
        'de',
        'es',
        'fr',
        'it',
        'nl',
        'ja',
      ]) {
        final painter = LanguageTheme.of(code).motifPainter;
        // shouldRepaint(same painter) must be false — motifs are stateless.
        expect(
          painter.shouldRepaint(painter),
          isFalse,
          reason: '$code motifPainter.shouldRepaint returned true',
        );
      }
    });
  });
}
