/// Unit tests for [TypingComparator].
///
/// Verifies exact matches, one-typo "close" matches, and wrong answers
/// across plain ASCII and diacritical Latin-script words.
///
/// Architecture position: test layer.
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/services/typing_comparator.dart';

void main() {
  group('TypingComparator.compare — exact match', () {
    test('identical strings → correct', () {
      expect(TypingComparator.compare('hand', 'hand'), TypingResult.correct);
    });

    test('case insensitive → correct', () {
      expect(TypingComparator.compare('Hand', 'hand'), TypingResult.correct);
    });

    test('leading/trailing whitespace trimmed → correct', () {
      expect(TypingComparator.compare(' hand ', 'hand'), TypingResult.correct);
    });

    test('diacritic stripped on both sides → correct', () {
      // ü → u; typed without umlaut
      expect(TypingComparator.compare('uber', 'über'), TypingResult.correct);
    });

    test('all diacritics stripped → correct', () {
      expect(
        TypingComparator.compare('ecole', 'école'),
        TypingResult.correct,
      );
    });

    test('ß folds to ss → correct', () {
      expect(
        TypingComparator.compare('strasse', 'Straße'),
        TypingResult.correct,
      );
    });
  });

  group('TypingComparator.compare — close (one typo)', () {
    test('one substitution → close', () {
      expect(TypingComparator.compare('hend', 'hand'), TypingResult.close);
    });

    test('one deletion → close', () {
      expect(TypingComparator.compare('han', 'hand'), TypingResult.close);
    });

    test('one insertion → close', () {
      expect(TypingComparator.compare('hands', 'hand'), TypingResult.close);
    });

    test('diacritic typo counts as close only when other chars match', () {
      // "haud" vs "hand" — one substitution at position 2.
      expect(TypingComparator.compare('haud', 'hand'), TypingResult.close);
    });
  });

  group('TypingComparator.compare — wrong (≥ 2 edits)', () {
    test('two substitutions → wrong', () {
      expect(TypingComparator.compare('hxnx', 'hand'), TypingResult.wrong);
    });

    test('completely different word → wrong', () {
      expect(TypingComparator.compare('cat', 'hand'), TypingResult.wrong);
    });

    test('empty input → wrong', () {
      expect(TypingComparator.compare('', 'hand'), TypingResult.wrong);
    });
  });

  group('TypingComparator.normalise', () {
    test('lowercases and strips diacritics', () {
      expect(TypingComparator.normalise('Über'), 'uber');
      expect(TypingComparator.normalise('École'), 'ecole');
      expect(TypingComparator.normalise('Straße'), 'strasse');
      expect(TypingComparator.normalise('niño'), 'nino');
    });
  });
}
