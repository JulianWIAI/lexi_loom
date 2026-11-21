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
///    (Level 1 = ranks 1–1000, Level 2 = 1001–2000, …, up to [levelCount]).
///    Levels that contain no words are skipped.
/// 4. Within each level, partition words into units:
///    a. Grammar words whose sole [PathWord.pos] is in [kPathGrammarPos]
///       form a "Basics" unit **at the start of Level 1 only**.
///    b. Words with a non-null [PathWord.categoryKey] go into that category's
///       unit.  Category units are sorted by their key for determinism.
///    c. Remaining words (no category, or grammar words in Level 2+) go into
///       the "Everyday words" unit appended at the end.
/// 5. Each unit is cut into [PathLesson]s of at most [lessonSize] words,
///    ordered by [freqRank] ascending.  The last lesson may hold fewer words.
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
  /// (default [kPathLevelBandSize] = 1 000).
  ///
  /// [levelCount] caps the number of levels (default [kPathLevelCount] = 3).
  ///
  /// [lessonSize] caps words per lesson (default [kPathLessonSize] = 10).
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

      // ── Step 4: partition into units ───────────────────────────────────────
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

  /// Partitions [words] into ordered [PathUnit]s.
  ///
  /// Order: Basics (Level 1 only) → category units (sorted by key) → Everyday.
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
    final List<PathWord> everyday = [];

    for (final PathWord w in words) {
      if (isFirstLevel && _isGrammar(w.pos)) {
        basics.add(w);
      } else if (w.categoryKey != null) {
        byCategory.putIfAbsent(w.categoryKey!, () => []).add(w);
        categoryNames.putIfAbsent(w.categoryKey!, () => w.categoryName ?? w.categoryKey!);
      } else {
        everyday.add(w);
      }
    }

    final List<PathUnit> units = [];

    // 1. Basics unit (Level 1 only)
    if (basics.isNotEmpty) {
      units.add(
        PathUnit(
          key: kPathBasicsUnitKey,
          name: 'Basics',
          categoryKey: null,
          lessons: _splitIntoLessons(basics, lessonSize),
        ),
      );
    }

    // 2. Category units sorted by key for determinism.
    final List<String> sortedKeys = byCategory.keys.toList()..sort();
    for (final String catKey in sortedKeys) {
      units.add(
        PathUnit(
          key: catKey,
          name: categoryNames[catKey]!,
          categoryKey: catKey,
          lessons: _splitIntoLessons(byCategory[catKey]!, lessonSize),
        ),
      );
    }

    // 3. Everyday words unit.
    if (everyday.isNotEmpty) {
      units.add(
        PathUnit(
          key: kPathEverydayUnitKey,
          name: 'Everyday words',
          categoryKey: null,
          lessons: _splitIntoLessons(everyday, lessonSize),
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
  static List<PathLesson> _splitIntoLessons(
    List<PathWord> words,
    int lessonSize,
  ) {
    final List<PathLesson> lessons = [];
    for (int i = 0; i < words.length; i += lessonSize) {
      lessons.add(
        PathLesson(
          index: lessons.length,
          words: words.sublist(i, min(i + lessonSize, words.length)),
        ),
      );
    }
    return lessons;
  }
}
