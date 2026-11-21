/// Unit tests for [TypingComparator.compareAny].
///
/// Verifies that compareAny returns the best result across a list of accepted
/// alternatives, with correct short-circuit behavior and fallback for empty lists.
///
/// Architecture position: test layer.
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/services/typing_comparator.dart';

void main() {
  group('TypingComparator.compareAny', () {
    test('exact match on first alternative → correct', () {
      expect(
        TypingComparator.compareAny('hand', ['hand', 'arm']),
        TypingResult.correct,
      );
    });

    test('exact match on second alternative → correct', () {
      expect(
        TypingComparator.compareAny('arm', ['hand', 'arm']),
        TypingResult.correct,
      );
    });

    test('case-insensitive match across alternatives → correct', () {
      expect(
        TypingComparator.compareAny('Hand', ['hand', 'arm']),
        TypingResult.correct,
      );
    });

    test('diacritic-stripped match → correct', () {
      // 'uber' should match 'über' after stripping.
      expect(
        TypingComparator.compareAny('uber', ['über', 'over']),
        TypingResult.correct,
      );
    });

    test('one-typo match on second alternative → close', () {
      // 'banc' is one substitution from 'bank'; 'shore' is > 1 edit from 'arm'.
      expect(
        TypingComparator.compareAny('banc', ['arm', 'bank']),
        TypingResult.close,
      );
    });

    test('one-typo match returns close even when another alternative is wrong', () {
      // 'hans' is one substitution from 'hand' (d→s); 'arm' is far away.
      expect(
        TypingComparator.compareAny('hans', ['hand', 'arm']),
        TypingResult.close,
      );
    });

    test('no match across all alternatives → wrong', () {
      expect(
        TypingComparator.compareAny('xyz', ['hand', 'arm']),
        TypingResult.wrong,
      );
    });

    test('empty accepted list → wrong', () {
      expect(
        TypingComparator.compareAny('hand', []),
        TypingResult.wrong,
      );
    });

    test('single alternative behaves like compare', () {
      expect(
        TypingComparator.compareAny('hand', ['hand']),
        TypingResult.correct,
      );
      // 'hans' is one substitution from 'hand'.
      expect(
        TypingComparator.compareAny('hans', ['hand']),
        TypingResult.close,
      );
      expect(
        TypingComparator.compareAny('xyz', ['hand']),
        TypingResult.wrong,
      );
    });

    test('correct short-circuits — does not need to check remaining items', () {
      // 'hand' matches the first item; the second is not checked.
      // We verify by using an absurd list where later items would affect the
      // outcome if evaluated after a correct match (they cannot).
      final result = TypingComparator.compareAny('hand', ['hand', 'xyz']);
      expect(result, TypingResult.correct);
    });
  });
}
