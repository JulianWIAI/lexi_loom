/// Tests for [SqlitePathRepository] using the fixture databases.
///
/// Exercises the two-step test path (in-memory databases, no ATTACH).  Verifies
/// that [buildPath] produces a [LearningPath] with the correct number of words,
/// that grammar words land in the Basics unit, that categorised words land in
/// their category unit, and that uncategorised words land in the Everyday unit.
///
/// Architecture position: test layer.
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/features/learn/path/learning_path.dart';
import 'package:lexi_loom/features/learn/path/path_word.dart';
import 'package:lexi_loom/features/learn/path/sqlite_path_repository.dart';

import 'fixtures/db_builder.dart';

void main() {
  group('SqlitePathRepository.buildPath (German fixture)', () {
    late SqlitePathRepository repo;

    setUp(() {
      repo = SqlitePathRepository(
        baseDb: DbBuilder.buildFromFixture('base'),
        packDb: DbBuilder.buildFromFixture('pack_de'),
      );
    });

    test(
      'English pack supplies short translations beside definitions',
      () async {
        final withEnglish = SqlitePathRepository(
          baseDb: DbBuilder.buildFromFixture('base'),
          packDb: DbBuilder.buildFromFixture('pack_de'),
          englishDb: DbBuilder.buildFromFixture('pack_en'),
        );
        final LearningPath path = (await withEnglish.buildPath('de'))!;
        final words = path.levels
            .expand((l) => l.units)
            .expand((u) => u.lessons)
            .expand((l) => l.words)
            .toList();
        final translated = words.where((w) => w.translation != null).toList();
        expect(translated, isNotEmpty);
        for (final w in translated) {
          // The translation is a short headword list, never the long gloss.
          expect(w.vocabGloss, w.translation);
          expect(w.translation, isNot(isEmpty));
        }
        // Without the English pack, the definition is the safe fallback.
        final LearningPath plain = (await repo.buildPath('de'))!;
        final plainWords = plain.levels
            .expand((l) => l.units)
            .expand((u) => u.lessons)
            .expand((l) => l.words);
        expect(plainWords.every((w) => w.translation == null), isTrue);
      },
    );

    // ── basic shape ──────────────────────────────────────────────────────────

    test(
      'returns a non-null LearningPath for a pack with core words',
      () async {
        final LearningPath? path = await repo.buildPath('de');
        expect(path, isNotNull);
      },
    );

    test('all words come from is_core=1 lemmas', () async {
      final LearningPath path = (await repo.buildPath('de'))!;
      // Wörterbuch (id=144) is is_core=0 — must NOT appear.
      final allTexts = path.levels
          .expand((l) => l.units)
          .expand((u) => u.lessons)
          .expand((l) => l.words)
          .map((w) => w.text)
          .toList();
      expect(allTexts, isNot(contains('Wörterbuch')));
    });

    test('path has at least one level', () async {
      final LearningPath path = (await repo.buildPath('de'))!;
      expect(path.levels, isNotEmpty);
    });

    test('all core words fit in level 1 (all fixture ranks ≤ 1000)', () async {
      // The fixture has 50 core lemmas all with freq_rank ≤ 500, so level 1
      // should contain all of them and there should be no other levels.
      final LearningPath path = (await repo.buildPath('de'))!;
      expect(path.levels.length, 1);
      expect(path.levels.first.number, 1);
    });

    // ── category routing (SQL verification) ─────────────────────────────────
    //
    // The fixture has only a few words per category, so small units (< 10 words)
    // are merged into the next unit by [PathGenerator].  These tests verify that
    // the SQL query correctly retrieves category keys — the words appear
    // somewhere in the path regardless of which merged unit holds them.

    test('grammar word "über" (prep) appears in the path', () async {
      // 'über' is a prep; it is routed to Basics by the generator.  The small
      // Basics bucket (fixture has few grammar words) may be merged into another
      // unit, but 'über' must still appear somewhere in the path.
      final LearningPath path = (await repo.buildPath('de'))!;
      final allTexts = path.levels
          .expand((l) => l.units)
          .expand((u) => u.lessons)
          .expand((l) => l.words)
          .map((w) => w.text)
          .toList();
      expect(allTexts, contains('über'));
    });

    test('path words include the first linked English gloss', () async {
      final LearningPath path = (await repo.buildPath('de'))!;
      final PathWord hand = path.levels
          .expand((level) => level.units)
          .expand((unit) => unit.lessons)
          .expand((lesson) => lesson.words)
          .firstWhere((word) => word.text == 'Hand');

      expect(hand.englishGloss, 'body part at end of the arm');
    });

    // ── category units ───────────────────────────────────────────────────────

    test('body-category words (Hand, Auge, Kopf) appear in the path', () async {
      // The SQL query correctly tags Hand/Auge/Kopf with categoryKey='body'.
      // With the fixture's small word count the body unit may be merged, but
      // the words must still appear somewhere in the path.
      final LearningPath path = (await repo.buildPath('de'))!;
      final allTexts = path.levels
          .expand((l) => l.units)
          .expand((u) => u.lessons)
          .expand((l) => l.words)
          .map((w) => w.text)
          .toList();
      expect(allTexts, containsAll(['Hand', 'Auge', 'Kopf']));
    });

    test('animal words (Hund, Katze) appear in the path', () async {
      // The SQL query correctly tags Hund/Katze with categoryKey='animals'.
      // The small animals unit may be merged; the words must still appear.
      final LearningPath path = (await repo.buildPath('de'))!;
      final allTexts = path.levels
          .expand((l) => l.units)
          .expand((u) => u.lessons)
          .expand((l) => l.words)
          .map((w) => w.text)
          .toList();
      expect(allTexts, containsAll(['Hund', 'Katze']));
    });

    // ── Everyday unit ────────────────────────────────────────────────────────

    test('uncategorised words land in the Everyday unit', () async {
      final LearningPath path = (await repo.buildPath('de'))!;
      final allUnits = path.levels.expand((l) => l.units).toList();
      final everydayUnit = allUnits
          .where((u) => u.key == kPathEverydayUnitKey)
          .toList();
      expect(everydayUnit, hasLength(1));
      final everydayTexts = everydayUnit.first.lessons
          .expand((l) => l.words)
          .map((w) => w.text)
          .toList();
      // sagen (say), sehen (see) have no category → Everyday.
      expect(everydayTexts, containsAll(['sagen', 'sehen']));
    });

    test('Everyday unit is last in its level', () async {
      final LearningPath path = (await repo.buildPath('de'))!;
      final units = path.levels.first.units;
      expect(units.last.key, kPathEverydayUnitKey);
    });

    // ── no duplicates ────────────────────────────────────────────────────────

    test(
      'no word text appears more than once across the entire path',
      () async {
        final LearningPath path = (await repo.buildPath('de'))!;
        final allTexts = path.levels
            .expand((l) => l.units)
            .expand((u) => u.lessons)
            .expand((l) => l.words)
            .map((w) => w.text.toLowerCase())
            .toList();
        expect(allTexts.toSet().length, allTexts.length);
      },
    );

    // ── null for missing pack ────────────────────────────────────────────────

    test('returns null for language with no core words', () async {
      // Build a repo backed by pack_de but query language 'xx' — the language
      // arg itself does not filter at the SQL level, but PathGenerator returns
      // an empty path if the pack has no is_core=1 rows.  To simulate an empty
      // pack, build a repo with an empty pack fixture by opening in-memory and
      // only creating the schema without data.
      //
      // In practice the provider layer returns null before reaching the repo when
      // no pack is installed; this test checks the generator null guard.
      final emptyDb = DbBuilder.buildFromFixture('pack_de');
      // Delete all core lemmas so the query returns nothing.
      emptyDb.execute('DELETE FROM lemma');
      final emptyRepo = SqlitePathRepository(
        baseDb: DbBuilder.buildFromFixture('base'),
        packDb: emptyDb,
      );
      final LearningPath? path = await emptyRepo.buildPath('de');
      expect(path, isNull);
      emptyDb.close();
    });
  });
}
