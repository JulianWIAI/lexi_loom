/// Tests for TextUtils normalisation functions.
///
/// Validates that [TextUtils.stripAccents], [TextUtils.sortKey] and
/// [TextUtils.fts5PrefixQuery] produce the expected output for every row in
/// [test/fixtures/normalization_cases.csv].
///
/// The CSV is the shared truth between the Dart implementation and the Python
/// [normalizer.py] in data-pipeline/. If this file fails, the two
/// implementations have diverged.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:lexi_loom/core/text_utils.dart';

void main() {
  // ── CSV-driven cases ────────────────────────────────────────────────────────

  group('TextUtils normalisation cases (from normalization_cases.csv)', () {
    // Parse the fixture CSV once and generate one test per data row.
    // Schema: input,lang,fn,expected
    //   fn = "unaccented" → TextUtils.stripAccents(input)
    //   fn = "sort"       → TextUtils.sortKey(input, lang)
    final String csvPath = p.join(
      'test',
      'fixtures',
      'normalization_cases.csv',
    );
    final List<String> lines = File(csvPath).readAsLinesSync();

    // Skip comment lines (starting with #) and the header row.
    final List<List<String>> dataRows = lines
        .where((l) => l.isNotEmpty && !l.startsWith('#'))
        .skip(1) // skip header: input,lang,fn,expected
        .map((l) => l.split(','))
        .where((parts) => parts.length >= 4)
        .toList();

    for (final List<String> parts in dataRows) {
      final String input = parts[0];
      final String lang = parts[1];
      final String fn = parts[2];
      final String expected = parts[3];

      if (fn == 'unaccented') {
        test('stripAccents("$input") == "$expected"', () {
          expect(TextUtils.stripAccents(input), expected);
        });
      } else if (fn == 'sort') {
        test('sortKey("$input", "$lang") == "$expected"', () {
          expect(TextUtils.sortKey(input, lang), expected);
        });
      }
    }
  });

  // ── fts5PrefixQuery ─────────────────────────────────────────────────────────

  group('TextUtils.fts5PrefixQuery', () {
    test('plain ASCII query gets quoted and suffixed', () {
      expect(TextUtils.fts5PrefixQuery('ban'), '"ban"*');
    });

    test('accented input is stripped before quoting', () {
      expect(TextUtils.fts5PrefixQuery('bän'), '"ban"*');
    });

    test('empty input returns empty string', () {
      expect(TextUtils.fts5PrefixQuery(''), '');
    });

    test('whitespace-only input returns empty string', () {
      expect(TextUtils.fts5PrefixQuery('   '), '');
    });

    test('input with leading/trailing spaces is trimmed', () {
      expect(TextUtils.fts5PrefixQuery('  hello  '), '"hello"*');
    });

    test('internal double-quotes are escaped by doubling', () {
      // A query string that somehow contains " should be escaped to ""
      expect(TextUtils.fts5PrefixQuery('"hello"'), '"""hello"""*');
    });
  });

  // ── Edge cases ──────────────────────────────────────────────────────────────

  group('TextUtils edge cases', () {
    test('empty string returns empty', () {
      expect(TextUtils.stripAccents(''), '');
      expect(TextUtils.sortKey('', 'de'), '');
    });

    test('pure ASCII is lowercased unchanged', () {
      expect(TextUtils.stripAccents('Hello'), 'hello');
    });

    test('sortKey non-de matches stripAccents', () {
      // For non-German languages, sortKey == stripAccents.
      expect(TextUtils.sortKey('señor', 'es'), TextUtils.stripAccents('señor'));
      expect(TextUtils.sortKey('café', 'fr'), TextUtils.stripAccents('café'));
    });

    test('German ü: sortKey expands, stripAccents strips', () {
      expect(TextUtils.stripAccents('über'), 'uber');
      expect(TextUtils.sortKey('über', 'de'), 'ueber');
    });
  });
}
