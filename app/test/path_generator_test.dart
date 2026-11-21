/// Unit tests for [PathGenerator].
///
/// All tests use hand-crafted [PathWord] lists so no database or Flutter
/// infrastructure is needed.  The generator is pure Dart.
///
/// Coverage:
///   - Empty input → empty path
///   - Deduplication by lower-cased text (keep lowest freqRank row)
///   - Single-level output for ranks within band 1
///   - Multi-level split across bands
///   - Grammar words → Basics unit (Level 1 only)
///   - Grammar words in Level 2 → Everyday unit (not Basics)
///   - Categorised words → category unit, sorted by key
///   - Uncategorised words → Everyday unit
///   - Lesson splitting: exactly [kPathLessonSize] words per lesson
///   - Partial last lesson (fewer than [kPathLessonSize] words)
///   - No word appears twice in the path
///   - Ordering within a lesson is by freqRank ascending
///   - Unit with fewer than 10 words makes exactly one lesson
///   - Basics unit is always first; Everyday is always last
///
/// Architecture position: test layer.
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/features/learn/path/learning_path.dart';
import 'package:lexi_loom/features/learn/path/path_generator.dart';
import 'package:lexi_loom/features/learn/path/path_word.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/// Creates a [PathWord] with sensible defaults so tests only specify what
/// they care about.
PathWord _w(
  String text,
  int rank, {
  String pos = 'noun',
  String? catKey,
  String? catName,
}) => PathWord(
  lemmaId: rank,
  text: text,
  pos: pos,
  freqRank: rank,
  englishGloss: '$text meaning',
  categoryKey: catKey,
  categoryName: catName ?? catKey,
);

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('PathGenerator.generate', () {
    // ── empty ──────────────────────────────────────────────────────────────

    test('empty word list returns path with no levels', () {
      final LearningPath path = PathGenerator.generate(
        language: 'de',
        words: const [],
      );
      expect(path.levels, isEmpty);
      expect(path.totalWords, 0);
      expect(path.totalLessons, 0);
    });

    // ── deduplication ──────────────────────────────────────────────────────

    test('deduplicates headwords by text (case-insensitive), keeps lower rank',
        () {
      final words = [
        _w('Bank', 100, pos: 'noun', catKey: 'finance'),
        _w('bank', 200, pos: 'noun'), // same word, higher rank → discarded
      ];
      final path = PathGenerator.generate(language: 'de', words: words);
      // Only one "bank" headword with rank 100 (the lower rank).
      final allTexts = path.levels
          .expand((l) => l.units)
          .expand((u) => u.lessons)
          .expand((l) => l.words)
          .map((w) => w.text.toLowerCase())
          .toList();
      expect(allTexts.length, 1);
      expect(allTexts.first, 'bank');
      expect(
        path.levels.first.units.first.lessons.first.words.first.freqRank,
        100,
      );
    });

    // ── level assignment ───────────────────────────────────────────────────

    test('all words in ranks 1-1000 produce exactly one level', () {
      final words = List.generate(5, (i) => _w('word$i', i + 1));
      final path = PathGenerator.generate(language: 'de', words: words);
      expect(path.levels.length, 1);
      expect(path.levels.first.number, 1);
    });

    test('words spanning ranks 1-2000 produce two levels', () {
      final words = [
        _w('a', 1),
        _w('b', 1001),
      ];
      final path = PathGenerator.generate(language: 'de', words: words);
      expect(path.levels.length, 2);
      expect(path.levels[0].number, 1);
      expect(path.levels[1].number, 2);
    });

    test('words spanning all three default bands produce three levels', () {
      final words = [_w('a', 1), _w('b', 1001), _w('c', 2001)];
      final path = PathGenerator.generate(language: 'de', words: words);
      expect(path.levels.length, 3);
    });

    test('level beyond levelCount is ignored', () {
      // Rank 3001 is beyond levelCount=3 bands (1-3000).
      final words = [_w('a', 1), _w('b', 3001)];
      final path = PathGenerator.generate(language: 'de', words: words);
      expect(path.levels.length, 1); // only level 1 has words
    });

    test('empty levels are skipped (no level for band with no words)', () {
      // Ranks 1 and 2001 → levels 1 and 3, level 2 is empty.
      final words = [_w('a', 1), _w('c', 2001)];
      final path = PathGenerator.generate(language: 'de', words: words);
      expect(path.levels.length, 2);
      expect(path.levels[0].number, 1);
      expect(path.levels[1].number, 3);
    });

    // ── Basics unit ────────────────────────────────────────────────────────

    test('grammar words in Level 1 form Basics unit as first unit', () {
      final words = [
        _w('über', 5, pos: 'prep'), // grammar
        _w('Hand', 10, pos: 'noun', catKey: 'body'),
      ];
      final path = PathGenerator.generate(language: 'de', words: words);
      final units = path.levels.first.units;
      expect(units.first.key, kPathBasicsUnitKey);
      expect(units.first.lessons.first.words.map((w) => w.text), contains('über'));
    });

    test('grammar words in Level 2 go to Everyday, not Basics', () {
      final words = [
        _w('über', 1001, pos: 'prep'), // grammar, but in Level 2
        _w('Hand', 1002, pos: 'noun'),
      ];
      final path = PathGenerator.generate(language: 'de', words: words);
      final unitKeys = path.levels.first.units.map((u) => u.key).toList();
      expect(unitKeys, isNot(contains(kPathBasicsUnitKey)));
      expect(unitKeys, contains(kPathEverydayUnitKey));
    });

    test('all grammar POS tags end up in Basics for Level 1', () {
      final words = [
        _w('über', 1, pos: 'prep'),
        _w('ich', 2, pos: 'pron'),
        _w('der', 3, pos: 'art'),
        _w('und', 4, pos: 'conj'),
        _w('ja', 5, pos: 'part'),
      ];
      final path = PathGenerator.generate(language: 'de', words: words);
      expect(path.levels.first.units.first.key, kPathBasicsUnitKey);
      expect(path.levels.first.units.first.wordCount, 5);
    });

    // ── category units ─────────────────────────────────────────────────────

    test('words with categories form named units', () {
      final words = [
        _w('Hand', 10, catKey: 'body', catName: 'Body'),
        _w('Hund', 20, catKey: 'animals', catName: 'Animals'),
      ];
      final path = PathGenerator.generate(language: 'de', words: words);
      final unitKeys = path.levels.first.units.map((u) => u.key).toList();
      expect(unitKeys, contains('animals'));
      expect(unitKeys, contains('body'));
    });

    test('category units are ordered by key for determinism', () {
      final words = [
        _w('z', 1, catKey: 'zzz'),
        _w('a', 2, catKey: 'aaa'),
        _w('m', 3, catKey: 'mmm'),
      ];
      final path = PathGenerator.generate(language: 'de', words: words);
      final keys = path.levels.first.units.map((u) => u.key).toList();
      expect(keys, ['aaa', 'mmm', 'zzz']);
    });

    test('uncategorised words go to Everyday unit', () {
      final words = [_w('Word', 50)]; // no catKey
      final path = PathGenerator.generate(language: 'de', words: words);
      expect(
        path.levels.first.units.any((u) => u.key == kPathEverydayUnitKey),
        isTrue,
      );
    });

    test('Everyday unit is always last', () {
      final words = [
        _w('Hand', 1, catKey: 'body'),
        _w('Word', 2), // everyday
      ];
      final path = PathGenerator.generate(language: 'de', words: words);
      final units = path.levels.first.units;
      expect(units.last.key, kPathEverydayUnitKey);
    });

    // ── lesson splitting ───────────────────────────────────────────────────

    test('exactly 10 words produce one full lesson', () {
      final words = List.generate(10, (i) => _w('w$i', i + 1));
      final path = PathGenerator.generate(language: 'de', words: words);
      expect(path.levels.first.units.first.lessons.length, 1);
      expect(path.levels.first.units.first.lessons.first.wordCount, 10);
    });

    test('11 words produce two lessons (10 + 1)', () {
      final words = List.generate(11, (i) => _w('w$i', i + 1));
      final path = PathGenerator.generate(language: 'de', words: words);
      final lessons = path.levels.first.units.first.lessons;
      expect(lessons.length, 2);
      expect(lessons[0].wordCount, 10);
      expect(lessons[1].wordCount, 1); // partial last lesson
    });

    test('unit with fewer than 10 words makes exactly one partial lesson', () {
      final words = [_w('a', 1), _w('b', 2), _w('c', 3)];
      final path = PathGenerator.generate(language: 'de', words: words);
      expect(path.levels.first.units.first.lessons.length, 1);
      expect(path.levels.first.units.first.lessons.first.wordCount, 3);
    });

    test('lesson indices are 0-based and sequential within unit', () {
      final words = List.generate(21, (i) => _w('w$i', i + 1));
      final path = PathGenerator.generate(language: 'de', words: words);
      final lessons = path.levels.first.units.first.lessons;
      for (int i = 0; i < lessons.length; i++) {
        expect(lessons[i].index, i);
      }
    });

    // ── ordering ───────────────────────────────────────────────────────────

    test('words within a lesson are ordered by freqRank ascending', () {
      // Insert in reverse rank order; generator must sort them.
      final words = [
        _w('c', 3),
        _w('a', 1),
        _w('b', 2),
      ];
      final path = PathGenerator.generate(language: 'de', words: words);
      final lesson = path.levels.first.units.first.lessons.first;
      final ranks = lesson.words.map((w) => w.freqRank).toList();
      expect(ranks, [1, 2, 3]);
    });

    // ── no duplicates ──────────────────────────────────────────────────────

    test('no word text appears more than once across the entire path', () {
      final words = List.generate(50, (i) => _w('word${i % 20}', i + 1));
      final path = PathGenerator.generate(language: 'de', words: words);
      final allTexts = path.levels
          .expand((l) => l.units)
          .expand((u) => u.lessons)
          .expand((l) => l.words)
          .map((w) => w.text.toLowerCase())
          .toList();
      final unique = allTexts.toSet();
      expect(allTexts.length, unique.length);
    });

    // ── custom parameters ──────────────────────────────────────────────────

    test('custom bandSize and lessonSize are respected', () {
      final words = List.generate(5, (i) => _w('w$i', i + 1));
      final path = PathGenerator.generate(
        language: 'de',
        words: words,
        bandSize: 10,
        levelCount: 1,
        lessonSize: 3,
      );
      // 5 words, lessonSize=3 → 2 lessons (3 + 2)
      expect(path.levels.first.units.first.lessons.length, 2);
    });

    // ── LearningPath derived getters ───────────────────────────────────────

    test('totalWords and totalLessons count correctly', () {
      final words = List.generate(25, (i) => _w('w$i', i + 1));
      final path = PathGenerator.generate(language: 'de', words: words);
      expect(path.totalWords, 25);
      // 25 words, 10 per lesson → 3 lessons (10+10+5)
      expect(path.totalLessons, 3);
    });
  });
}
