/// SQLite implementation of [RelatedWordsRepository].
///
/// Performs three lightweight sequential queries across two databases:
///   1. Pack DB — collect concept IDs for the current lemma IDs.
///   2. Base DB — find other concept IDs that share any category.
///   3. Pack DB — resolve those concept IDs to distinct headword texts.
///
/// No ATTACH or cross-database join is needed because the intermediate sets
/// are small (concept IDs are integers passed inline in the SQL). All queries
/// run synchronously on the caller's isolate; for typical word-detail
/// interactions the total latency is under a millisecond.
///
/// Architecture position: data/repositories layer — created by
/// [relatedWordsRepositoryProvider].
library;

import 'package:sqlite3/sqlite3.dart';

import '../models/related_word_item.dart';
import 'related_words_repository.dart';

/// Concrete [RelatedWordsRepository] backed by sqlite3 databases.
class SqliteRelatedWordsRepository implements RelatedWordsRepository {
  /// Creates the repository.
  ///
  /// [baseDb] is the open base.db that holds the concept_category table.
  /// [packDb] is the open pack database for the current dictionary language.
  SqliteRelatedWordsRepository({
    required this._baseDb,
    required this._packDb,
  });

  final Database _baseDb;
  final Database _packDb;

  @override
  Future<List<RelatedWordItem>> fetchRelatedByCategory({
    required List<int> lemmaIds,
    required String headword,
    required bool coreOnly,
    int limit = 8,
  }) async {
    if (lemmaIds.isEmpty) return const [];

    // ── Step 1: concept IDs for the current lemma IDs (pack DB) ─────────────
    final String lemmaIn = lemmaIds.join(',');
    final conceptRows = _packDb.select(
      'SELECT DISTINCT concept_id FROM lemma_concept WHERE lemma_id IN ($lemmaIn)',
    );
    if (conceptRows.isEmpty) return const [];
    final List<int> myConceptIds =
        conceptRows.map((r) => r['concept_id'] as int).toList();

    // ── Step 2: related concept IDs in the same categories (base DB) ────────
    // Self-join on concept_category: concepts A and B are related when they
    // both appear in the same category row. Excludes the word's own concepts.
    final String conceptIn = myConceptIds.join(',');
    final relatedConceptRows = _baseDb.select(
      '''
      SELECT DISTINCT cc2.concept_id
      FROM concept_category cc1
      JOIN concept_category cc2 ON cc1.category_id = cc2.category_id
      WHERE cc1.concept_id IN ($conceptIn)
        AND cc2.concept_id NOT IN ($conceptIn)
      ''',
    );
    if (relatedConceptRows.isEmpty) return const [];
    final List<int> relatedConceptIds =
        relatedConceptRows.map((r) => r['concept_id'] as int).toList();

    // ── Step 3: distinct headword texts for those concepts (pack DB) ─────────
    // Groups by text so a word that appears as both noun and verb is returned
    // once. The core filter is applied here, not in steps 1–2, so the
    // category graph always uses all concepts regardless of vocab mode.
    final String relatedIn = relatedConceptIds.join(',');
    final String coreFilter = coreOnly ? 'AND l.is_core = 1' : '';
    final rows = _packDb.select(
      '''
      SELECT DISTINCT l.text, l.pos
      FROM lemma_concept lc
      JOIN lemma l ON l.id = lc.lemma_id
      WHERE lc.concept_id IN ($relatedIn)
        AND l.text != ?
        $coreFilter
      ORDER BY l.text_sort
      LIMIT $limit
      ''',
      [headword],
    );

    return [
      for (final r in rows)
        RelatedWordItem(
          text: r['text'] as String,
          pos: r['pos'] as String?,
        ),
    ];
  }
}
