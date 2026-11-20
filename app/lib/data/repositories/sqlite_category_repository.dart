/// SQLite implementation of [CategoryRepository].
///
/// Queries are split across two databases:
///   • base.db  — holds [category], [category_name], and [concept_category].
///   • pack.db  — holds [lemma] and [lemma_concept] for one language.
///
/// ## Performance strategy
///
/// [listHeadwordsForCategory] performs two sequential SQLite queries and can
/// stall the UI for several seconds with large packs on first (cold) access.
/// When file paths are available (production), it dispatches to a background
/// isolate so the UI thread remains responsive and the loading indicator
/// animates.  In test mode (in-memory databases, no file paths), the queries
/// run synchronously — acceptable because fixture data is tiny.
///
/// [listCategories] queries only the small base.db category tables and runs
/// synchronously on the calling thread in both modes.
///
/// Architecture position: data/repositories layer — created by
/// [categoryRepositoryProvider].
library;

import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:sqlite3/sqlite3.dart';

import '../models/category_info.dart';
import '../models/headword.dart';
import 'category_repository.dart';

/// SQLite-backed [CategoryRepository] using base.db + one language pack.
class SqliteCategoryRepository implements CategoryRepository {
  /// Creates the repository.
  ///
  /// [baseDb] / [packDb] are the pre-opened database handles used in test
  /// mode (no file paths).  [baseDbPath] / [packDbPath] are the absolute file
  /// paths used in production for background-isolate dispatch.
  const SqliteCategoryRepository({
    required this._baseDb,
    required this._packDb,
    this._baseDbPath,
    this._packDbPath,
  });

  final Database _baseDb;
  final Database _packDb;

  /// Absolute path to base.db; non-null in production, null in test mode.
  final String? _baseDbPath;

  /// Absolute path to the language pack; non-null in production, null in tests.
  final String? _packDbPath;

  // ── CategoryRepository interface ──────────────────────────────────────────

  @override
  Future<List<CategoryInfo>> listCategories({required String uiLang}) async {
    // listCategories queries only the small base.db category tables and is
    // fast enough to run synchronously (< 2 ms even with the full base.db).
    return _queryCategories(db: _baseDb, uiLang: uiLang);
  }

  @override
  Future<List<Headword>> listHeadwordsForCategory({
    required int categoryId,
    required bool coreOnly,
  }) async {
    final Stopwatch? sw = kDebugMode ? (Stopwatch()..start()) : null;

    List<Headword> result;

    if (_baseDbPath != null && _packDbPath != null) {
      // Production path: dispatch to a background isolate so SQLite reads do
      // not block the UI thread.  All captured values are Strings or ints.
      result = await Isolate.run(
        () => _listHeadwordsIsolated(
          categoryId: categoryId,
          coreOnly: coreOnly,
          basePath: _baseDbPath,
          packPath: _packDbPath,
        ),
        debugName: 'listHeadwords:$categoryId',
      );
    } else {
      // Test fallback: synchronous queries on pre-opened in-memory databases.
      result = _queryCategoryHeadwords(
        categoryId: categoryId,
        coreOnly: coreOnly,
        baseDb: _baseDb,
        packDb: _packDb,
      );
    }

    if (kDebugMode) {
      debugPrint(
        '[LexiLoom] listHeadwordsForCategory(id=$categoryId, '
        'coreOnly=$coreOnly): ${sw!.elapsedMilliseconds} ms  '
        '(${result.length} headwords, '
        '${_baseDbPath != null ? "isolate" : "sync"})',
      );
    }
    return result;
  }
}

// ── Free helpers shared between isolate and synchronous paths ─────────────────

/// Fetches localised [CategoryInfo] rows from [db].
///
/// COALESCE tries [uiLang] first, then English, then falls back to the
/// stable key.  Synchronous — base.db category tables are small.
List<CategoryInfo> _queryCategories({
  required Database db,
  required String uiLang,
}) {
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
  final ResultSet rows = db.select(sql, [uiLang]);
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

/// Opens fresh file-backed databases, runs headword queries, closes them.
///
/// Called from [Isolate.run] so it executes on a background thread.
List<Headword> _listHeadwordsIsolated({
  required int categoryId,
  required bool coreOnly,
  required String basePath,
  required String packPath,
}) {
  final Database baseDb = sqlite3.open(basePath, mode: OpenMode.readOnly);
  final Database packDb = sqlite3.open(packPath, mode: OpenMode.readOnly);
  try {
    return _queryCategoryHeadwords(
      categoryId: categoryId,
      coreOnly: coreOnly,
      baseDb: baseDb,
      packDb: packDb,
    );
  } finally {
    baseDb.close();
    packDb.close();
  }
}

/// Executes the two-step category headword query on open [Database] handles.
///
/// Step 1: collect concept IDs for [categoryId] from [baseDb].
/// Step 2: query [packDb] for distinct headwords linked to those concepts,
///         with an optional [coreOnly] filter on [lemma.is_core].
///
/// Shared by [_listHeadwordsIsolated] and the synchronous test path.
List<Headword> _queryCategoryHeadwords({
  required int categoryId,
  required bool coreOnly,
  required Database baseDb,
  required Database packDb,
}) {
  // Step 1: collect concept IDs for this category from base.db.
  // concept_category has PRIMARY KEY(concept_id, category_id); the separate
  // idx_concept_category_cat index covers the category_id filter.
  final ResultSet conceptRows = baseDb.select(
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

  final String sql = '''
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

  final ResultSet lemmaRows = packDb.select(sql, conceptIds);
  return lemmaRows.map((row) {
    final String posRaw = row['pos_list'] as String? ?? '';
    final List<String> posList =
        posRaw.isEmpty ? const [] : posRaw.split(',').toSet().toList()..sort();
    return Headword(
      text: row['text'] as String,
      textSort: row['text_sort'] as String,
      isCore: (row['is_core'] as int) == 1,
      posList: posList,
    );
  }).toList();
}
