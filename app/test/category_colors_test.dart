/// Tests for [CategoryAccent] — the category-to-accent-color mapping.
///
/// Verifies that:
///   1. All category keys present in the fixture base.db return a *named*
///      accent (not the fallback) so no fixture category silently loses color.
///   2. Unknown keys return [CategoryAccent.fallback] without throwing.
///   3. [CategoryAccent.colorFor] returns [light] in light mode and [dark]
///      in dark mode.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/ui/theme/category_colors.dart';

void main() {
  // Keys defined in app/test/fixtures/base.sql — the canonical fixture set.
  const List<String> fixtureKeys = [
    'body',
    'family',
    'food',
    'travel',
    'numbers',
    'colors',
    'animals',
    'home',
    'work',
    'nature',
    'emotions',
    'finance',
  ];

  group('CategoryAccent.of — all fixture keys are mapped (not fallback)', () {
    for (final String key in fixtureKeys) {
      test(key, () {
        final CategoryAccent accent = CategoryAccent.of(key);
        // A mapped key must NOT return the fallback colors.
        expect(
          accent.light,
          isNot(equals(CategoryAccent.fallback.light)),
          reason:
              "'$key' fell through to fallback — add it to category_colors.dart",
        );
      });
    }
  });

  group('CategoryAccent.of — unknown key returns fallback', () {
    test('gibberish key returns fallback without throwing', () {
      final CategoryAccent accent = CategoryAccent.of('__unknown__');
      expect(accent.light, CategoryAccent.fallback.light);
      expect(accent.dark, CategoryAccent.fallback.dark);
    });
  });

  group('CategoryAccent.colorFor', () {
    test('returns light color in Brightness.light', () {
      final CategoryAccent accent = CategoryAccent.of('food');
      expect(accent.colorFor(Brightness.light), accent.light);
    });

    test('returns dark color in Brightness.dark', () {
      final CategoryAccent accent = CategoryAccent.of('food');
      expect(accent.colorFor(Brightness.dark), accent.dark);
    });
  });

  group('CategoryAccent — light and dark variants differ', () {
    // A category where both variants are identical would waste the dark-mode
    // path and is likely a copy-paste error.
    for (final String key in fixtureKeys) {
      test('$key light != dark', () {
        final CategoryAccent accent = CategoryAccent.of(key);
        expect(
          accent.light,
          isNot(equals(accent.dark)),
          reason: "'$key' has identical light and dark colors",
        );
      });
    }
  });
}
