/// SQLite implementation of [CategoryRepository].
///
/// Queries are split across two databases:
///   • [_baseDb] — holds [category], [category_name], and [concept_category].
///   • [_packDb] — holds [lemma] and [lemma_concept] for one language.
///
/// Because SQLite does not support cross-file joins at the Dart layer, the
/// implementation does two round-trips: first fetch concept IDs from [_baseDb],
/// then query [_packDb] with an IN clause over those IDs.  Category concept
/// lists are small (typically < 200 IDs), so the two-step approach is fast.
///
/// Architecture position: data/repositories layer — created by
/// [categoryRepositoryProvider].
library;

import 'package:flutter/foundation.dart';
import 'package:sqlite3/sqlite3.dart';

import '../models/category_info.dart';
import '../models/headword.dart';
import 'category_repository.dart';

/// SQLite-backed [CategoryRepository] using base.db + one language pack.
class SqliteCategoryRepository implements CategoryRepository {
  /// Creates the repository.
  ///
  /// [baseDb] must have the category/category_name/concept_category tables.
  /// [packDb] must have the lemma/lemma_concept tables for the target language.
  const SqliteCategoryRepository({
    required this._baseDb,
    required this._packDb,
  });

  final Database _baseDb;
  final Database _packDb;

  @override
  Future<List<CategoryInfo>> listCategories({required String uiLang}) async {
    // Fetch all categories with a localised name. COALESCE tries ui lang first,
    // then English, then falls back to the stable key.
    const String sql = '''
      SELECT c.id, c.key, c.icon,
             COALESCE(cn_ui.name, cn_en.name, c.key) AS display_name
      FROM   category c
      LEFT JOIN category_name cn_ui
             ON cn_ui.category_id = c.id AND cn_ui.lang = ?
      LEFT JOIN category_name cn_en
             ON cn_en.category_id = c.id AND cn_en.lang = 'en'
      ORDER  BY c.sort_order
    ''';

    final ResultSet rows = _baseDb.select(sql, [uiLang]);
    return rows
        .map(
          (row) => CategoryInfo(
            id: row['id'] as int,
            key: row['key'] as String,
            icon: row['icon'] as String,
            name: row['display_name'] as String,
          ),
        )
        .toList();
  }

  @override
  Future<List<Headword>> listHeadwordsForCategory({
    required int categoryId,
    required bool coreOnly,
  }) async {
    final Stopwatch? sw = kDebugMode ? (Stopwatch()..start()) : null;

    // Step 1: collect concept IDs for this category from base.db.
    final ResultSet conceptRows = _baseDb.select(
      'SELECT concept_id FROM concept_category WHERE category_id = ?',
      [categoryId],
    );
    if (conceptRows.isEmpty) return const [];

    final List<int> conceptIds = conceptRows
        .map((r) => r['concept_id'] as int)
        .toList();

    // Step 2: query the pack db for distinct headwords linked to those concepts.
    // The inner SELECT deduplicates (text, pos) pairs before grouping by text,
    // so GROUP_CONCAT produces a stable comma-separated POS list per headword.
    final String placeholders = List.filled(conceptIds.length, '?').join(', ');
    final String coreFilter = coreOnly ? 'AND l.is_core = 1' : '';

    final String sql =
        '''
      SELECT text, text_sort, is_core,
             GROUP_CONCAT(pos, ',') AS pos_list
      FROM (
        SELECT DISTINCT l.text, l.text_sort, l.is_core, l.pos
        FROM   lemma l
        JOIN   lemma_concept lc ON lc.lemma_id = l.id
        WHERE  lc.concept_id IN ($placeholders)
               $coreFilter
        ORDER  BY l.text_sort, l.pos
      )
      GROUP  BY text
      ORDER  BY text_sort
    ''';

    final ResultSet lemmaRows = _packDb.select(sql, conceptIds);
    final List<Headword> result = lemmaRows.map((row) {
      final String posRaw = row['pos_list'] as String? ?? '';
      final List<String> posList =
          posRaw.isEmpty ? const [] : posRaw.split(',').toSet().toList()
            ..sort();
      return Headword(
        text: row['text'] as String,
        textSort: row['text_sort'] as String,
        isCore: (row['is_core'] as int) == 1,
        posList: posList,
      );
    }).toList();

    if (kDebugMode) {
      debugPrint(
        '[LexiLoom] listHeadwordsForCategory(id=$categoryId, coreOnly=$coreOnly): '
        '${sw!.elapsedMilliseconds} ms  (${result.length} headwords)',
      );
    }
    return result;
  }
}
