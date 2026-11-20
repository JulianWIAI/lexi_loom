/// Repository for the user history table.
///
/// Each record represents a recently-viewed headword.  The table is capped
/// at [kHistoryMaxEntries] rows and deduplicated per `lemmaText + lang` so
/// the same word never appears twice (the most recent visit wins).
///
/// Architecture position: data/repositories layer.
library;

import 'package:drift/drift.dart';

import '../user_database.dart';

/// Maximum number of history entries to retain.
const int kHistoryMaxEntries = 200;

/// Provides record, watch, and clear operations on the history table.
class HistoryRepository {
  /// Creates a repository backed by [db].
  const HistoryRepository(this._db);

  final UserDatabase _db;

  /// Stream of all history entries, ordered most-recently-viewed first.
  Stream<List<HistoryData>> watchAll() =>
      (_db.select(_db.history)
            ..orderBy([
              (t) => OrderingTerm.desc(t.viewedAt),
            ]))
          .watch();

  /// Records a visit to [lemmaText]+[lang].
  ///
  /// If the same headword is already in history, its timestamp is updated and
  /// it moves to the top.  After the upsert, old entries beyond
  /// [kHistoryMaxEntries] are pruned.
  Future<void> record(
    String lemmaText,
    String lang, {
    int? lemmaId,
  }) async {
    await _db.transaction(() async {
      // Upsert: update viewedAt if the row exists, insert otherwise.
      await _db
          .into(_db.history)
          .insertOnConflictUpdate(
            HistoryCompanion.insert(
              lemmaText: lemmaText,
              lang: lang,
              lemmaId: Value(lemmaId),
              viewedAt: Value(DateTime.now()),
            ),
          );

      // Prune: delete entries older than the kHistoryMaxEntries newest rows.
      await _db.customStatement(
        '''
        DELETE FROM history
        WHERE id NOT IN (
          SELECT id FROM history
          ORDER BY viewed_at DESC
          LIMIT $kHistoryMaxEntries
        )
        ''',
      );
    });
  }

  /// Deletes a single history entry by [id].
  Future<void> deleteEntry(int id) =>
      (_db.delete(_db.history)..where((t) => t.id.equals(id))).go();

  /// Clears all history entries.
  Future<void> clearAll() => _db.delete(_db.history).go();
}
