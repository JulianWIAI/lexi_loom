/// Pure-logic helpers for the kana trainer: answer matching and distractor
/// selection.
///
/// All methods are static so the class can be tested without any Flutter
/// engine or Riverpod container.
///
/// Architecture position: features/learn/kana layer — used by
/// [KanaTrainerNotifier] and unit-tested in kana_trainer_test.dart.
library;

import 'dart:math';

import '../../../data/models/kana_entry.dart';

/// Static helpers for the kana trainer answer matching and distractor picking.
class KanaAnswerChecker {
  const KanaAnswerChecker._();

  // ── Answer matching ───────────────────────────────────────────────────────

  /// Returns true when [typed] is a correct romaji for [entry].
  ///
  /// Matching is case-insensitive and trims surrounding whitespace.  Any
  /// accepted romaji in [KanaEntry.allRomaji] (primary + variants) counts as
  /// correct, so "si" is accepted for し even though the primary is "shi".
  static bool isCorrect(String typed, KanaEntry entry) {
    final String normalised = typed.trim().toLowerCase();
    return entry.allRomaji.any((r) => r.toLowerCase() == normalised);
  }

  // ── Distractor selection ──────────────────────────────────────────────────

  /// Returns [count] distractor entries for [correct] from [allInScript].
  ///
  /// Selection priority:
  ///   1. Entries listed in [correct.confusedWith] (most common mistakes).
  ///   2. Other entries in the same gojuon row.
  ///   3. Random entries in the same script.
  ///
  /// The result never contains [correct] itself, never repeats an entry, and
  /// always has exactly [count] elements (provided [allInScript] is large
  /// enough — the kana set has ≥ 46 entries per script, so 3 distractors are
  /// always available in practice).
  static List<KanaEntry> pickDistractors(
    KanaEntry correct,
    List<KanaEntry> allInScript, {
    int count = 3,
    Random? random,
  }) {
    final Random rng = random ?? Random();
    final Set<String> used = {correct.character};
    final List<KanaEntry> result = [];

    // Helper: add up to [n] candidates from [pool] without repeating.
    void addFrom(List<KanaEntry> pool, int n) {
      for (final KanaEntry e in pool) {
        if (result.length >= count) break;
        if (!used.contains(e.character)) {
          result.add(e);
          used.add(e.character);
        }
      }
    }

    // 1. Confused-with characters.
    final List<KanaEntry> confused = allInScript
        .where((e) => correct.confusedWith.contains(e.character))
        .toList();
    addFrom(confused, count);

    // 2. Same-row characters.
    if (result.length < count) {
      final List<KanaEntry> sameRow = allInScript
          .where((e) => e.row == correct.row && !used.contains(e.character))
          .toList();
      addFrom(sameRow, count - result.length);
    }

    // 3. Random remaining characters in the same script.
    if (result.length < count) {
      final List<KanaEntry> remaining = allInScript
          .where((e) => !used.contains(e.character))
          .toList()
        ..shuffle(rng);
      addFrom(remaining, count - result.length);
    }

    return result;
  }
}
