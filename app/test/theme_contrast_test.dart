/// WCAG 2.1 contrast-ratio tests for the Lexi Loom design tokens.
///
/// Verifies that every on-color / color pair in [app_colors.dart] meets
/// the 4.5 : 1 minimum required for normal text.  The contrast formula is
/// the standard relative-luminance ratio from WCAG 2.1 §1.4.3.
///
/// Architecture position: test layer.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/ui/theme/app_colors.dart';

// ── Contrast helpers ──────────────────────────────────────────────────────────

/// Converts an sRGB channel value (0.0–1.0) to a linear light value.
///
/// Uses dart:math.pow for accurate ^2.4 exponentiation.
double _linearize(double c) {
  if (c <= 0.04045) return c / 12.92;
  return math.pow((c + 0.055) / 1.055, 2.4).toDouble();
}

/// Returns the relative luminance of [color] per WCAG 2.1 §1.4.3.
double _luminance(Color color) {
  // Use the floating-point r/g/b channels (0.0–1.0) to avoid the deprecated
  // integer .red/.green/.blue getters introduced in Flutter 3.27+.
  return 0.2126 * _linearize(color.r) +
      0.7152 * _linearize(color.g) +
      0.0722 * _linearize(color.b);
}

/// Returns the WCAG 2.1 contrast ratio between [fg] and [bg].
double contrastRatio(Color fg, Color bg) {
  final double l1 = _luminance(fg);
  final double l2 = _luminance(bg);
  final double lighter = l1 > l2 ? l1 : l2;
  final double darker = l1 > l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

// ── Tests ─────────────────────────────────────────────────────────────────────

void main() {
  const double kMin = 4.5;

  void expectContrast(String label, Color fg, Color bg) {
    final double ratio = contrastRatio(fg, bg);
    expect(
      ratio,
      greaterThanOrEqualTo(kMin),
      reason: '$label — ratio was ${ratio.toStringAsFixed(2)} (need ≥ $kMin)',
    );
  }

  group('Light palette — on-color contrast ≥ 4.5 : 1', () {
    test('onPrimary on primary', () {
      expectContrast('onPrimary / primary', lightOnPrimary, lightPrimary);
    });

    test('onSecondary on secondary', () {
      expectContrast(
        'onSecondary / secondary',
        lightOnSecondary,
        lightSecondary,
      );
    });

    test('onError on error', () {
      expectContrast('onError / error', lightOnError, lightError);
    });

    test('onSurface on surface', () {
      expectContrast('onSurface / surface', lightInk, lightSurface);
    });

    test('onPrimaryContainer on primaryContainer', () {
      expectContrast(
        'onPrimaryContainer / primaryContainer',
        lightOnPrimaryContainer,
        lightPrimaryContainer,
      );
    });

    test('onSecondaryContainer on secondaryContainer', () {
      expectContrast(
        'onSecondaryContainer / secondaryContainer',
        lightOnSecondaryContainer,
        lightSecondaryContainer,
      );
    });

    test('onErrorContainer on errorContainer', () {
      expectContrast(
        'onErrorContainer / errorContainer',
        lightOnErrorContainer,
        lightErrorContainer,
      );
    });

    test('onSurfaceVariant on surfaceVariant', () {
      expectContrast(
        'onSurfaceVariant / surfaceVariant',
        lightOnSurfaceVariant,
        lightSurfaceVariant,
      );
    });
  });

  group('Dark palette — on-color contrast ≥ 4.5 : 1', () {
    test('onPrimary on primary', () {
      expectContrast('dark onPrimary / primary', darkOnPrimary, darkPrimary);
    });

    test('onSecondary on secondary', () {
      expectContrast(
        'dark onSecondary / secondary',
        darkOnSecondary,
        darkSecondary,
      );
    });

    test('onError on error', () {
      expectContrast('dark onError / error', darkOnError, darkError);
    });

    test('onSurface on surface', () {
      expectContrast('dark onSurface / surface', darkInk, darkSurface);
    });

    test('onSurfaceVariant on surfaceVariant', () {
      expectContrast(
        'dark onSurfaceVariant / surfaceVariant',
        darkOnSurfaceVariant,
        darkSurfaceVariant,
      );
    });

    test('onPrimaryContainer on primaryContainer', () {
      expectContrast(
        'dark onPrimaryContainer / primaryContainer',
        darkOnPrimaryContainer,
        darkPrimaryContainer,
      );
    });

    test('onSecondaryContainer on secondaryContainer', () {
      expectContrast(
        'dark onSecondaryContainer / secondaryContainer',
        darkOnSecondaryContainer,
        darkSecondaryContainer,
      );
    });

    test('onErrorContainer on errorContainer', () {
      expectContrast(
        'dark onErrorContainer / errorContainer',
        darkOnErrorContainer,
        darkErrorContainer,
      );
    });
  });

  group('Practice semantic tokens', () {
    test('practiceOnCorrect on practiceCorrect', () {
      expectContrast(
        'practiceOnCorrect / practiceCorrect',
        practiceOnCorrect,
        practiceCorrect,
      );
    });

    test('practiceOnWrong on practiceWrong', () {
      expectContrast(
        'practiceOnWrong / practiceWrong',
        practiceOnWrong,
        practiceWrong,
      );
    });
  });
}
