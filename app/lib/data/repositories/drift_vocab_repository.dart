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
}
