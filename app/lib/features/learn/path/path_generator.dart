/// Pure-Dart algorithm that converts a flat list of [PathWord]s into a
/// structured [LearningPath].
///
/// The generator is entirely free of Flutter, SQLite and Riverpod so it can be
/// unit-tested with hand-crafted word lists without any infrastructure.
///
/// **Algorithm**
/// 1. Deduplicate by lower-cased text; keep the row with the lowest [freqRank]
///    so each headword appears at most once in the path.
/// 2. Sort the deduplicated list by [freqRank] ascending.
/// 3. Split into levels: each level covers [bandSize] consecutive rank positions
///    (Level 1 = ranks 1–500, Level 2 = 501–1000, …, up to [levelCount]).
///    Levels that contain no words are skipped.
/// 4. Within each level, partition words into buckets:
///    a. Grammar words whose sole [PathWord.pos] is in [kPathGrammarPos]
///       form a "Basics" bucket **at the start of Level 1 only**.
///    b. Words with a non-null [PathWord.categoryKey] go into that category's
///       bucket.  Category buckets are sorted by their key for determinism.
///    c. Remaining words (no category, or grammar words in Level 2+) go into
///       the "Everyday words" bucket appended at the end.
/// 5. Buckets with fewer than [lessonSize] words are merged into the next
///    bucket (or into Everyday when no next bucket exists).  Chain merges
///    resolve in one forward pass.
/// 6. Each (possibly merged) bucket is cut into [PathLesson]s of at most
///    [lessonSize] words, ordered by [freqRank] ascending.
///
/// Architecture position: features/learn/path layer — no Flutter dependency.
library;

import 'dart:math' show min;

import '../../../core/constants.dart';
import 'learning_path.dart';
import 'path_lesson.dart';
import 'path_level.dart';
import 'path_unit.dart';
import 'path_word.dart';

/// Converts a flat [PathWord] list into a structured [LearningPath].
abstract final class PathGenerator {
  /// Generates the learning path for [language] from [words].
  ///
  /// [bandSize] controls the width of each frequency-rank band
  /// (default [kPathLevelBandSize] = 500).
  ///
  /// [levelCount] caps the number of levels (default [kPathLevelCount] = 6).
  ///
  /// [lessonSize] caps words per lesson (default [kPathLessonSize] = 10).
  /// Any unit with fewer than [lessonSize] words is merged into the next unit
  /// of the same level before splitting into lessons.
  ///
  /// Returns a [LearningPath] with zero or more levels.  Levels that contain
  /// no words after filtering are omitted from the result.
  static LearningPath generate({
    required String language,
    required List<PathWord> words,
    int bandSize = kPathLevelBandSize,
    int levelCount = kPathLevelCount,
    int lessonSize = kPathLessonSize,
  }) {
    // ── Step 1 & 2: deduplicate by lower-cased text, sort by freqRank ────────
    final Map<String, PathWord> byText = {};
    for (final w in words) {
      final String key = w.text.toLowerCase();
      final PathWord? existing = byText[key];
      if (existing == null || w.freqRank < existing.freqRank) {
        byText[key] = w;
      }
    }
    final List<PathWord> sorted = byText.values.toList()
      ..sort((a, b) {
        final int cmp = a.freqRank.compareTo(b.freqRank);
        return cmp != 0 ? cmp : a.text.compareTo(b.text); // stable tie-break
      });

    // ── Step 3: assign to levels ──────────────────────────────────────────────
    final List<PathLevel> levels = [];
    for (int lvl = 0; lvl < levelCount; lvl++) {
      final int rankFrom = lvl * bandSize + 1;
      final int rankTo = (lvl + 1) * bandSize;

      final List<PathWord> levelWords = sorted
          .where((w) => w.freqRank >= rankFrom && w.freqRank <= rankTo)
          .toList();

      if (levelWords.isEmpty) continue;

      // ── Steps 4–6: partition, merge small units, split into lessons ────────
      final List<PathUnit> units = _buildUnits(
        words: levelWords,
        isFirstLevel: lvl == 0,
        lessonSize: lessonSize,
      );

      levels.add(
        PathLevel(
          number: lvl + 1,
          rankFrom: rankFrom,
          rankTo: rankTo,
          units: units,
        ),
      );
    }

    return LearningPath(language: language, levels: levels);
  }

  // ── Private helpers ─────────────────────────────────────────────────────────

  /// Partitions [words] into ordered [PathUnit]s, merging small units first.
  ///
  /// Order: Basics (Level 1 only) → category units (sorted by key) → Everyday.
  /// Any unit (except Everyday) with fewer than [lessonSize] words is merged
  /// into the next unit of the same level, or into Everyday when no next unit
  /// exists.
  static List<PathUnit> _buildUnits({
    required List<PathWord> words,
    required bool isFirstLevel,
    required int lessonSize,
  }) {
    final List<PathWord> basics = [];
    // Map from category key to words in that category.
    final Map<String, List<PathWord>> byCategory = {};
    // Category name parallel map (first word wins).
    final Map<String, String> categoryNames = {};
    // Catch-all bucket for uncategorised words and grammar words in Level 2+.
    final List<PathWord> everyday = [];

    for (final PathWord w in words) {
      if (isFirstLevel && _isGrammar(w.pos)) {
        basics.add(w);
      } else if (w.categoryKey != null) {
        byCategory.putIfAbsent(w.categoryKey!, () => []).add(w);
        categoryNames.putIfAbsent(
          w.categoryKey!,
          () => w.categoryName ?? w.categoryKey!,
        );
      } else {
        everyday.add(w);
      }
    }

    // Build ordered list of non-Everyday buckets: Basics first, then categories
    // sorted by key for determinism.
    final List<_UnitBucket> buckets = [];
    if (basics.isNotEmpty) {
      buckets.add(_UnitBucket(kPathBasicsUnitKey, 'Basics', null, basics));
    }
    final List<String> sortedKeys = byCategory.keys.toList()..sort();
    for (final String catKey in sortedKeys) {
      buckets.add(
        _UnitBucket(
          catKey,
          categoryNames[catKey]!,
          catKey,
          byCategory[catKey]!,
        ),
      );
    }

    // Merge buckets that have fewer than [lessonSize] words into the next
    // bucket (or into Everyday when no next bucket exists).  Iterating forward
    // handles chain merges (A<10 → merged into B; if B+A<10 → merged into C)
    // in a single pass without backtracking.
    int i = 0;
    while (i < buckets.length) {
      if (buckets[i].words.length < lessonSize) {
        final _UnitBucket small = buckets.removeAt(i);
        if (i < buckets.length) {
          // Merge into the next bucket and re-sort by freqRank so words stay
          // in frequency order after mixing two previously separate lists.
          buckets[i].words
            ..addAll(small.words)
            ..sort((a, b) => a.freqRank.compareTo(b.freqRank));
          // Don't advance i — the recipient bucket (now at position i) may
          // still be smaller than lessonSize after receiving the extra words.
        } else {
          // No next bucket; fall back to the Everyday unit.
          everyday.addAll(small.words);
        }
      } else {
        i++;
      }
    }

    // Build PathUnit objects from the (possibly merged) buckets.
    final List<PathUnit> units = [];
    for (final _UnitBucket bucket in buckets) {
      units.add(
        PathUnit(
          key: bucket.key,
          name: bucket.name,
          categoryKey: bucket.categoryKey,
          lessons: _splitIntoLessons(bucket.words, lessonSize, bucket.name),
        ),
      );
    }

    // Everyday unit is always last (never a merge source, only a destination).
    if (everyday.isNotEmpty) {
      everyday.sort((a, b) => a.freqRank.compareTo(b.freqRank));
      units.add(
        PathUnit(
          key: kPathEverydayUnitKey,
          name: 'Everyday words',
          categoryKey: null,
          lessons: _splitIntoLessons(everyday, lessonSize, 'Everyday words'),
        ),
      );
    }

    return units;
  }

  /// Returns true when [pos] is in the grammar/function-word set.
  static bool _isGrammar(String pos) =>
      kPathGrammarPos.contains(pos.toLowerCase());

  /// Cuts [words] into [PathLesson]s of at most [lessonSize] entries.
  ///
  /// Words are already ordered by freqRank (inherited from the caller).
  /// [unitName] is stored on each lesson so downstream widgets can show
  /// "which unit is this lesson from?" without a reverse lookup.
  static List<PathLesson> _splitIntoLessons(
    List<PathWord> words,
    int lessonSize,
    String unitName,
  ) {
    final List<PathLesson> lessons = [];
    for (int i = 0; i < words.length; i += lessonSize) {
      lessons.add(
        PathLesson(
          index: lessons.length,
          unitName: unitName,
          words: words.sublist(i, min(i + lessonSize, words.length)),
        ),
      );
    }
    return lessons;
  }
}

// ── Private helper class ──────────────────────────────────────────────────────

/// Mutable word accumulator used during unit construction in [PathGenerator].
///
/// Intentionally mutable so small adjacent buckets can be merged into this one
/// before the words are cut into [PathLesson]s.
final class _UnitBucket {
  _UnitBucket(this.key, this.name, this.categoryKey, this.words);

  /// Stable unit key ('basics', a category key from base.db, or 'everyday').
  final String key;

  /// Human-readable display name for the unit.
  final String name;

  /// Category key from base.db, or null for the Basics unit.
  final String? categoryKey;

  /// Accumulated words — mutable so adjacent small buckets can be merged in.
  final List<PathWord> words;
}
