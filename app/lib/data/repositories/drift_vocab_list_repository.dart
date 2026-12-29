/// Drift implementation of [VocabListRepository].
///
/// Queries use Drift's type-safe API, including JOINs for list entries and
/// exports. Translator saves combine list, entry, and membership writes in one
/// transaction so a failed save cannot leave a partial pair list.
///
/// Architecture position: data/repositories layer.
library;

import 'package:drift/drift.dart';

import '../user_database.dart';
import 'vocab_list_repository.dart';

/// Concrete Drift-backed implementation of [VocabListRepository].
class DriftVocabListRepository implements VocabListRepository {
  /// Creates a repository backed by [db].
  const DriftVocabListRepository(this._db);

  final UserDatabase _db;

  // -------------------------------------------------------------------------
  // List CRUD
  // -------------------------------------------------------------------------

  @override
  Future<int> createList(String name, String language, {String? color}) => _db
      .into(_db.vocabLists)
      .insert(
        VocabListsCompanion.insert(
          name: name,
          language: Value(language),
          color: Value(color),
        ),
      );

  @override
  Future<({int listId, int entryId, bool entryCreated, bool membershipCreated})>
  saveTranslation({
    required String listName,
    required String sourceLanguage,
    required String targetLanguage,
    required String entryLanguage,
    required String headwordText,
    required String englishGloss,
  }) => _savePairEntry(
    listName: listName,
    sourceLanguage: sourceLanguage,
    targetLanguage: targetLanguage,
    entryLanguage: entryLanguage,
    headwordText: headwordText,
    englishGloss: englishGloss,
  );

  @override
  Future<({int listId, int entryId, bool entryCreated, bool membershipCreated})>
  saveCustomCard({
    required String listName,
    required String sourceLanguage,
    required String targetLanguage,
    required String sourceWord,
    required String targetWord,
    String? categoryName,
    String? definition,
    String? wordType,
    String? exampleSentence,
  }) => _savePairEntry(
    listName: listName,
    sourceLanguage: sourceLanguage,
    targetLanguage: targetLanguage,
    entryLanguage: targetLanguage,
    headwordText: targetWord,
    englishGloss: sourceWord,
    categoryName: categoryName,
    definition: definition,
    wordType: wordType,
    exampleSentence: exampleSentence,
  );

  Future<({int listId, int entryId, bool entryCreated, bool membershipCreated})>
  _savePairEntry({
    required String listName,
    required String sourceLanguage,
    required String targetLanguage,
    required String entryLanguage,
    required String headwordText,
    required String englishGloss,
    String? categoryName,
    String? definition,
    String? wordType,
    String? exampleSentence,
  }) async {
    if (sourceLanguage == targetLanguage) {
      throw ArgumentError.value(
        sourceLanguage,
        'sourceLanguage',
        'Source and target languages must differ.',
      );
    }
    if (entryLanguage != sourceLanguage && entryLanguage != targetLanguage) {
      throw ArgumentError.value(
        entryLanguage,
        'entryLanguage',
        'Entry language must be the source or target language.',
      );
    }

    return _db.transaction(() async {
      final VocabList? existingList =
          await (_db.select(_db.vocabLists)..where(
                (list) =>
                    list.sourceLanguage.equals(sourceLanguage) &
                    list.language.equals(targetLanguage),
              ))
              .getSingleOrNull();
      final int listId =
          existingList?.id ??
          await _db
              .into(_db.vocabLists)
              .insert(
                VocabListsCompanion.insert(
                  name: listName,
                  language: Value(targetLanguage),
                  sourceLanguage: Value(sourceLanguage),
                  source: const Value('translation'),
                ),
              );

      final VocabEntry? existingEntry =
          await (_db.select(_db.vocabEntries)..where(
                (entry) =>
                    entry.language.equals(entryLanguage) &
                    entry.headwordText.equals(headwordText) &
                    entry.englishGloss.equals(englishGloss),
              ))
              .getSingleOrNull();
      final bool entryCreated = existingEntry == null;
      if (entryCreated) {
        await _db
            .into(_db.vocabEntries)
            .insert(
              VocabEntriesCompanion.insert(
                language: entryLanguage,
                headwordText: headwordText,
                englishGloss: Value(englishGloss),
                categoryName: Value(categoryName),
                senseDefinition: Value(definition),
                wordType: Value(wordType),
                exampleSentence: Value(exampleSentence),
              ),
            );
      } else {
        await (_db.update(
          _db.vocabEntries,
        )..where((row) => row.id.equals(existingEntry.id))).write(
          VocabEntriesCompanion(
            categoryName: Value(categoryName ?? existingEntry.categoryName),
            senseDefinition: Value(definition ?? existingEntry.senseDefinition),
            wordType: Value(wordType ?? existingEntry.wordType),
            exampleSentence: Value(
              exampleSentence ?? existingEntry.exampleSentence,
            ),
          ),
        );
      }

      final VocabEntry entry =
          existingEntry ??
          await (_db.select(_db.vocabEntries)..where(
                (row) =>
                    row.language.equals(entryLanguage) &
                    row.headwordText.equals(headwordText) &
                    row.englishGloss.equals(englishGloss),
              ))
              .getSingle();
      final VocabListEntry? existingMembership =
          await (_db.select(_db.vocabListEntries)..where(
                (membership) =>
                    membership.listId.equals(listId) &
                    membership.vocabEntryId.equals(entry.id),
              ))
              .getSingleOrNull();
      final bool membershipCreated = existingMembership == null;
      if (membershipCreated) {
        await _db
            .into(_db.vocabListEntries)
            .insert(
              VocabListEntriesCompanion.insert(
                listId: listId,
                vocabEntryId: entry.id,
              ),
            );
      }

      return (
        listId: listId,
        entryId: entry.id,
        entryCreated: entryCreated,
        membershipCreated: membershipCreated,
      );
    });
  }

  @override
  Future<void> renameList(int id, String name) =>
      (_db.update(_db.vocabLists)..where((t) => t.id.equals(id))).write(
        VocabListsCompanion(name: Value(name)),
      );

  @override
  Future<void> recolorList(int id, String? color) =>
      (_db.update(_db.vocabLists)..where((t) => t.id.equals(id))).write(
        VocabListsCompanion(color: Value(color)),
      );

  @override
  Future<void> deleteList(int id) => _db.transaction(() async {
    // Remove all membership rows first (no FK CASCADE in schema).
    await (_db.delete(
      _db.vocabListEntries,
    )..where((t) => t.listId.equals(id))).go();
    // Now delete the list itself.
    await (_db.delete(_db.vocabLists)..where((t) => t.id.equals(id))).go();
  });

  // -------------------------------------------------------------------------
  // Membership write
  // -------------------------------------------------------------------------

  @override
  Future<void> addEntryToList(int listId, int entryId) async {
    // Pair lists accept either side of the translation; ordinary lists remain
    // restricted to their one language.
    final list = await (_db.select(
      _db.vocabLists,
    )..where((t) => t.id.equals(listId))).getSingleOrNull();
    final entry = await (_db.select(
      _db.vocabEntries,
    )..where((t) => t.id.equals(entryId))).getSingleOrNull();
    if (list != null && entry != null && list.language.isNotEmpty) {
      final Set<String> acceptedLanguages = {
        list.language,
        if (list.sourceLanguage != null) list.sourceLanguage!,
      };
      if (!acceptedLanguages.contains(entry.language)) {
        throw ArgumentError(
          'Cannot add ${entry.language} entry "$entryId" to '
          '${acceptedLanguages.join('/')} list "$listId".',
        );
      }
    }
    await _db
        .into(_db.vocabListEntries)
        .insert(
          VocabListEntriesCompanion.insert(
            listId: listId,
            vocabEntryId: entryId,
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  @override
  Future<void> removeEntryFromList(int listId, int entryId) =>
      (_db.delete(_db.vocabListEntries)..where(
            (t) => t.listId.equals(listId) & t.vocabEntryId.equals(entryId),
          ))
          .go();

  // -------------------------------------------------------------------------
  // Watch streams
  // -------------------------------------------------------------------------

  @override
  Stream<List<VocabList>> watchLists() => (_db.select(
    _db.vocabLists,
  )..orderBy([(t) => OrderingTerm.asc(t.createdAt)])).watch();

  @override
  Stream<List<VocabList>> watchListsForLanguage(String language) =>
      (_db.select(_db.vocabLists)
            ..where(
              (t) =>
                  t.language.equals(language) |
                  t.sourceLanguage.equals(language),
            )
            ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
          .watch();

  @override
  Stream<List<int>> watchListIdsForEntry(int entryId) =>
      (_db.select(_db.vocabListEntries)
            ..where((t) => t.vocabEntryId.equals(entryId)))
          .watch()
          .map((rows) => rows.map((r) => r.listId).toList());

  @override
  Stream<List<VocabEntry>> watchEntriesForList(int listId) {
    // JOIN vocab_entries with vocab_list_entries filtered to this list,
    // ordered by when the entry was added to the list (newest first).
    final query = _db.select(_db.vocabEntries).join([
      innerJoin(
        _db.vocabListEntries,
        _db.vocabListEntries.vocabEntryId.equalsExp(_db.vocabEntries.id),
      ),
    ]);
    query.where(_db.vocabListEntries.listId.equals(listId));
    query.orderBy([OrderingTerm.desc(_db.vocabListEntries.addedAt)]);
    return query.watch().map(
      (rows) => rows.map((r) => r.readTable(_db.vocabEntries)).toList(),
    );
  }

  // -------------------------------------------------------------------------
  // Export
  // -------------------------------------------------------------------------

  @override
  Future<VocabListExport> exportList(int listId) async {
    final list = await (_db.select(
      _db.vocabLists,
    )..where((t) => t.id.equals(listId))).getSingleOrNull();
    if (list == null) throw StateError('VocabList $listId not found');

    // Fetch entries ordered by headword for a readable export.
    final query = _db.select(_db.vocabEntries).join([
      innerJoin(
        _db.vocabListEntries,
        _db.vocabListEntries.vocabEntryId.equalsExp(_db.vocabEntries.id),
      ),
    ]);
    query.where(_db.vocabListEntries.listId.equals(listId));
    query.orderBy([OrderingTerm.asc(_db.vocabEntries.headwordText)]);

    final rows = await query.get();
    final entries = rows.map((r) {
      final e = r.readTable(_db.vocabEntries);
      return VocabListExportEntry(
        language: e.language,
        headwordText: e.headwordText,
        englishGloss: e.englishGloss,
        reading: e.reading,
        romanization: e.romanization,
        conceptId: e.conceptId,
        senseDefinition: e.senseDefinition,
        categoryName: e.categoryName,
        wordType: e.wordType,
        exampleSentence: e.exampleSentence,
        addedAt: e.addedAt,
      );
    }).toList();

    return VocabListExport(name: list.name, entries: entries);
  }

  // -------------------------------------------------------------------------
  // Bulk-create from word list
  // -------------------------------------------------------------------------

  @override
  Future<({int listId, bool alreadyExisted})> createListFromWords({
    required String name,
    required String language,
    required String source,
    required List<({String headwordText, String englishGloss, int? freqRank})>
    words,
    Map<String, String> definitions = const {},
  }) async {
    return _db.transaction(() async {
      final existing =
          await (_db.select(_db.vocabLists)..where(
                (l) => l.name.equals(name) & l.language.equals(language),
              ))
              .getSingleOrNull();
      final bool alreadyExisted = existing != null;
      final int listId;

      if (existing == null) {
        listId = await _db
            .into(_db.vocabLists)
            .insert(
              VocabListsCompanion.insert(
                name: name,
                language: Value(language),
                source: Value(source),
              ),
            );
      } else {
        listId = existing.id;
        // A path/category save promotes a same-named user list into Guided
        // Lists and fills any missing memberships instead of returning early.
        await (_db.update(_db.vocabLists)
              ..where((list) => list.id.equals(listId)))
            .write(VocabListsCompanion(source: Value(source)));
      }

      for (final w in words) {
        // Insert only when absent so an existing entry's SRS and notes survive.
        await _db
            .into(_db.vocabEntries)
            .insert(
              VocabEntriesCompanion.insert(
                language: language,
                headwordText: w.headwordText,
                englishGloss: Value(w.englishGloss),
                senseDefinition: Value(definitions[w.headwordText]),
                freqRank: Value(w.freqRank),
              ),
              mode: InsertMode.insertOrIgnore,
            );
        // Find the entry id by its durable key.
        final entry =
            await (_db.select(_db.vocabEntries)..where(
                  (e) =>
                      e.language.equals(language) &
                      e.headwordText.equals(w.headwordText) &
                      e.englishGloss.equals(w.englishGloss),
                ))
                .getSingle();

        // An entry created earlier without a definition gets it filled in now.
        final String? definition = definitions[w.headwordText];
        if (definition != null && entry.senseDefinition == null) {
          await (_db.update(_db.vocabEntries)
                ..where((e) => e.id.equals(entry.id)))
              .write(VocabEntriesCompanion(senseDefinition: Value(definition)));
        }

        await _db
            .into(_db.vocabListEntries)
            .insert(
              VocabListEntriesCompanion.insert(
                listId: listId,
                vocabEntryId: entry.id,
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }

      return (listId: listId, alreadyExisted: alreadyExisted);
    });
  }
}
