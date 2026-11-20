/// SQLite implementation of [LemmaRelationRepository].
///
/// Queries the lemma_relation table in the given pack [Database]. The table is
/// optional (added in schema v3); packs that pre-date it return empty lists
/// without throwing — checked via sqlite_master at construction time.
///
/// Architecture position: data/repositories layer.
library;

import 'package:sqlite3/sqlite3.dart';

import '../models/lemma_relation.dart';
import 'lemma_relation_repository.dart';

/// Concrete [LemmaRelationRepository] backed by an open sqlite3 pack [Database].
class SqliteLemmaRelationRepository implements LemmaRelationRepository {
  /// Creates a repository for [packDb].
  ///
  /// Checks for the lemma_relation table once at construction so repeated
  /// calls to [relationsFor] skip the sqlite_master probe.
  SqliteLemmaRelationRepository(Database packDb)
      : _packDb = packDb,
        _hasTable = _checkTable(packDb);

  final Database _packDb;

  /// True when the pack has the lemma_relation table (schema v3+).
  final bool _hasTable;

  /// Returns true when [db] contains the lemma_relation table.
  static bool _checkTable(Database db) {
    final rows = db.select(
      "SELECT 1 FROM sqlite_master WHERE type='table' AND name='lemma_relation'",
    );
    return rows.isNotEmpty;
  }

  @override
  Future<List<LemmaRelation>> relationsFor(int lemmaId) async {
    // Return early for packs that pre-date schema v3.
    if (!_hasTable) return const [];

    // Order: antonyms first (useful for display grouping), then synonyms,
    // both alphabetically by related_text.
    final rows = _packDb.select(
      '''
      SELECT lemma_id, relation, related_text, related_lemma_id, sense_hint
      FROM lemma_relation
      WHERE lemma_id = ?
      ORDER BY relation, related_text
      ''',
      [lemmaId],
    );

    return [
      for (final r in rows)
        LemmaRelation(
          lemmaId: r['lemma_id'] as int,
          relation: r['relation'] as String,
          relatedText: r['related_text'] as String,
          relatedLemmaId: r['related_lemma_id'] as int?,
          senseHint: r['sense_hint'] as String?,
        ),
    ];
  }
}
