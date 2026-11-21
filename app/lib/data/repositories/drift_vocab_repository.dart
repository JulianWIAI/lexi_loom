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
            ),
            mode: InsertMode.insertOrIgnore,
          );

  @override
  Future<void> removeById(int id) =>
      (_db.delete(_db.vocabEntries)..where((t) => t.id.equals(id))).go();

  @override
  Future<void> removeByKey(
    String language,
    String headwordText,
    String englishGloss,
  ) =>
      (_db.delete(_db.vocabEntries)..where(
            (t) =>
                t.language.equals(language) &
                t.headwordText.equals(headwordText) &
                t.englishGloss.equals(englishGloss),
          ))
          .go();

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
    required int cap,
    required int dueBefore,
  }) async {
    // --- Step 1: due entries (box > 0, due_at ≤ dueBefore, not mastered) ---
    final dueStmt = _db.select(_db.vocabEntries);
    dueStmt.where((t) {
      Expression<bool> cond =
          t.box.isBiggerThanValue(0) &
          t.dueAt.isNotNull() &
          t.dueAt.isSmallerOrEqualValue(dueBefore) &
          t.masteredAt.isNull();
      cond = _applyExprFilters(t, cond, language: language, category: category);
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
      cond = _applyExprFilters(t, cond, language: language, category: category);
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

  /// Appends optional language/category conditions to a Drift [Expression].
  /// Used by [findSessionEntries] and [watchDueCount].
  Expression<bool> _applyExprFilters(
    $VocabEntriesTable t,
    Expression<bool> cond, {
    String? language,
    String? category,
  }) {
    if (language != null) cond = cond & t.language.equals(language);
    if (category == kVocabUncategorized) {
      cond = cond & t.categoryName.isNull();
    } else if (category != null) {
      cond = cond & t.categoryName.equals(category);
    }
    return cond;
  }
}
