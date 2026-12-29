/// Unit tests for [DriftVocabRepository].
///
/// Each test uses a fresh in-memory [UserDatabase] created via
/// [UserDatabase.forTesting] with [NativeDatabase.memory], so tests are
/// isolated and do not touch the filesystem.
///
/// Test 16 uses the raw `sqlite3` package to simulate a v1 schema and verify
/// the migration INSERT SQL independently of Drift.
///
/// Architecture position: test layer.
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as raw_sqlite;

import 'package:lexi_loom/data/repositories/drift_vocab_list_repository.dart';
import 'package:lexi_loom/data/repositories/drift_vocab_repository.dart';
import 'package:lexi_loom/data/repositories/vocab_repository.dart';
import 'package:lexi_loom/data/user_database.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/// Creates a fresh in-memory [DriftVocabRepository] for a single test.
///
/// Returns both the repository and the underlying database so the caller can
/// close the connection in [tearDown].
({DriftVocabRepository repo, UserDatabase db}) _makeRepo() {
  final db = UserDatabase.forTesting(NativeDatabase.memory());
  return (repo: DriftVocabRepository(db), db: db);
}

/// Convenience wrapper: adds a German entry with the given [gloss].
Future<void> _addDe(
  DriftVocabRepository repo,
  String headword,
  String gloss, {
  String? category,
}) => repo.add(
  language: 'de',
  headwordText: headword,
  englishGloss: gloss,
  categoryName: category,
);

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  late DriftVocabRepository repo;
  late UserDatabase db;

  setUp(() {
    final r = _makeRepo();
    repo = r.repo;
    db = r.db;
  });

  tearDown(() async => db.close());

  // -------------------------------------------------------------------------
  // 1. add() inserts a row
  // -------------------------------------------------------------------------
  test('add() inserts a row', () async {
    await _addDe(repo, 'Hand', 'hand');
    final rows = await repo.findByWord('de', 'Hand');
    expect(rows, hasLength(1));
    expect(rows.first.headwordText, 'Hand');
    expect(rows.first.language, 'de');
    expect(rows.first.englishGloss, 'hand');
  });

  // -------------------------------------------------------------------------
  // 2. add() same triple → still one row
  // -------------------------------------------------------------------------
  test(
    'add() same (language, headwordText, englishGloss) twice → one row',
    () async {
      await _addDe(repo, 'Hand', 'hand');
      await _addDe(repo, 'Hand', 'hand'); // duplicate — should be a no-op
      final rows = await repo.findByWord('de', 'Hand');
      expect(rows, hasLength(1));
    },
  );

  // -------------------------------------------------------------------------
  // 3. add() with different gloss → two separate rows
  // -------------------------------------------------------------------------
  test('add() with different englishGloss → two separate rows', () async {
    await _addDe(repo, 'Hand', 'hand');
    await _addDe(repo, 'Hand', 'handwriting');
    final rows = await repo.findByWord('de', 'Hand');
    expect(rows, hasLength(2));
    expect(
      rows.map((r) => r.englishGloss),
      containsAll(['hand', 'handwriting']),
    );
  });

  // -------------------------------------------------------------------------
  // 4. watchAnyAdded() — false before add, true after
  // -------------------------------------------------------------------------
  test('watchAnyAdded() returns false before add, true after', () async {
    // Before add: stream should emit false immediately.
    expect(await repo.watchAnyAdded('de', 'Hand').first, isFalse);

    await _addDe(repo, 'Hand', 'hand');

    // After add: allow the event loop to propagate the change.
    await Future<void>.delayed(Duration.zero);
    expect(await repo.watchAnyAdded('de', 'Hand').first, isTrue);
  });

  // -------------------------------------------------------------------------
  // 5. watchIsAdded() — false before, true after matching, false for other gloss
  // -------------------------------------------------------------------------
  test('watchIsAdded() false before add, true after matching, false for different gloss', () async {
    expect(await repo.watchIsAdded('de', 'Hand', 'hand').first, isFalse);

    await _addDe(repo, 'Hand', 'hand');
    await Future<void>.delayed(Duration.zero);

    expect(await repo.watchIsAdded('de', 'Hand', 'hand').first, isTrue);
    // A different gloss was not added — should still be false.
    expect(await repo.watchIsAdded('de', 'Hand', 'handwriting').first, isFalse);
  });

  // -------------------------------------------------------------------------
  // 6. removeById() deletes the row
  // -------------------------------------------------------------------------
  test('removeById() deletes the row', () async {
    await _addDe(repo, 'Hand', 'hand');
    final rows = await repo.findByWord('de', 'Hand');
    expect(rows, hasLength(1));

    await repo.removeById(rows.first.id);

    expect(await repo.findByWord('de', 'Hand'), isEmpty);
  });

  // -------------------------------------------------------------------------
  // 7. removeByKey() deletes by durable triple
  // -------------------------------------------------------------------------
  test('removeByKey() deletes the matching row only', () async {
    await _addDe(repo, 'Hand', 'hand');
    await _addDe(repo, 'Hand', 'handwriting');

    await repo.removeByKey('de', 'Hand', 'hand');

    final rows = await repo.findByWord('de', 'Hand');
    expect(rows, hasLength(1));
    expect(rows.first.englishGloss, 'handwriting');
  });

  // -------------------------------------------------------------------------
  // 8. findByWord() returns all rows for a headword across glosses
  // -------------------------------------------------------------------------
  test('findByWord() returns all rows across different glosses', () async {
    await _addDe(repo, 'Hand', 'hand');
    await _addDe(repo, 'Hand', 'handwriting');
    await _addDe(repo, 'Hand', 'influence');

    final rows = await repo.findByWord('de', 'Hand');
    expect(rows, hasLength(3));
  });

  // -------------------------------------------------------------------------
  // 9. watchAll() without filter returns all rows
  // -------------------------------------------------------------------------
  test('watchAll() without filter returns all rows', () async {
    await _addDe(repo, 'Hand', 'hand');
    await repo.add(language: 'es', headwordText: 'casa', englishGloss: 'house');

    final rows = await repo.watchAll().first;
    expect(rows, hasLength(2));
  });

  // -------------------------------------------------------------------------
  // 10. watchAll(language: 'de') returns only German rows
  // -------------------------------------------------------------------------
  test('watchAll(language: de) returns only German rows', () async {
    await _addDe(repo, 'Hand', 'hand');
    await repo.add(language: 'es', headwordText: 'casa', englishGloss: 'house');

    final rows = await repo.watchAll(language: 'de').first;
    expect(rows, hasLength(1));
    expect(rows.first.language, 'de');
  });

  // -------------------------------------------------------------------------
  // 11. watchAll(category: 'Finance') returns rows with that category
  // -------------------------------------------------------------------------
  test('watchAll(category: Finance) returns only Finance rows', () async {
    await _addDe(repo, 'Aktie', 'stock', category: 'Finance');
    await _addDe(repo, 'Hand', 'hand'); // no category

    final rows = await repo.watchAll(category: 'Finance').first;
    expect(rows, hasLength(1));
    expect(rows.first.headwordText, 'Aktie');
  });

  // -------------------------------------------------------------------------
  // 12. watchAll(category: kVocabUncategorized) returns null-category rows
  // -------------------------------------------------------------------------
  test('watchAll(category: kVocabUncategorized) returns rows where categoryName is null', () async {
    await _addDe(repo, 'Aktie', 'stock', category: 'Finance');
    await _addDe(repo, 'Hand', 'hand'); // categoryName is null

    final rows = await repo.watchAll(category: kVocabUncategorized).first;
    expect(rows, hasLength(1));
    expect(rows.first.headwordText, 'Hand');
  });

  // -------------------------------------------------------------------------
  // 13. watchLanguageCounts() returns correct counts per language
  // -------------------------------------------------------------------------
  test('watchLanguageCounts() returns correct per-language counts', () async {
    await _addDe(repo, 'Hand', 'hand');
    await _addDe(repo, 'Hund', 'dog');
    await repo.add(language: 'es', headwordText: 'casa', englishGloss: 'house');

    final counts = await repo.watchLanguageCounts().first;
    expect(counts['de'], 2);
    expect(counts['es'], 1);
  });

  // -------------------------------------------------------------------------
  // 14. watchDistinctCategories() returns null and non-null categories
  // -------------------------------------------------------------------------
  test(
    'watchDistinctCategories() returns both null and named categories',
    () async {
      await _addDe(repo, 'Aktie', 'stock', category: 'Finance');
      await _addDe(repo, 'Hand', 'hand'); // null category
      await _addDe(repo, 'Essen', 'food', category: 'Food');

      final cats = await repo.watchDistinctCategories().first;
      // null (uncategorised), 'Finance', 'Food'
      expect(cats, containsAll(<String?>[null, 'Finance', 'Food']));
      expect(cats, hasLength(3));
    },
  );

  // -------------------------------------------------------------------------
  // 15. Default SRS values after insert
  // -------------------------------------------------------------------------
  test('Default SRS values are zero/null after insert', () async {
    await _addDe(repo, 'Hand', 'hand');
    final row = (await repo.findByWord('de', 'Hand')).first;

    expect(row.box, 0);
    expect(row.streak, 0);
    expect(row.dueAt, isNull);
    expect(row.lastReviewedAt, isNull);
    expect(row.masteredAt, isNull);
  });

  // -------------------------------------------------------------------------
  // 16. Migration SQL: v1 favorites → v2 vocab_entries (raw sqlite3)
  // -------------------------------------------------------------------------
  test(
    'Migration INSERT SQL correctly copies favorites into vocab_entries',
    () {
      // Open a plain (non-Drift) in-memory database to simulate v1 state.
      final raw_sqlite.Database rawDb = raw_sqlite.sqlite3.openInMemory();

      // Create the v1 favorites schema.
      rawDb.execute('''
        CREATE TABLE favorites (
          id INTEGER PRIMARY KEY,
          lemma_text TEXT,
          lang TEXT,
          lemma_id INTEGER,
          added_at TEXT
        )
      ''');

      rawDb.execute(
        "INSERT INTO favorites VALUES(1, 'Hand', 'de', 42, '2026-01-01T00:00:00')",
      );
      rawDb.execute(
        "INSERT INTO favorites VALUES(2, 'casa', 'es', NULL, '2026-02-01T00:00:00')",
      );

      // Create the v2 vocab_entries table (mirrors the Drift-generated DDL).
      rawDb.execute('''
        CREATE TABLE vocab_entries (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          language TEXT NOT NULL,
          headword_text TEXT NOT NULL,
          lemma_id INTEGER,
          english_gloss TEXT NOT NULL DEFAULT '',
          sense_label TEXT,
          category_name TEXT,
          added_at INTEGER NOT NULL DEFAULT (strftime('%s','now') * 1000),
          note TEXT,
          box INTEGER NOT NULL DEFAULT 0,
          streak INTEGER NOT NULL DEFAULT 0,
          due_at INTEGER,
          last_reviewed_at INTEGER,
          mastered_at INTEGER,
          UNIQUE (language, headword_text, english_gloss)
        )
      ''');

      // Run the exact migration INSERT from [UserDatabase.migration].
      rawDb.execute('''
        INSERT OR IGNORE INTO vocab_entries
          (language, headword_text, lemma_id, english_gloss, added_at)
        SELECT lang, lemma_text, lemma_id, '', added_at
        FROM favorites
      ''');

      // Verify the migrated rows.
      final rows = rawDb.select('SELECT * FROM vocab_entries ORDER BY id');
      expect(rows, hasLength(2));

      final first = rows[0];
      expect(first['language'], 'de');
      expect(first['headword_text'], 'Hand');
      expect(first['lemma_id'], 42);
      expect(first['english_gloss'], '');
      expect(first['added_at'], '2026-01-01T00:00:00');

      final second = rows[1];
      expect(second['language'], 'es');
      expect(second['headword_text'], 'casa');
      expect(second['lemma_id'], isNull);
      expect(second['english_gloss'], '');

      rawDb.close();
    },
  );

  // ---------------------------------------------------------------------------
  // Two-way sync: markLearned drives both band and list counters
  // ---------------------------------------------------------------------------
  //
  // Both [watchLearnedCountInBand] and [watchLearnedCountInList] read the same
  // [learned_at] column in [vocab_entries].  These tests verify that a single
  // [markLearned] call makes both counters increment — the "two-way sync" is
  // architectural (one source of truth), not a separate sync mechanism.

  group('markLearned — two-way sync with band and list counters', () {
    late DriftVocabRepository vocab;
    late DriftVocabListRepository lists;
    late UserDatabase db;

    setUp(() {
      db = UserDatabase.forTesting(NativeDatabase.memory());
      vocab = DriftVocabRepository(db);
      lists = DriftVocabListRepository(db);
    });

    tearDown(() => db.close());

    test('markLearned increments watchLearnedCountInBand', () async {
      // Add a word with a known freq_rank so it falls in band 1–500.
      await vocab.add(
        language: 'de',
        headwordText: 'Hand',
        englishGloss: 'hand',
      );

      // Before marking: count is 0.
      expect(await vocab.watchLearnedCountInBand('de', 1, 500).first, 0);

      // Mark learned with a rank inside the band.
      await vocab.markLearned(
        language: 'de',
        headwordText: 'Hand',
        englishGloss: 'hand',
        freqRank: 100,
      );

      // After marking: count is 1.
      expect(await vocab.watchLearnedCountInBand('de', 1, 500).first, 1);
    });

    test('markLearned increments watchLearnedCountInList', () async {
      // Add a word to vocabulary.
      await vocab.add(
        language: 'de',
        headwordText: 'Wasser',
        englishGloss: 'water',
      );
      final entries = await vocab.findByWord('de', 'Wasser');
      expect(entries, hasLength(1));
      final int entryId = entries.first.id;

      // Create a list and add the entry to it.
      final int listId = await lists.createList('Test List', 'de');
      await lists.addEntryToList(listId, entryId);

      // Before marking: count is 0.
      expect(await vocab.watchLearnedCountInList(listId).first, 0);

      // Mark learned via the same (language, headwordText, englishGloss) triple
      // that links back to the vocab_entry through the unique constraint.
      await vocab.markLearned(
        language: 'de',
        headwordText: 'Wasser',
        englishGloss: 'water',
      );

      // The same learned_at column now makes the list counter reflect the update.
      expect(await vocab.watchLearnedCountInList(listId).first, 1);
    });

    test(
      'markLearned on a word not in the list does not change list count',
      () async {
        await vocab.add(
          language: 'de',
          headwordText: 'Brot',
          englishGloss: 'bread',
        );
        await vocab.add(
          language: 'de',
          headwordText: 'Milch',
          englishGloss: 'milk',
        );

        final milchEntries = await vocab.findByWord('de', 'Milch');
        final int milchId = milchEntries.first.id;

        // List contains only Milch.
        final int listId = await lists.createList('Food', 'de');
        await lists.addEntryToList(listId, milchId);

        // Mark Brot (not in the list) as learned.
        await vocab.markLearned(
          language: 'de',
          headwordText: 'Brot',
          englishGloss: 'bread',
          freqRank: 200,
        );

        // List counter stays 0 because Brot is not a list member.
        expect(await vocab.watchLearnedCountInList(listId).first, 0);
      },
    );
  });
}
