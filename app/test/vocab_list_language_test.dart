/// Tests for the language-bound vocabulary list feature (schema v7, Bug 2).
///
/// Verifies:
///   1. createList stores the language and watchListsForLanguage filters by it.
///   2. addEntryToList throws when entry language doesn't match list language.
///   3. addEntryToList succeeds when languages match.
///   4. Lists with language = '' bypass the language-mismatch check.
///
/// Note: the v6→v7 migration split logic (multi-language lists renamed and
/// split) is verified on device during the phone checklist since simulating
/// a mid-upgrade database with Drift's in-memory API requires raw SQL seeding
/// that duplicates the migration logic itself.
///
/// Architecture position: test layer.
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/data/repositories/drift_vocab_list_repository.dart';
import 'package:lexi_loom/data/repositories/drift_vocab_repository.dart';
import 'package:lexi_loom/data/user_database.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

({DriftVocabRepository vocab, DriftVocabListRepository lists, UserDatabase db})
_makeRepos() {
  final db = UserDatabase.forTesting(NativeDatabase.memory());
  return (
    vocab: DriftVocabRepository(db),
    lists: DriftVocabListRepository(db),
    db: db,
  );
}

/// Adds an entry for [lang] and returns its id.
Future<int> _addEntry(
  DriftVocabRepository vocab,
  String headword, {
  String lang = 'de',
  String gloss = 'gloss',
}) async {
  await vocab.add(language: lang, headwordText: headword, englishGloss: gloss);
  final rows = await vocab.findByWord(lang, headword);
  return rows.first.id;
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  late DriftVocabRepository vocab;
  late DriftVocabListRepository lists;
  late UserDatabase db;

  setUp(() {
    final r = _makeRepos();
    vocab = r.vocab;
    lists = r.lists;
    db = r.db;
  });

  tearDown(() async => db.close());

  // ── createList stores language ─────────────────────────────────────────────

  test(
    'createList stores the language and it appears in the VocabList row',
    () async {
      final id = await lists.createList('German list', 'de');
      final all = await lists.watchLists().first;
      expect(all, hasLength(1));
      expect(all.first.id, id);
      expect(all.first.language, 'de');
    },
  );

  // ── watchListsForLanguage ──────────────────────────────────────────────────

  test('watchListsForLanguage returns only lists for that language', () async {
    await lists.createList('German list', 'de');
    await lists.createList('French list', 'fr');
    await lists.createList('Spanish list', 'es');

    final deLists = await lists.watchListsForLanguage('de').first;
    expect(deLists, hasLength(1));
    expect(deLists.first.name, 'German list');

    final frLists = await lists.watchListsForLanguage('fr').first;
    expect(frLists, hasLength(1));
    expect(frLists.first.name, 'French list');

    final nlLists = await lists.watchListsForLanguage('nl').first;
    expect(nlLists, isEmpty);
  });

  test(
    'watchListsForLanguage does not return lists of other languages',
    () async {
      await lists.createList('German list', 'de');
      await lists.createList('French list', 'fr');

      final deLists = await lists.watchListsForLanguage('de').first;
      final names = deLists.map((l) => l.name).toList();
      expect(names, isNot(contains('French list')));
    },
  );

  // ── addEntryToList language mismatch ──────────────────────────────────────

  test('addEntryToList throws ArgumentError on language mismatch', () async {
    final listId = await lists.createList('German list', 'de');
    // Add a French entry and try to add it to a German list.
    final frEntryId = await _addEntry(
      vocab,
      'maison',
      lang: 'fr',
      gloss: 'house',
    );

    expect(() => lists.addEntryToList(listId, frEntryId), throwsArgumentError);
  });

  test('addEntryToList succeeds when languages match', () async {
    final listId = await lists.createList('German list', 'de');
    final deEntryId = await _addEntry(vocab, 'Hand', lang: 'de');

    await lists.addEntryToList(listId, deEntryId);

    final entries = await lists.watchEntriesForList(listId).first;
    expect(entries, hasLength(1));
    expect(entries.first.headwordText, 'Hand');
  });

  // ── Empty language bypasses mismatch check ─────────────────────────────────

  test("lists with language '' accept entries of any language", () async {
    // A list created before v7 has language = ''.  It must still work.
    final listId = await lists.createList('Legacy list', '');
    final deEntryId = await _addEntry(vocab, 'Hand', lang: 'de');
    final frEntryId = await _addEntry(
      vocab,
      'maison',
      lang: 'fr',
      gloss: 'house',
    );

    await lists.addEntryToList(listId, deEntryId);
    await lists.addEntryToList(listId, frEntryId);

    final entries = await lists.watchEntriesForList(listId).first;
    expect(entries, hasLength(2));
  });
}
