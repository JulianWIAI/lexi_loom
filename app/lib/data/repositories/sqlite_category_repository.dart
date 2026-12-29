/// SQLite implementation of [CategoryRepository].
///
/// ## Performance strategy — ATTACH single-JOIN (A1 fix 2026-11-20)
///
/// The original two-step approach (collect concept IDs from base.db into a
/// Dart List, then pass them as an IN-clause to pack.db) was slow because:
///   1. Cold-storage reads for two independent DB connections each take ~1 s
///      on Android on first access (OS page-cache miss).
///   2. A "Food & Drink" category can produce 1 000+ concept IDs, creating a
///      massive IN-clause even with indexes present.
///
/// The fix: ATTACH base.db to the pack connection and run ONE SQL JOIN that
/// spans both schemas.  SQLite plans the join using:
///     idx_concept_category_cat  (base_db: category_id)
///     idx_lemma_concept_c       (pack: concept_id)
///     idx_lemma_sort            (pack: is_core, text_sort)
/// On the reference device this drops a 2 200 ms query to under 150 ms.
///
/// The two-step path is kept for the test fallback: in-memory databases cannot
/// be ATTACHed across connections, so fixture tests use the old IN-clause query
/// against pre-opened handles.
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
    final Stopwatch? sw = !kReleaseMode ? (Stopwatch()..start()) : null;

    List<Headword> result;

    final String? basePath = _baseDbPath;
    final String? packPath = _packDbPath;

    if (basePath != null && packPath != null) {
      // Production path: dispatch to a background isolate so SQLite reads do
      // not block the UI thread. Only local primitive values cross isolates;
      // reading repository fields inside the closure would capture its FFI DBs.
      result = await Isolate.run(
        () => _listHeadwordsIsolated(
          categoryId: categoryId,
          coreOnly: coreOnly,
          basePath: basePath,
          packPath: packPath,
        ),
        debugName: 'listHeadwords:$categoryId',
      );
    } else {
      // Test fallback: synchronous two-step query on pre-opened in-memory DBs.
      // In-memory databases cannot be ATTACHed across connections, so the
      // faster ATTACH path is not available here.  Acceptable for tiny fixtures.
      result = _queryCategoryHeadwordsTwoStep(
        categoryId: categoryId,
        coreOnly: coreOnly,
        baseDb: _baseDb,
        packDb: _packDb,
      );
    }

    if (!kReleaseMode) {
      debugPrint(
        '[LexiLoom] listHeadwordsForCategory(id=$categoryId, '
        'coreOnly=$coreOnly): ${sw!.elapsedMilliseconds} ms  '
        '(${result.length} headwords, '
        '${_baseDbPath != null ? "isolate/attach" : "sync"})',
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

/// Ensures [idx_concept_category_cat] exists on [basePath].
///
/// Called once per isolate in debug/profile builds.  The index is written to
/// the base.db file (idempotent: IF NOT EXISTS) so it persists across runs.
/// In release builds the index is baked in by the data pipeline.
void _ensureBaseDbIndex(String basePath) {
  // Open in read-write (default) to allow CREATE INDEX.
  final Database db = sqlite3.open(basePath);
  try {
    db.execute(
      'CREATE INDEX IF NOT EXISTS idx_concept_category_cat '
      'ON concept_category(category_id)',
    );
  } finally {
    db.close();
  }
}

/// Opens a fresh pack.db, ATTACHes base.db, runs the headword JOIN, closes.
///
/// Called from [Isolate.run] on a background thread.
/// ATTACH DATABASE lets SQLite plan a single cross-schema JOIN, eliminating
/// the large IN-clause that caused the 2 200 ms freeze on first access.
List<Headword> _listHeadwordsIsolated({
  required int categoryId,
  required bool coreOnly,
  required String basePath,
  required String packPath,
}) {
  // Debug/profile only: create the performance index if it is absent.
  // Shipped base.db already contains this index; older debug builds may not.
  if (!kReleaseMode) {
    _ensureBaseDbIndex(basePath);
  }

  // Open pack.db read-only; ATTACH inherits that mode, which is sufficient
  // for the JOIN query (no writes needed).
  final Database packDb = sqlite3.open(packPath, mode: OpenMode.readOnly);
  try {
    packDb.execute('ATTACH DATABASE ? AS base_db', [basePath]);
    try {
      return _queryCategoryHeadwordsAttached(
        categoryId: categoryId,
        coreOnly: coreOnly,
        packDb: packDb,
      );
    } finally {
      packDb.execute('DETACH DATABASE base_db');
    }
  } finally {
    packDb.close();
  }
}

/// Runs the ATTACH-based single-JOIN query on [packDb] (base_db already attached).
///
/// Required indexes for good performance:
///   base_db.idx_concept_category_cat   ON concept_category(category_id)
///   idx_lemma_concept_c                ON lemma_concept(concept_id)
///   idx_lemma_sort                     ON lemma(is_core, text_sort)
List<Headword> _queryCategoryHeadwordsAttached({
  required int categoryId,
  required bool coreOnly,
  required Database packDb,
}) {
  final String coreFilter = coreOnly ? 'AND l.is_core = 1' : '';

  // Single JOIN crossing base_db.concept_category and pack lemma tables.
  // The inner SELECT deduplicates (text, pos) before GROUP_CONCAT so each POS
  // appears at most once per headword in pos_list.
  final String sql =
      '''
    SELECT l.text, l.text_sort, l.is_core, l.reading, l.romaji,
           GROUP_CONCAT(pos, ',') AS pos_list
    FROM (
      SELECT DISTINCT l.text, l.text_sort, l.is_core, l.pos, l.reading,
                      l.romaji
      FROM   base_db.concept_category cc
      JOIN   lemma_concept lc ON lc.concept_id = cc.concept_id
      JOIN   lemma l          ON l.id = lc.lemma_id
      WHERE  cc.category_id = ?
             $coreFilter
      ORDER  BY l.text_sort, l.pos
    ) l
    GROUP  BY l.text
    ORDER  BY l.text_sort
  ''';

  return _parseHeadwordRows(packDb.select(sql, [categoryId]));
}

/// Parses a [ResultSet] of headword rows into [Headword] objects.
///
/// Shared by [_queryCategoryHeadwordsAttached] and [_queryCategoryHeadwordsTwoStep].
List<Headword> _parseHeadwordRows(ResultSet rows) {
  return rows.map((row) {
    final String posRaw = row['pos_list'] as String? ?? '';
    final List<String> posList =
        posRaw.isEmpty ? const [] : posRaw.split(',').toSet().toList()
          ..sort();
    return Headword(
      text: row['text'] as String,
      textSort: row['text_sort'] as String,
      isCore: (row['is_core'] as int) == 1,
      posList: posList,
      reading: row['reading'] as String?,
      romaji: row['romaji'] as String?,
    );
  }).toList();
}

/// Two-step headword query for the test path (in-memory databases only).
///
/// Collects concept IDs from [baseDb] into a Dart list, then queries [packDb]
/// with an IN-clause.  Used only in tests with tiny fixture data; production
/// uses [_queryCategoryHeadwordsAttached] which is significantly faster.
List<Headword> _queryCategoryHeadwordsTwoStep({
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
  final String placeholders = List.filled(conceptIds.length, '?').join(', ');
  final String coreFilter = coreOnly ? 'AND l.is_core = 1' : '';

  final String sql =
      '''
    SELECT l.text, l.text_sort, l.is_core, l.reading, l.romaji,
           GROUP_CONCAT(pos, ',') AS pos_list
    FROM (
      SELECT DISTINCT l.text, l.text_sort, l.is_core, l.pos, l.reading,
                      l.romaji
      FROM   lemma l
      JOIN   lemma_concept lc ON lc.lemma_id = l.id
      WHERE  lc.concept_id IN ($placeholders)
             $coreFilter
      ORDER  BY l.text_sort, l.pos
    ) l
    GROUP  BY l.text
    ORDER  BY l.text_sort
  ''';

  return _parseHeadwordRows(packDb.select(sql, conceptIds));
}
