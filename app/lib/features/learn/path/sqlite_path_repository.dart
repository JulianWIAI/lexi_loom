/// SQLite implementation of [PathRepository].
///
/// ## Performance strategy — ATTACH single-JOIN (same as sqlite_category_repository)
///
/// When both [_baseDbPath] and [_packDbPath] are non-null (production), the
/// query runs in a background [Isolate.run] call that opens a fresh pack.db
/// connection, ATTACHes base.db, and executes one cross-schema JOIN.  This
/// avoids blocking the UI thread and eliminates the large IN-clause overhead
/// of the two-step path.
///
/// When paths are null (test mode, in-memory databases), a synchronous
/// two-step query is used instead: step 1 fetches core lemmas + concept IDs
/// from the pre-opened pack.db handle; step 2 fetches category data from the
/// pre-opened base.db handle.  The Dart join is O(n) using a hash map.
///
/// Architecture position: data/repositories layer — created by
/// [pathRepositoryProvider].
library;

import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:sqlite3/sqlite3.dart';

import 'english_headword_lookup.dart';
import 'learning_path.dart';
import 'path_generator.dart';
import 'path_repository.dart';
import 'path_word.dart';

/// SQLite-backed [PathRepository] using base.db + one language pack.
class SqlitePathRepository implements PathRepository {
  /// Creates the repository.
  ///
  /// [baseDb] / [packDb] are the pre-opened database handles used in test
  /// mode (no file paths).  [baseDbPath] / [packDbPath] are the absolute file
  /// paths used in production for background-isolate dispatch.
  SqlitePathRepository({
    required this._baseDb,
    required this._packDb,
    this._baseDbPath,
    this._packDbPath,
    this._englishDb,
    this._englishDbPath,
  });

  final Database _baseDb;
  final Database _packDb;

  /// Pre-opened English pack used by the sync test path for translations.
  final Database? _englishDb;

  /// Absolute path to the English pack; null when unavailable or language 'en'.
  final String? _englishDbPath;

  /// Absolute path to base.db; non-null in production, null in test mode.
  final String? _baseDbPath;

  /// Absolute path to the language pack; non-null in production, null in tests.
  final String? _packDbPath;

  // ── PathRepository interface ──────────────────────────────────────────────

  @override
  Future<LearningPath?> buildPath(String language) async {
    final Stopwatch? sw = !kReleaseMode ? (Stopwatch()..start()) : null;

    List<PathWord> words;

    if (_baseDbPath != null && _packDbPath != null) {
      // Extract paths to local variables before the closure.  Closures passed
      // to Isolate.run are serialized across the isolate boundary.  Accessing
      // instance fields inside the closure implicitly captures `this`, whose
      // non-sendable Database fields (_baseDb, _packDb) trigger:
      //   "Illegal argument in isolate message: Object is unsendable".
      // Local String variables are value types and cross the boundary safely.
      final String basePath = _baseDbPath;
      final String packPath = _packDbPath;
      final String? enPath = language == 'en' ? null : _englishDbPath;
      // Production path: dispatch to a background isolate so SQLite reads do
      // not block the UI thread.
      words = await Isolate.run(
        () => _queryPathWordsIsolated(
          basePath: basePath,
          packPath: packPath,
          englishPath: enPath,
        ),
        debugName: 'buildPath:$language',
      );
    } else {
      // Test fallback: synchronous two-step query on pre-opened in-memory DBs.
      // In-memory databases cannot be ATTACHed across connections.
      words = _queryPathWordsTwoStep(
        baseDb: _baseDb,
        packDb: _packDb,
        englishDb: language == 'en' ? null : _englishDb,
      );
    }

    if (!kReleaseMode) {
      debugPrint(
        '[LexiLoom] buildPath($language): ${sw!.elapsedMilliseconds} ms  '
        '(${words.length} core words, '
        '${_baseDbPath != null ? "isolate/attach" : "sync"})',
      );
    }

    if (words.isEmpty) return null;

    final LearningPath path = PathGenerator.generate(
      language: language,
      words: words,
    );

    return path.levels.isEmpty ? null : path;
  }
}

// ── Isolate top-level function (must be top-level for Isolate.run) ─────────────

/// Opens packDb read-only, ATTACHes basePath AS base_db, queries core lemmas
/// with their category data via a single cross-schema JOIN, then DETACHes and
/// closes.
///
/// Must be a top-level function so [Isolate.run] can serialize it.
List<PathWord> _queryPathWordsIsolated({
  required String basePath,
  required String packPath,
  String? englishPath,
}) {
  // Open pack.db read-only; ATTACH inherits that mode.
  final Database packDb = sqlite3.open(packPath, mode: OpenMode.readOnly);
  try {
    packDb.execute('ATTACH DATABASE ? AS base_db', [basePath]);
    if (englishPath != null) {
      packDb.execute('ATTACH DATABASE ? AS en_db', [englishPath]);
    }
    try {
      return _queryPathWordsAttached(
        packDb: packDb,
        withEnglish: englishPath != null,
      );
    } finally {
      if (englishPath != null) packDb.execute('DETACH DATABASE en_db');
      packDb.execute('DETACH DATABASE base_db');
    }
  } finally {
    packDb.close();
  }
}

/// Runs the ATTACH-based single-JOIN query on [packDb] (base_db already ATTACHed).
///
/// Groups by lemma id so each lemma appears at most once. The lowest-ranked
/// linked sense supplies the English gloss; MIN(c.key) picks a category
/// deterministically, matching the two-step Dart join.
///
/// Required indexes:
///   base_db.concept_category PRIMARY KEY (concept_id, category_id)
///   idx_lemma_concept_c                  ON lemma_concept(concept_id)
///   idx_lemma_sort                       ON lemma(is_core, text_sort)
List<PathWord> _queryPathWordsAttached({
  required Database packDb,
  bool withEnglish = false,
}) {
  // Selects all core lemmas with their first-ranked sense gloss and
  // lexicographically first category. LEFT JOINs retain uncategorised lemmas.
  // first_concept_id is the concept behind that gloss; it keys the English
  // translation lookup.
  const String sql = '''
    SELECT l.id, l.text, l.pos, l.freq_rank, l.reading, l.romaji,
           MIN(c.key)                        AS category_key,
           COALESCE(MIN(cn.name), MIN(c.key)) AS category_name,
           (SELECT sense_c.gloss_en
            FROM lemma_concept sense_lc
            JOIN base_db.concept sense_c
              ON sense_c.id = sense_lc.concept_id
            WHERE sense_lc.lemma_id = l.id
            ORDER BY sense_lc.sense_rank, sense_lc.concept_id
            LIMIT 1)                         AS english_gloss,
           (SELECT sense_lc.concept_id
            FROM lemma_concept sense_lc
            JOIN base_db.concept sense_c
              ON sense_c.id = sense_lc.concept_id
            WHERE sense_lc.lemma_id = l.id
            ORDER BY sense_lc.sense_rank, sense_lc.concept_id
            LIMIT 1)                         AS first_concept_id
    FROM   lemma l
    LEFT JOIN lemma_concept          lc ON lc.lemma_id   = l.id
    LEFT JOIN base_db.concept_category cc ON cc.concept_id = lc.concept_id
    LEFT JOIN base_db.category        c  ON c.id          = cc.category_id
    LEFT JOIN base_db.category_name   cn ON cn.category_id = c.id
                                        AND cn.lang = 'en'
    WHERE l.is_core = 1
    GROUP BY l.id
    ORDER BY l.freq_rank
  ''';

  final ResultSet rows = packDb.select(sql);
  final List<PathWord> words = _parsePathWordRows(rows);
  if (!withEnglish) return words;

  final Map<int, String> translations = loadEnglishHeadwords(
    packDb,
    schema: 'en_db',
    conceptIds: {
      for (final Row row in rows)
        if (row['first_concept_id'] != null) row['first_concept_id'] as int,
    },
  );
  return [
    for (int i = 0; i < words.length; i++)
      words[i].withTranslation(
        translations[rows[i]['first_concept_id'] as int?],
      ),
  ];
}

/// Parses a [ResultSet] from either the ATTACH or two-step path into [PathWord]s.
List<PathWord> _parsePathWordRows(ResultSet rows) {
  return rows.map((row) {
    return PathWord(
      lemmaId: row['id'] as int,
      text: row['text'] as String,
      // pos may be NULL for some entries in older packs; default to empty string.
      pos: (row['pos'] as String?) ?? '',
      freqRank: row['freq_rank'] as int,
      reading: row['reading'] as String?,
      romaji: row['romaji'] as String?,
      englishGloss: row['english_gloss'] as String?,
      categoryKey: row['category_key'] as String?,
      categoryName: row['category_name'] as String?,
    );
  }).toList();
}

// ── Two-step path (test mode) ──────────────────────────────────────────────────

/// Two-step path word query for test mode (in-memory databases).
///
/// Step 1: core lemmas + linked concept IDs in sense-rank order from pack.db.
/// Step 2: gloss and category data from base.db.
/// Joined in Dart with a [Map] from concept_id → (categoryKey, categoryName).
///
/// Only used in tests with tiny fixture data; production uses the faster
/// ATTACH isolate path [_queryPathWordsIsolated].
List<PathWord> _queryPathWordsTwoStep({
  required Database baseDb,
  required Database packDb,
  Database? englishDb,
}) {
  // Step 1: fetch core lemmas with their concept IDs from pack.db.
  // One lemma may appear multiple times (once per concept link), so we group
  // in Dart below.
  const String lemmaSql = '''
    SELECT l.id, l.text, l.pos, l.freq_rank, l.reading, l.romaji,
           lc.concept_id, lc.sense_rank
    FROM   lemma l
    LEFT JOIN lemma_concept lc ON lc.lemma_id = l.id
    WHERE  l.is_core = 1
    ORDER  BY l.freq_rank, lc.sense_rank, lc.concept_id
  ''';

  final ResultSet lemmaRows = packDb.select(lemmaSql);

  if (lemmaRows.isEmpty) return const [];

  // Step 2: fetch concept glosses and category mappings from base.db.
  // LEFT JOINs keep concepts without categories available for their glosses.
  const String conceptSql = '''
    SELECT co.id AS concept_id, co.gloss_en,
           c.key AS category_key,
           COALESCE(cn.name, c.key) AS category_name
    FROM   concept co
    LEFT JOIN concept_category cc ON cc.concept_id = co.id
    LEFT JOIN category c ON c.id = cc.category_id
    LEFT JOIN category_name cn ON cn.category_id = c.id
                              AND cn.lang = 'en'
  ''';

  final ResultSet conceptRows = baseDb.select(conceptSql);

  // Build concept → gloss and category maps.
  // A concept may appear in multiple categories; we keep the first
  // lexicographically, matching the MIN(c.key) used in the ATTACH query.
  final Map<int, (String, String)> conceptToCategory = {};
  final Map<int, String?> conceptToGloss = {};
  for (final row in conceptRows) {
    final int conceptId = row['concept_id'] as int;
    conceptToGloss[conceptId] ??= row['gloss_en'] as String?;
    final String? catKey = row['category_key'] as String?;
    final String? catName = row['category_name'] as String?;
    if (catKey == null || catName == null) continue;
    // Only keep the lexicographically first key (mimics MIN).
    if (!conceptToCategory.containsKey(conceptId) ||
        catKey.compareTo(conceptToCategory[conceptId]!.$1) < 0) {
      conceptToCategory[conceptId] = (catKey, catName);
    }
  }

  // Group lemma rows by id; the first available gloss follows sense rank, and
  // the category is the lexicographically first one across linked concepts.
  final Map<int, _LemmaAccum> accumMap = {};
  for (final row in lemmaRows) {
    final int id = row['id'] as int;
    final int? conceptId = row['concept_id'] as int?;

    final _LemmaAccum accum = accumMap.putIfAbsent(
      id,
      () => _LemmaAccum(
        id: id,
        text: row['text'] as String,
        pos: (row['pos'] as String?) ?? '',
        freqRank: row['freq_rank'] as int,
        reading: row['reading'] as String?,
        romaji: row['romaji'] as String?,
      ),
    );

    // Try to assign a category from this concept if we don't have one yet.
    if (conceptId != null) {
      accum.firstConceptId ??= conceptId;
      accum.englishGloss ??= conceptToGloss[conceptId];
      final (String, String)? cat = conceptToCategory[conceptId];
      if (cat != null &&
          (accum.categoryKey == null ||
              cat.$1.compareTo(accum.categoryKey!) < 0)) {
        accum.categoryKey = cat.$1;
        accum.categoryName = cat.$2;
      }
    }
  }

  final Map<int, String> translations = englishDb == null
      ? const {}
      : loadEnglishHeadwords(
          englishDb,
          schema: 'main',
          conceptIds: {
            for (final _LemmaAccum a in accumMap.values)
              if (a.firstConceptId != null) a.firstConceptId!,
          },
        );

  return accumMap.values
      .map(
        (a) => PathWord(
          lemmaId: a.id,
          text: a.text,
          pos: a.pos,
          freqRank: a.freqRank,
          reading: a.reading,
          romaji: a.romaji,
          englishGloss: a.englishGloss,
          translation: translations[a.firstConceptId],
          categoryKey: a.categoryKey,
          categoryName: a.categoryName,
        ),
      )
      .toList();
}

/// Mutable accumulator used while grouping lemma rows in [_queryPathWordsTwoStep].
class _LemmaAccum {
  _LemmaAccum({
    required this.id,
    required this.text,
    required this.pos,
    required this.freqRank,
    this.reading,
    this.romaji,
  });

  final int id;
  final String text;
  final String pos;
  final int freqRank;
  final String? reading;
  final String? romaji;
  String? englishGloss;
  int? firstConceptId;
  String? categoryKey;
  String? categoryName;
}
