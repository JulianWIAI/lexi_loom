/// Unit tests for [DriftVocabListRepository] and the cascade-delete behaviour
/// of [DriftVocabRepository] regarding list membership.
///
/// Each test uses a fresh in-memory [UserDatabase] created via
/// [UserDatabase.forTesting] with [NativeDatabase.memory], so tests are
/// isolated and do not touch the filesystem.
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

/// Creates a fresh in-memory database with both repositories for a single test.
({DriftVocabRepository vocab, DriftVocabListRepository lists, UserDatabase db})
_makeRepos() {
  final db = UserDatabase.forTesting(NativeDatabase.memory());
  return (
    vocab: DriftVocabRepository(db),
    lists: DriftVocabListRepository(db),
    db: db,
  );
}

/// Adds a German vocab entry and returns its [VocabEntry.id].
Future<int> _addEntry(
  DriftVocabRepository vocab,
  String headword, {
  String gloss = 'gloss',
}) async {
  await vocab.add(language: 'de', headwordText: headword, englishGloss: gloss);
  final rows = await vocab.findByWord('de', headword);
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

  // â”€â”€ List CRUD â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  test('createList() creates a list that appears in watchLists()', () async {
    final id = await lists.createList('Travel words', 'de');
    final all = await lists.watchLists().first;
    expect(all, hasLength(1));
    expect(all.first.id, id);
    expect(all.first.name, 'Travel words');
    expect(all.first.color, isNull);
  });

  test('createList() with color stores the color', () async {
    await lists.createList('Animals', 'de', color: '#FF5722');
    final all = await lists.watchLists().first;
    expect(all.first.color, '#FF5722');
  });

  test('renameList() updates the list name', () async {
    final id = await lists.createList('Old name', 'de');
    await lists.renameList(id, 'New name');
    final all = await lists.watchLists().first;
    expect(all.first.name, 'New name');
  });

  test('recolorList() sets and clears the color', () async {
    final id = await lists.createList('Foods', 'de');
    await lists.recolorList(id, '#4CAF50');
    final colored = await lists.watchLists().first;
    expect(colored.first.color, '#4CAF50');

    await lists.recolorList(id, null);
    final cleared = await lists.watchLists().first;
    expect(cleared.first.color, isNull);
  });

  test('deleteList() removes the list from watchLists()', () async {
    final id = await lists.createList('To delete', 'de');
    await lists.deleteList(id);
    final all = await lists.watchLists().first;
    expect(all, isEmpty);
  });

  // â”€â”€ List membership â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  test('addEntryToList() â€” entry appears in watchEntriesForList()', () async {
    final listId = await lists.createList('My list', 'de');
    final entryId = await _addEntry(vocab, 'Hand');

    await lists.addEntryToList(listId, entryId);

    final entries = await lists.watchEntriesForList(listId).first;
    expect(entries, hasLength(1));
    expect(entries.first.headwordText, 'Hand');
  });

  test(
    'addEntryToList() twice with same pair is a no-op (INSERT OR IGNORE)',
    () async {
      final listId = await lists.createList('My list', 'de');
      final entryId = await _addEntry(vocab, 'Hand');

      await lists.addEntryToList(listId, entryId);
      await lists.addEntryToList(listId, entryId); // duplicate â€” no exception

      final entries = await lists.watchEntriesForList(listId).first;
      expect(entries, hasLength(1));
    },
  );

  test('removeEntryFromList() removes the membership only', () async {
    final listId = await lists.createList('My list', 'de');
    final entryId = await _addEntry(vocab, 'Hand');
    await lists.addEntryToList(listId, entryId);

    await lists.removeEntryFromList(listId, entryId);

    final entries = await lists.watchEntriesForList(listId).first;
    expect(entries, isEmpty);
    // The vocab entry itself must still exist.
    final still = await vocab.findByWord('de', 'Hand');
    expect(still, hasLength(1));
  });

  test('entry can belong to multiple lists simultaneously', () async {
    final listA = await lists.createList('List A', 'de');
    final listB = await lists.createList('List B', 'de');
    final entryId = await _addEntry(vocab, 'Hand');

    await lists.addEntryToList(listA, entryId);
    await lists.addEntryToList(listB, entryId);

    final inA = await lists.watchEntriesForList(listA).first;
    final inB = await lists.watchEntriesForList(listB).first;
    expect(inA, hasLength(1));
    expect(inB, hasLength(1));

    final listIds = await lists.watchListIdsForEntry(entryId).first;
    expect(listIds, containsAll([listA, listB]));
  });

  test('translation pairs stay separate and source-side saves join their pair list', () async {
    final spanish = await lists.saveTranslation(
      listName: '→ Español',
      sourceLanguage: 'de',
      targetLanguage: 'es',
      entryLanguage: 'es',
      headwordText: 'hola',
      englishGloss: 'hallo',
    );
    final english = await lists.saveTranslation(
      listName: '→ English',
      sourceLanguage: 'de',
      targetLanguage: 'en',
      entryLanguage: 'en',
      headwordText: 'hello',
      englishGloss: 'hallo',
    );
    final sourceSide = await lists.saveTranslation(
      listName: '→ Español',
      sourceLanguage: 'de',
      targetLanguage: 'es',
      entryLanguage: 'de',
      headwordText: 'hallo',
      englishGloss: 'hola',
    );

    expect(sourceSide.listId, spanish.listId);
    expect(english.listId, isNot(spanish.listId));

    final allLists = await lists.watchLists().first;
    expect(
      allLists.map((list) => (list.sourceLanguage, list.language)).toSet(),
      {('de', 'es'), ('de', 'en')},
    );
    expect(
      (await lists.watchListsForLanguage('de').first).map((list) => list.id),
      contains(spanish.listId),
    );
    expect(
      (await lists.watchListsForLanguage('es').first).map((list) => list.id),
      contains(spanish.listId),
    );

    final spanishEntries = await vocab.findSessionEntries(
      listId: spanish.listId,
      cap: 10,
      dueBefore: DateTime.now().millisecondsSinceEpoch,
    );
    final englishEntries = await vocab.findSessionEntries(
      listId: english.listId,
      cap: 10,
      dueBefore: DateTime.now().millisecondsSinceEpoch,
    );
    expect(spanishEntries.map((entry) => entry.headwordText).toSet(), {
      'hola',
      'hallo',
    });
    expect(englishEntries.map((entry) => entry.headwordText).toSet(), {
      'hello',
    });
  });

  test(
    'custom cards persist optional details in their target pair list',
    () async {
      final saved = await lists.saveCustomCard(
        listName: '→ Español',
        sourceLanguage: 'de',
        targetLanguage: 'es',
        sourceWord: 'die Katze',
        targetWord: 'gato',
        categoryName: 'Animals',
        definition: 'A small domesticated feline.',
        wordType: 'Noun',
        exampleSentence: 'El gato duerme.',
      );

      final DriftVocabListRepository reloadedLists = DriftVocabListRepository(
        db,
      );
      final VocabList pairList = (await reloadedLists.watchLists().first)
          .singleWhere(
            (list) =>
                list.sourceLanguage == 'de' &&
                list.language == 'es' &&
                list.name == '→ Español',
          );
      final VocabEntry entry =
          (await reloadedLists.watchEntriesForList(pairList.id).first).single;

      expect(pairList.id, saved.listId);
      expect(entry.id, saved.entryId);
      expect(entry.language, 'es');
      expect(entry.headwordText, 'gato');
      expect(entry.englishGloss, 'die Katze');
      expect(entry.categoryName, 'Animals');
      expect(entry.senseDefinition, 'A small domesticated feline.');
      expect(entry.wordType, 'Noun');
      expect(entry.exampleSentence, 'El gato duerme.');

      final session = await vocab.findSessionEntries(
        listId: pairList.id,
        cap: 10,
        dueBefore: DateTime.now().millisecondsSinceEpoch,
      );
      expect(session.map((word) => word.headwordText), ['gato']);
      final exported = await reloadedLists.exportList(pairList.id);
      expect(exported.entries.single.wordType, 'Noun');
      expect(exported.entries.single.exampleSentence, 'El gato duerme.');
    },
  );

  // â”€â”€ Delete-entry cascade â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  test(
    'VocabRepository.removeById() removes the entry from all lists',
    () async {
      final listA = await lists.createList('List A', 'de');
      final listB = await lists.createList('List B', 'de');
      final entryId = await _addEntry(vocab, 'Hand');
      await lists.addEntryToList(listA, entryId);
      await lists.addEntryToList(listB, entryId);

      await vocab.removeById(entryId);

      // List membership rows must be gone.
      final inA = await lists.watchEntriesForList(listA).first;
      final inB = await lists.watchEntriesForList(listB).first;
      expect(inA, isEmpty);
      expect(inB, isEmpty);
      // Vocab entry itself is gone.
      expect(await vocab.findByWord('de', 'Hand'), isEmpty);
    },
  );

  test(
    'VocabRepository.removeByKey() removes the entry from all lists',
    () async {
      final listId = await lists.createList('My list', 'de');
      final entryId = await _addEntry(vocab, 'Hund', gloss: 'dog');
      await lists.addEntryToList(listId, entryId);

      await vocab.removeByKey('de', 'Hund', 'dog');

      expect(await lists.watchEntriesForList(listId).first, isEmpty);
      expect(await vocab.findByWord('de', 'Hund'), isEmpty);
    },
  );

  // â”€â”€ Delete-list cascade â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  test(
    'deleteList() removes memberships but NOT the vocab entries themselves',
    () async {
      final listId = await lists.createList('To delete', 'de');
      final entryId = await _addEntry(vocab, 'Katze');
      await lists.addEntryToList(listId, entryId);

      await lists.deleteList(listId);

      // List and memberships are gone.
      expect(await lists.watchLists().first, isEmpty);
      // Vocab entry still exists.
      final still = await vocab.findByWord('de', 'Katze');
      expect(still, hasLength(1));
    },
  );

  test(
    'deleting one list leaves another list and its entries intact',
    () async {
      final listA = await lists.createList('Keep me', 'de');
      final listB = await lists.createList('Delete me', 'de');
      final entryId = await _addEntry(vocab, 'Hund');
      await lists.addEntryToList(listA, entryId);
      await lists.addEntryToList(listB, entryId);

      await lists.deleteList(listB);

      final remaining = await lists.watchLists().first;
      expect(remaining, hasLength(1));
      expect(remaining.first.name, 'Keep me');
      // Entry is still a member of list A.
      final inA = await lists.watchEntriesForList(listA).first;
      expect(inA, hasLength(1));
    },
  );

  // â”€â”€ Vocab-tab list filter â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  test('watchEntriesForList() returns only entries in that list', () async {
    final listId = await lists.createList('Animals', 'de');
    final handId = await _addEntry(vocab, 'Hand');
    final hundId = await _addEntry(vocab, 'Hund');
    await _addEntry(vocab, 'Katze'); // not added to the list

    await lists.addEntryToList(listId, handId);
    await lists.addEntryToList(listId, hundId);

    final entries = await lists.watchEntriesForList(listId).first;
    final texts = entries.map((e) => e.headwordText).toSet();
    expect(texts, containsAll(['Hand', 'Hund']));
    expect(texts, isNot(contains('Katze')));
  });

  // â”€â”€ Practice queue limited to a list â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  test(
    'VocabRepository.findSessionEntries(listId:) returns only list members',
    () async {
      final listId = await lists.createList('Practice list', 'de');
      final handId = await _addEntry(vocab, 'Hand');
      await _addEntry(vocab, 'Hund'); // new entry NOT in the list
      await lists.addEntryToList(listId, handId);

      final now = DateTime.now().millisecondsSinceEpoch;
      final session = await vocab.findSessionEntries(
        listId: listId,
        cap: 10,
        dueBefore: now,
      );

      expect(session, hasLength(1));
      expect(session.first.headwordText, 'Hand');
    },
  );

  test('VocabRepository.findSessionEntries(listId:) with empty list returns nothing', () async {
    final listId = await lists.createList('Empty list', 'de');
    await _addEntry(vocab, 'Hand'); // in db but not the list

    final now = DateTime.now().millisecondsSinceEpoch;
    final session = await vocab.findSessionEntries(
      listId: listId,
      cap: 10,
      dueBefore: now,
    );

    expect(session, isEmpty);
  });

  // â”€â”€ exportList â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  test('path saves promote an existing list and add missing words', () async {
    final int existingListId = await lists.createList('Basics', 'de');
    final int handId = await _addEntry(vocab, 'Hand', gloss: 'hand');
    await lists.addEntryToList(existingListId, handId);

    final result = await lists.createListFromWords(
      name: 'Basics',
      language: 'de',
      source: 'path',
      words: const [
        (headwordText: 'Hand', englishGloss: 'hand', freqRank: 1),
        (headwordText: 'Haus', englishGloss: 'house', freqRank: 2),
      ],
    );

    expect(result.listId, existingListId);
    expect(result.alreadyExisted, isTrue);
    final VocabList list = (await lists.watchLists().first).single;
    expect(list.source, 'path');
    final entries = await lists.watchEntriesForList(existingListId).first;
    expect(
      entries.map((entry) => entry.headwordText),
      containsAll(['Hand', 'Haus']),
    );
    expect(entries, hasLength(2));
  });

  test('category saves create guided-source lists', () async {
    final result = await lists.createListFromWords(
      name: 'Animals',
      language: 'de',
      source: 'category',
      words: const [(headwordText: 'Hund', englishGloss: 'dog', freqRank: 1)],
    );

    expect(result.alreadyExisted, isFalse);
    final VocabList list = (await lists.watchLists().first).single;
    expect(list.source, 'category');
    expect(await lists.watchEntriesForList(result.listId).first, hasLength(1));
  });

  test('exportList() returns name and entries as plain data', () async {
    final listId = await lists.createList('My export', 'de', color: '#FF5722');
    final id1 = await _addEntry(vocab, 'Hand', gloss: 'hand');
    final id2 = await _addEntry(vocab, 'Auge', gloss: 'eye');
    await lists.addEntryToList(listId, id1);
    await lists.addEntryToList(listId, id2);

    final export = await lists.exportList(listId);
    expect(export.name, 'My export');
    expect(export.entries, hasLength(2));
    // Entries are ordered by headword alphabetically.
    expect(export.entries.first.headwordText, 'Auge');
    expect(export.entries.last.headwordText, 'Hand');
  });

  test('exportList() throws StateError for unknown id', () async {
    expect(() => lists.exportList(999), throwsStateError);
  });
}
