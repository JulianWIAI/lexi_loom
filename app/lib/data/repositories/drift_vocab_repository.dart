/// Drift implementation of [VocabRepository].
///
/// All queries are expressed via the Drift type-safe API; raw SQL is used only
/// for the aggregate and DISTINCT queries that Drift does not expose directly.
/// Every `watch*` method returns a reactive stream that re-emits whenever the
/// underlying table changes.
///
/// Architecture position: data/repositories layer.
library;

import 'package:drift/drift.dart';

import '../user_database.dart';
import '../../services/srs_service.dart';
import 'vocab_repository.dart';

/// Concrete Drift-backed implementation of [VocabRepository].
class DriftVocabRepository implements VocabRepository {
  /// Creates a repository backed by [db].
  const DriftVocabRepository(this._db);

  final UserDatabase _db;

  // -------------------------------------------------------------------------
  // Watch methods
  // -------------------------------------------------------------------------

  @override
  Stream<List<VocabEntry>> watchAll({String? language, String? category}) {
    final stmt = _db.select(_db.vocabEntries);
    stmt.where((t) {
      // Start with a tautology so we can AND conditions on top of it.
      Expression<bool> cond = const Constant(true);

      if (language != null) {
        cond = cond & t.language.equals(language);
      }

      if (category == kVocabUncategorized) {
        // Caller wants rows with no category assigned.
        cond = cond & t.categoryName.isNull();
      } else if (category != null) {
        cond = cond & t.categoryName.equals(category);
      }

      return cond;
    });
    // Newest entries first.
    stmt.orderBy([(t) => OrderingTerm.desc(t.addedAt)]);
    return stmt.watch();
  }

  @override
  Stream<bool> watchAnyAdded(String language, String headwordText) {
    // Select all rows for this language+headword (any gloss) and map the list
    // to a boolean.  Re-emits whenever the table changes.
    return (_db.select(_db.vocabEntries)..where(
          (t) =>
              t.language.equals(language) & t.headwordText.equals(headwordText),
        ))
        .watch()
        .map((rows) => rows.isNotEmpty);
  }

  @override
  Stream<bool> watchIsAdded(
    String language,
    String headwordText,
    String englishGloss,
  ) {
    // watchSingleOrNull emits the row or null; map to present/absent boolean.
    return (_db.select(_db.vocabEntries)..where(
          (t) =>
              t.language.equals(language) &
              t.headwordText.equals(headwordText) &
              t.englishGloss.equals(englishGloss),
        ))
        .watchSingleOrNull()
        .map((row) => row != null);
  }

  // -------------------------------------------------------------------------
  // Write methods
  // -------------------------------------------------------------------------

  @override
  Future<void> add({
    required String language,
    required String headwordText,
    int? lemmaId,
    required String englishGloss,
    String? senseDefinition,
    String? senseLabel,
    String? categoryName,
    String? note,
    String? reading,
    String? romanization,
    int? conceptId,
    String? wordType,
    String? exampleSentence,
  }) =>
      // INSERT OR IGNORE: if (language, headwordText, englishGloss) already
      // exists the row is left untouched.  We cannot use insertOnConflictUpdate
      // here because Drift generates ON CONFLICT("id") which targets the PK,
      // not our multi-column unique constraint.
      _db
          .into(_db.vocabEntries)
          .insert(
            VocabEntriesCompanion.insert(
              language: language,
              headwordText: headwordText,
              lemmaId: Value(lemmaId),
              englishGloss: Value(englishGloss),
              senseDefinition: Value(senseDefinition),
              senseLabel: Value(senseLabel),
              categoryName: Value(categoryName),
              note: Value(note),
              reading: Value(reading),
              romanization: Value(romanization),
              conceptId: Value(conceptId),
              wordType: Value(wordType),
              exampleSentence: Value(exampleSentence),
            ),
            mode: InsertMode.insertOrIgnore,
          );

  @override
  Future<void> removeById(int id) => _db.transaction(() async {
    // Remove list memberships before deleting the entry (no FK CASCADE in
    // the schema; must be handled in code to satisfy the spec invariant that
    // "deleting an entry removes it from all lists").
    await (_db.delete(
      _db.vocabListEntries,
    )..where((t) => t.vocabEntryId.equals(id))).go();
    await (_db.delete(_db.vocabEntries)..where((t) => t.id.equals(id))).go();
  });

  @override
  Future<void> removeByKey(
    String language,
    String headwordText,
    String englishGloss,
  ) async {
    // Find the row's id so removeById can handle the cascade uniformly.
    final existing =
        await (_db.select(_db.vocabEntries)..where(
              (t) =>
                  t.language.equals(language) &
                  t.headwordText.equals(headwordText) &
                  t.englishGloss.equals(englishGloss),
            ))
            .getSingleOrNull();
    if (existing != null) await removeById(existing.id);
  }

  // -------------------------------------------------------------------------
  // Query methods
  // -------------------------------------------------------------------------

  @override
  Future<List<VocabEntry>> findByWord(String language, String headwordText) =>
      (_db.select(_db.vocabEntries)..where(
            (t) =>
                t.language.equals(language) &
                t.headwordText.equals(headwordText),
          ))
          .get();

  @override
  Stream<Map<String, int>> watchLanguageCounts() {
    // Raw SQL aggregate — Drift's type-safe API does not expose GROUP BY
    // directly on a single table without a join.
    // `readsFrom` registers the table so the stream re-emits on any write.
    return _db
        .customSelect(
          'SELECT language, COUNT(*) AS cnt FROM vocab_entries GROUP BY language',
          readsFrom: {_db.vocabEntries},
        )
        .watch()
        .map(
          (rows) => {
            for (final r in rows)
              r.read<String>('language'): r.read<int>('cnt'),
          },
        );
  }

  @override
  Stream<List<String?>> watchDistinctCategories({String? language}) {
    // Build the SQL and variable list dynamically based on whether a language
    // filter is requested.
    final String sql = language != null
        ? 'SELECT DISTINCT category_name FROM vocab_entries '
              'WHERE language = ? ORDER BY category_name'
        : 'SELECT DISTINCT category_name FROM vocab_entries ORDER BY category_name';

    final List<Variable<Object>> variables = language != null
        ? [Variable.withString(language)]
        : [];

    return _db
        .customSelect(sql, variables: variables, readsFrom: {_db.vocabEntries})
        .watch()
        .map(
          (rows) => rows.map((r) => r.read<String?>('category_name')).toList(),
        );
  }

  // -------------------------------------------------------------------------
  // Learned-state methods (schema v8)
  // -------------------------------------------------------------------------

  /// Marks [headwordText] in [language] as learned right now.
  ///
  /// Upserts the entry first (so the row exists even if the user never
  /// manually saved the word), then writes the current millisecond timestamp
  /// to learned_at and refreshes freq_rank from the pack value.
  ///
  /// Called by the lesson flow on successful completion so the learned state
  /// becomes visible in list-progress counters and path overview rings.
  @override
  Future<void> markLearned({
    required String language,
    required String headwordText,
    required String englishGloss,
    int? freqRank,
  }) async {
    final int now = DateTime.now().millisecondsSinceEpoch;
    // Two-step upsert: INSERT OR IGNORE creates the row when it does not yet
    // exist without touching a row that is already present (the unique triple
    // constraint would fire before the PK conflict with insertOnConflictUpdate,
    // causing a UNIQUE constraint error).  The subsequent UPDATE then sets
    // learned_at and freq_rank on whichever row owns the triple.
    await _db
        .into(_db.vocabEntries)
        .insert(
          VocabEntriesCompanion.insert(
            language: language,
            headwordText: headwordText,
            englishGloss: Value(englishGloss),
            freqRank: Value(freqRank),
            learnedAt: Value(now),
          ),
          mode: InsertMode.insertOrIgnore,
        );
    await (_db.update(_db.vocabEntries)..where(
          (e) =>
              e.language.equals(language) &
              e.headwordText.equals(headwordText) &
              e.englishGloss.equals(englishGloss),
        ))
        .write(
          VocabEntriesCompanion(
            learnedAt: Value(now),
            freqRank: Value(freqRank),
          ),
        );
  }

  /// Clears learned_at for the entry identified by the (language, headword,
  /// englishGloss) triple.  Used by tests and the "unmark learned" admin path.
  Future<void> unmarkLearned({
    required String language,
    required String headwordText,
    required String englishGloss,
  }) async {
    await (_db.update(_db.vocabEntries)..where(
          (e) =>
              e.language.equals(language) &
              e.headwordText.equals(headwordText) &
              e.englishGloss.equals(englishGloss),
        ))
        .write(const VocabEntriesCompanion(learnedAt: Value(null)));
  }

  /// Streams the count of learned entries in [language] whose [freqRank]
  /// falls within [rankFrom]..[rankTo] (inclusive).
  ///
  /// Drives the per-level progress rings on the path overview screen.
  @override
  Stream<int> watchLearnedCountInBand(
    String language,
    int rankFrom,
    int rankTo,
  ) {
    final countExp = _db.vocabEntries.id.count();
    return (_db.selectOnly(_db.vocabEntries)
          ..addColumns([countExp])
          ..where(
            _db.vocabEntries.language.equals(language) &
                _db.vocabEntries.learnedAt.isNotNull() &
                _db.vocabEntries.freqRank.isBetweenValues(rankFrom, rankTo),
          ))
        .watchSingle()
        .map((row) => row.read(countExp) ?? 0);
  }

  /// Streams the count of learned entries that belong to vocab list [listId].
  /// Shown next to each list name on the Learn tab.
  @override
  Stream<int> watchLearnedCountInList(int listId) {
    final countExp = _db.vocabEntries.id.count();
    return (_db.selectOnly(_db.vocabEntries)
          ..addColumns([countExp])
          ..join([
            innerJoin(
              _db.vocabListEntries,
              _db.vocabListEntries.vocabEntryId.equalsExp(_db.vocabEntries.id),
            ),
          ])
          ..where(
            _db.vocabListEntries.listId.equals(listId) &
                _db.vocabEntries.learnedAt.isNotNull(),
          ))
        .watchSingle()
        .map((row) => row.read(countExp) ?? 0);
  }

  // -------------------------------------------------------------------------
  // SRS methods
  // -------------------------------------------------------------------------

  @override
  Future<void> updateSrs(int id, SrsUpdate update) {
    // masteredAt requires three-way logic: set a value, explicitly clear to
    // NULL, or leave the existing value untouched (Value.absent).
    final Value<int?> masteredAtVal = update.clearMasteredAt
        ? const Value(null)
        : update.masteredAtMs != null
        ? Value(update.masteredAtMs)
        : const Value.absent();

    return (_db.update(_db.vocabEntries)..where((t) => t.id.equals(id))).write(
      VocabEntriesCompanion(
        box: Value(update.box),
        streak: Value(update.streak),
        dueAt: Value(update.dueAtMs),
        lastReviewedAt: Value(update.lastReviewedAtMs),
        masteredAt: masteredAtVal,
      ),
    );
  }

  @override
  Stream<VocabStats> watchStats({
    String? language,
    String? category,
    required int dueBefore,
  }) {
    // Aggregate query: total rows, due-today count, mastered count.
    // `dueBefore` is passed as a bound variable so the stream is parameterized
    // at call time (typically end-of-today ms from the caller).
    final StringBuffer sql = StringBuffer(
      'SELECT '
      'COUNT(*) AS total, '
      'SUM(CASE WHEN due_at IS NOT NULL AND due_at <= ? '
      '         AND mastered_at IS NULL THEN 1 ELSE 0 END) AS due_today, '
      'SUM(CASE WHEN mastered_at IS NOT NULL THEN 1 ELSE 0 END) AS mastered '
      'FROM vocab_entries WHERE 1=1',
    );
    final vars = <Variable<Object>>[Variable.withInt(dueBefore)];
    _appendFilters(sql, vars, language: language, category: category);

    return _db
        .customSelect(
          sql.toString(),
          variables: vars,
          readsFrom: {_db.vocabEntries},
        )
        .watchSingle()
        .map(
          (row) => VocabStats(
            total: row.read<int>('total'),
            dueToday: row.read<int?>('due_today') ?? 0,
            mastered: row.read<int?>('mastered') ?? 0,
          ),
        );
  }

  @override
  Future<List<VocabEntry>> findSessionEntries({
    String? language,
    String? category,
    int? listId,
    required int cap,
    required int dueBefore,
  }) async {
    // When a list filter is requested, use a subquery-style approach: collect
    // the entry IDs in the list first, then filter by them.  For small lists
    // (up to a few thousand entries) this is efficient without a JOIN.
    final Set<int>? listEntryIds = await _loadListEntryIds(listId);

    // --- Step 1: due entries (box > 0, due_at ≤ dueBefore, not mastered) ---
    final dueStmt = _db.select(_db.vocabEntries);
    dueStmt.where((t) {
      Expression<bool> cond =
          t.box.isBiggerThanValue(0) &
          t.dueAt.isNotNull() &
          t.dueAt.isSmallerOrEqualValue(dueBefore) &
          t.masteredAt.isNull();
      cond = _applyExprFilters(
        t,
        cond,
        language: language,
        category: category,
        listEntryIds: listEntryIds,
      );
      return cond;
    });
    dueStmt.orderBy([(t) => OrderingTerm.asc(t.dueAt)]);
    dueStmt.limit(cap);
    final due = await dueStmt.get();

    final int remaining = cap - due.length;
    if (remaining <= 0) return due;

    // --- Step 2: new entries (box = 0, not mastered) to fill remaining cap ---
    final newStmt = _db.select(_db.vocabEntries);
    newStmt.where((t) {
      Expression<bool> cond = t.box.equals(0) & t.masteredAt.isNull();
      cond = _applyExprFilters(
        t,
        cond,
        language: language,
        category: category,
        listEntryIds: listEntryIds,
      );
      return cond;
    });
    newStmt.orderBy([(t) => OrderingTerm.desc(t.addedAt)]);
    newStmt.limit(remaining);
    final newEntries = await newStmt.get();

    return [...due, ...newEntries];
  }

  @override
  Stream<int> watchDueCount({
    String? language,
    String? category,
    required int dueBefore,
  }) {
    final stmt = _db.select(_db.vocabEntries);
    stmt.where((t) {
      Expression<bool> cond =
          t.dueAt.isNotNull() &
          t.dueAt.isSmallerOrEqualValue(dueBefore) &
          t.masteredAt.isNull();
      cond = _applyExprFilters(t, cond, language: language, category: category);
      return cond;
    });
    // Map the full list to a count — efficient enough for the vocab sizes here.
    return stmt.watch().map((rows) => rows.length);
  }

  // -------------------------------------------------------------------------
  // Private helpers
  // -------------------------------------------------------------------------

  /// Appends optional language/category clauses to a raw SQL [buffer] and its
  /// [vars] list.  Used by [watchStats].
  void _appendFilters(
    StringBuffer buffer,
    List<Variable<Object>> vars, {
    String? language,
    String? category,
  }) {
    if (language != null) {
      buffer.write(' AND language = ?');
      vars.add(Variable.withString(language));
    }
    if (category == kVocabUncategorized) {
      buffer.write(' AND category_name IS NULL');
    } else if (category != null) {
      buffer.write(' AND category_name = ?');
      vars.add(Variable.withString(category));
    }
  }

  /// Loads the set of vocab entry IDs that belong to [listId].
  ///
  /// Returns null when [listId] is null (meaning "no list filter").  Returns an
  /// empty set when the list exists but has no entries — queries against an
  /// empty set will return no rows, which is the correct behaviour.
  Future<Set<int>?> _loadListEntryIds(int? listId) async {
    if (listId == null) return null;
    final rows = await (_db.select(
      _db.vocabListEntries,
    )..where((t) => t.listId.equals(listId))).get();
    return {for (final r in rows) r.vocabEntryId};
  }

  /// Appends optional language/category/list conditions to a Drift [Expression].
  /// Used by [findSessionEntries] and [watchDueCount].
  ///
  /// [listEntryIds]: when non-null, restricts results to this set of entry IDs.
  /// Pass null to disable the list filter.
  Expression<bool> _applyExprFilters(
    $VocabEntriesTable t,
    Expression<bool> cond, {
    String? language,
    String? category,
    Set<int>? listEntryIds,
  }) {
    if (language != null) cond = cond & t.language.equals(language);
    if (category == kVocabUncategorized) {
      cond = cond & t.categoryName.isNull();
    } else if (category != null) {
      cond = cond & t.categoryName.equals(category);
    }
    if (listEntryIds != null) {
      // isIn requires a non-empty list; an empty list means "no matches".
      if (listEntryIds.isEmpty) {
        // Always-false condition: no entry can be in an empty set.
        cond = cond & const Constant(false);
      } else {
        cond = cond & t.id.isIn(listEntryIds.toList());
      }
    }
    return cond;
  }
}
