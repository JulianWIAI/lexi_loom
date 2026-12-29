/// Unit tests for [PathGenerator].
///
/// All tests use hand-crafted [PathWord] lists so no database or Flutter
/// infrastructure is needed.  The generator is pure Dart.
///
/// Coverage:
///   - Empty input → empty path
///   - Deduplication by lower-cased text (keep lowest freqRank row)
///   - Single-level output for ranks within band 1 (1–500)
///   - Multi-level split across 500-word bands
///   - Grammar words → Basics unit (Level 1 only, requires ≥ 10 grammar words
///     so the unit is not merged away)
///   - Grammar words in Level 2+ → Everyday unit (not Basics)
///   - Categorised words → category unit, sorted by key
///   - Uncategorised words → Everyday unit
///   - Lesson splitting: exactly [kPathLessonSize] words per lesson
///   - Partial last lesson (fewer than [kPathLessonSize] words)
///   - No word appears twice in the path
///   - Ordering within a lesson is by freqRank ascending
///   - Basics unit is always first; Everyday is always last
///   - Small unit merge: unit with < lessonSize words merges into next unit
///   - Chain merge: several consecutive small units collapse into one
///   - Last small unit merges into Everyday when no next unit exists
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

/// Generates 10 grammar words at consecutive ranks starting from [startRank].
///
/// Used in tests that need a Basics unit large enough to survive the small-unit
/// merge (a Basics unit with fewer than [kPathLessonSize] words is merged into
/// the next unit, which would break tests that assert on Basics' existence).
List<PathWord> _tenGrammarWords({int startRank = 1}) => [
  _w('über', startRank, pos: 'prep'),
  _w('durch', startRank + 1, pos: 'prep'),
  _w('ich', startRank + 2, pos: 'pron'),
  _w('wir', startRank + 3, pos: 'pron'),
  _w('der', startRank + 4, pos: 'art'),
  _w('ein', startRank + 5, pos: 'art'),
  _w('und', startRank + 6, pos: 'conj'),
  _w('oder', startRank + 7, pos: 'conj'),
  _w('ja', startRank + 8, pos: 'part'),
  _w('nein', startRank + 9, pos: 'part'),
];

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

    test(
      'deduplicates headwords by text (case-insensitive), keeps lower rank',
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
      },
    );

    // ── level assignment ───────────────────────────────────────────────────

    test('all words in ranks 1–499 produce exactly one level', () {
      // Ranks 1–5 are all within the first 500-word band.
      final words = List.generate(5, (i) => _w('word$i', i + 1));
      final path = PathGenerator.generate(language: 'de', words: words);
      expect(path.levels.length, 1);
      expect(path.levels.first.number, 1);
    });

    test('words spanning ranks 1–1000 produce two levels (1 and 2)', () {
      // Rank 1 → level 1 (1–500); rank 501 → level 2 (501–1000).
      final words = [_w('a', 1), _w('b', 501)];
      final path = PathGenerator.generate(language: 'de', words: words);
      expect(path.levels.length, 2);
      expect(path.levels[0].number, 1);
      expect(path.levels[1].number, 2);
    });

    test(
      'words spanning three consecutive 500-word bands produce three levels',
      () {
        final words = [_w('a', 1), _w('b', 501), _w('c', 1001)];
        final path = PathGenerator.generate(language: 'de', words: words);
        expect(path.levels.length, 3);
        expect(path.levels[0].number, 1);
        expect(path.levels[1].number, 2);
        expect(path.levels[2].number, 3);
      },
    );

    test('level beyond levelCount is ignored', () {
      // With kPathLevelCount = 6 and kPathLevelBandSize = 500, rank 3001
      // falls into band 7 which exceeds levelCount and is silently dropped.
      final words = [_w('a', 1), _w('b', 3001)];
      final path = PathGenerator.generate(language: 'de', words: words);
      expect(path.levels.length, 1); // only level 1 has words
    });

    test(
      'empty levels are skipped (no level emitted for a band with no words)',
      () {
        // Ranks 1 and 1001 → levels 1 (1–500) and 3 (1001–1500); level 2 empty.
        final words = [_w('a', 1), _w('c', 1001)];
        final path = PathGenerator.generate(language: 'de', words: words);
        expect(path.levels.length, 2);
        expect(path.levels[0].number, 1);
        expect(path.levels[1].number, 3); // level 2 (501–1000) is skipped
      },
    );

    // ── Basics unit ────────────────────────────────────────────────────────

    test('10+ grammar words in Level 1 form Basics unit as first unit', () {
      // Need ≥ 10 grammar words so the Basics bucket is not merged away.
      final words = [
        ..._tenGrammarWords(startRank: 1),
        _w('Hand', 20, pos: 'noun', catKey: 'body'),
      ];
      final path = PathGenerator.generate(language: 'de', words: words);
      final units = path.levels.first.units;
      expect(units.first.key, kPathBasicsUnitKey);
      expect(
        units.first.lessons.first.words.map((w) => w.text),
        contains('über'),
      );
    });

    test('grammar words in Level 2+ go to Everyday, not Basics', () {
      // Ranks 501 and 502 are in Level 2; grammar words there are not special.
      final words = [
        _w('über', 501, pos: 'prep'), // grammar, Level 2 → Everyday
        _w('Hand', 502, pos: 'noun'),
      ];
      final path = PathGenerator.generate(language: 'de', words: words);
      final unitKeys = path.levels.first.units.map((u) => u.key).toList();
      expect(unitKeys, isNot(contains(kPathBasicsUnitKey)));
      expect(unitKeys, contains(kPathEverydayUnitKey));
    });

    test('all five grammar POS tags end up in Basics for Level 1', () {
      // 10 grammar words (2 of each POS) so the bucket survives the merge.
      final words = _tenGrammarWords(startRank: 1);
      final path = PathGenerator.generate(language: 'de', words: words);
      expect(path.levels.first.units.first.key, kPathBasicsUnitKey);
      expect(path.levels.first.units.first.wordCount, 10);
    });

    // ── category units ─────────────────────────────────────────────────────

    test('words with categories form named units', () {
      // 10 words per category to avoid merge.
      final words = [
        for (int i = 0; i < 10; i++) _w('body$i', i + 1, catKey: 'body'),
        for (int i = 0; i < 10; i++) _w('animal$i', i + 11, catKey: 'animals'),
      ];
      final path = PathGenerator.generate(language: 'de', words: words);
      final unitKeys = path.levels.first.units.map((u) => u.key).toList();
      expect(unitKeys, contains('animals'));
      expect(unitKeys, contains('body'));
    });

    test('category units are ordered by key for determinism', () {
      // 10 words per category to avoid merge.
      final words = [
        for (int i = 0; i < 10; i++) _w('z$i', i + 1, catKey: 'zzz'),
        for (int i = 0; i < 10; i++) _w('a$i', i + 11, catKey: 'aaa'),
        for (int i = 0; i < 10; i++) _w('m$i', i + 21, catKey: 'mmm'),
      ];
      final path = PathGenerator.generate(language: 'de', words: words);
      final keys = path.levels.first.units.map((u) => u.key).toList();
      expect(keys, ['aaa', 'mmm', 'zzz']);
    });

    test('uncategorised words go to Everyday unit', () {
      // 10 uncategorised words → Everyday.
      final words = List.generate(10, (i) => _w('word$i', i + 1));
      final path = PathGenerator.generate(language: 'de', words: words);
      expect(
        path.levels.first.units.any((u) => u.key == kPathEverydayUnitKey),
        isTrue,
      );
    });

    test('Everyday unit is always last', () {
      final words = [
        for (int i = 0; i < 10; i++) _w('body$i', i + 1, catKey: 'body'),
        _w('Word', 20), // uncategorised → Everyday
      ];
      final path = PathGenerator.generate(language: 'de', words: words);
      final units = path.levels.first.units;
      expect(units.last.key, kPathEverydayUnitKey);
    });

    // ── small-unit merging ─────────────────────────────────────────────────

    test(
      'unit with fewer than lessonSize words is merged into the next unit',
      () {
        // 'aaa' has 3 words (< 10) → should merge into 'bbb' (12 words total).
        // 'bbb' has 10 words, so after receiving 3 from 'aaa' it has 13 → 2 lessons.
        final words = [
          for (int i = 0; i < 3; i++) _w('aaa$i', i + 1, catKey: 'aaa'),
          for (int i = 0; i < 10; i++) _w('bbb$i', i + 10, catKey: 'bbb'),
        ];
        final path = PathGenerator.generate(language: 'de', words: words);
        final units = path.levels.first.units;
        // 'aaa' disappears; 'bbb' absorbs all 13 words.
        expect(units.any((u) => u.key == 'aaa'), isFalse);
        expect(units.any((u) => u.key == 'bbb'), isTrue);
        final bbb = units.firstWhere((u) => u.key == 'bbb');
        expect(bbb.wordCount, 13);
      },
    );

    test(
      'merged unit retains frequency-rank order across both source buckets',
      () {
        // 'aaa' has 2 words at ranks 5 and 15; 'bbb' has 10 words at ranks 1–4
        // and 6–11.  After merging 'aaa' into 'bbb' the combined 12 words
        // must be sorted by rank.
        final words = [
          _w('aaa0', 5, catKey: 'aaa'),
          _w('aaa1', 15, catKey: 'aaa'),
          for (int i = 0; i < 4; i++) _w('bbb${i}a', i + 1, catKey: 'bbb'),
          for (int i = 0; i < 6; i++) _w('bbb${i}b', i + 6, catKey: 'bbb'),
        ];
        final path = PathGenerator.generate(language: 'de', words: words);
        final bbb = path.levels.first.units.firstWhere((u) => u.key == 'bbb');
        final allRanks = bbb.lessons
            .expand((l) => l.words)
            .map((w) => w.freqRank)
            .toList();
        expect(allRanks, equals([...allRanks]..sort()));
      },
    );

    test('chain of small units collapses: each absorbs the next until large enough', () {
      // All three single-word category units are < 10 → they chain-merge until
      // combined ≥ 10 words.  With lessonSize=4 and bandSize=100 for isolation.
      // 'aa' 3 words, 'bb' 3 words, 'cc' 4 words → chain: aa(3)+bb(3)=6<4? No,
      // 6 >= 4 so aa merges into bb (6 words >= 4).  bb(6) >= 4 so bb stays.
      // cc(4) >= 4 so cc stays.  Result: 'bb' (6 words), 'cc' (4 words).
      final words = [
        for (int i = 0; i < 3; i++) _w('aa$i', i + 1, catKey: 'aa'),
        for (int i = 0; i < 3; i++) _w('bb$i', i + 10, catKey: 'bb'),
        for (int i = 0; i < 4; i++) _w('cc$i', i + 20, catKey: 'cc'),
      ];
      final path = PathGenerator.generate(
        language: 'de',
        words: words,
        bandSize: 100,
        lessonSize: 4, // lower threshold for a focused test
      );
      final units = path.levels.first.units;
      // 'aa' disappears into 'bb'; 'cc' stays.
      expect(units.any((u) => u.key == 'aa'), isFalse);
      expect(units.firstWhere((u) => u.key == 'bb').wordCount, 6);
      expect(units.firstWhere((u) => u.key == 'cc').wordCount, 4);
    });

    test(
      'last small category unit merges into Everyday when no next unit exists',
      () {
        // 'body' has 3 words (< 10), and it is the only category unit → no next
        // bucket → its words spill into Everyday.
        final words = [
          for (int i = 0; i < 3; i++) _w('body$i', i + 1, catKey: 'body'),
          for (int i = 0; i < 10; i++)
            _w('everyday$i', i + 10), // uncategorised
        ];
        final path = PathGenerator.generate(language: 'de', words: words);
        final units = path.levels.first.units;
        // 'body' vanishes; Everyday absorbs the 3 words (total = 13).
        expect(units.any((u) => u.key == 'body'), isFalse);
        final everyday = units.firstWhere((u) => u.key == kPathEverydayUnitKey);
        expect(everyday.wordCount, 13);
      },
    );

    test('Everyday unit itself is never merged (stays even with < lessonSize words)', () {
      // Everyday has 2 words; no next unit → stays as a single partial lesson.
      final words = [
        for (int i = 0; i < 10; i++) _w('body$i', i + 1, catKey: 'body'),
        _w('ev0', 20), // uncategorised
        _w('ev1', 21),
      ];
      final path = PathGenerator.generate(language: 'de', words: words);
      final everyday = path.levels.first.units.firstWhere(
        (u) => u.key == kPathEverydayUnitKey,
      );
      expect(everyday.wordCount, 2);
      expect(everyday.lessons.length, 1); // one partial lesson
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
        for (int i = 0; i < 10; i++) _w('w$i', (10 - i)), // ranks 10 down to 1
      ];
      final path = PathGenerator.generate(language: 'de', words: words);
      final lesson = path.levels.first.units.first.lessons.first;
      final ranks = lesson.words.map((w) => w.freqRank).toList();
      expect(ranks, equals([...ranks]..sort()));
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

    // ── 500-word level fixture ─────────────────────────────────────────────

    test('500-word level with 15 category units produces correct lesson count', () {
      // Simulate a realistic level 1: 15 categories × 33 words each = 495 words
      // + 5 uncategorised = 500 total.  Each unit has 33 words → 4 lessons
      // (10+10+10+3).  Everyday has 5 words < 10 and is never merged.
      final List<PathWord> words = [];
      int rank = 1;
      for (int c = 0; c < 15; c++) {
        for (int w = 0; w < 33; w++) {
          words.add(_w('cat${c}_w$w', rank++, catKey: 'cat$c'));
        }
      }
      for (int i = 0; i < 5; i++) {
        words.add(_w('everyday$i', rank++)); // uncategorised
      }

      final path = PathGenerator.generate(
        language: 'de',
        words: words,
        bandSize: 500,
        levelCount: 1,
      );

      expect(path.levels.length, 1);
      expect(path.totalWords, 500);

      // Each 33-word unit: ceil(33/10)=4 lessons; 15 units = 60 lessons.
      // Everyday: 5 words = 1 lesson.  Total = 61.
      expect(path.totalLessons, 61);

      // No category unit should have been merged (each has 33 words ≥ 10).
      final unitKeys = path.levels.first.units.map((u) => u.key).toList();
      for (int c = 0; c < 15; c++) {
        expect(unitKeys, contains('cat$c'));
      }
    });
  });
}
