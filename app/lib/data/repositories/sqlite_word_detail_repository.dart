/// SQLite implementation of [WordDetailRepository].
///
/// Fetches lemma rows, concept links, translations from target packs, and
/// example sentences from the open pack databases provided by [PackManager].
/// Assembles the results into a [WordDetail] using [SenseMerger].
///
/// ## Performance strategy
///
/// sqlite3 FFI calls are synchronous on the calling thread.  When file paths
/// are available (production), [fetchWordDetail] offloads ALL database work to
/// a background isolate via [Isolate.run] so the UI thread remains responsive.
/// In test mode (in-memory databases, no file paths), the queries run
/// synchronously on the calling thread — acceptable because fixture data is tiny.
///
/// Architecture position: data/repositories layer — created by
/// [wordDetailRepositoryProvider], never touched directly by UI code.
library;

import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:sqlite3/sqlite3.dart';

import '../models/concept_info.dart';
import '../models/example_sentence.dart';
import '../models/lemma_row.dart';
import '../models/pos_section.dart';
import '../models/sense_group.dart';
import '../models/translation.dart';
import '../models/word_detail.dart';
import '../pack_manager.dart';
import 'sense_merger.dart';
import 'word_detail_repository.dart';

/// Concrete [WordDetailRepository] backed by sqlite3 pack databases.
class SqliteWordDetailRepository implements WordDetailRepository {
  /// Creates the repository.
  ///
  /// [baseDb] is the open base.db (concept table); kept for the test fallback
  /// path where [PackManager.forTest] provides in-memory databases with no
  /// file paths.
  /// [packManager] provides access to open per-language pack databases and,
  /// in production, to the file paths needed for isolate dispatch.
  SqliteWordDetailRepository({
    required this._baseDb,
    required this._packManager,
  });

  final Database _baseDb;
  final PackManager _packManager;

  // ── WordDetailRepository interface ────────────────────────────────────────

  @override
  Future<WordDetail> fetchWordDetail({
    required String text,
    required String langCode,
    required List<String> targetLangCodes,
  }) async {
    final Stopwatch? sw = kDebugMode ? (Stopwatch()..start()) : null;

    final String? basePath = _packManager.baseDbPath;
    final String? dictPath = _packManager.packPathFor(langCode);

    WordDetail result;

    if (basePath != null && dictPath != null) {
      // Production path: dispatch to background isolate so SQLite cold-start
      // reads (which can take 1–3 s on Android) do not block the UI thread.
      // All captured values are Strings — isolate-safe.
      final Map<String, String> targetPaths = {
        for (final String lang in targetLangCodes)
          if (lang != langCode)
            if (_packManager.packPathFor(lang) case final String path)
              lang: path,
        // Always include the English pack when the dictionary language is not
        // English, so SenseMerger can extract English headwords for the vocab
        // englishGloss key.  English cards are only rendered when 'en' is a
        // user-selected target language; this extra query is invisible to the UI.
        if (langCode != 'en')
          if (_packManager.packPathFor('en') case final String enPath)
            'en': enPath,
      };
      result = await Isolate.run(
        () => _fetchWordDetailIsolated(
          text: text,
          langCode: langCode,
          targetLangCodes: targetLangCodes,
          basePath: basePath,
          dictPath: dictPath,
          targetPaths: targetPaths,
        ),
        debugName: 'fetchWordDetail:$text',
      );
    } else {
      // Test fallback: synchronous queries on pre-opened in-memory databases.
      final Database? dictDb = _packManager.packFor(langCode);
      if (dictDb == null) {
        return WordDetail(
          text: text,
          dictLang: langCode,
          posSections: const [],
        );
      }
      final Map<String, Database> targetDbs = {
        for (final String lang in targetLangCodes)
          if (lang != langCode)
            if (_packManager.packFor(lang) case final Database db) lang: db,
        // Always include English pack for headword extraction (see production path).
        if (langCode != 'en')
          if (_packManager.packFor('en') case final Database db) 'en': db,
      };
      result = _queryWordDetail(
        text: text,
        langCode: langCode,
        targetLangCodes: targetLangCodes,
        baseDb: _baseDb,
        dictDb: dictDb,
        targetDbs: targetDbs,
      );
    }

    if (kDebugMode) {
      debugPrint(
        '[LexiLoom] fetchWordDetail "$text" ($langCode): '
        '${sw!.elapsedMilliseconds} ms  '
        '(${result.posSections.length} pos sections, '
        '${basePath != null ? "isolate" : "sync"})',
      );
    }
    return result;
  }
}

// ── Isolate entry point ───────────────────────────────────────────────────────

/// Opens fresh file-backed databases, runs all queries, closes them.
///
/// Called from [Isolate.run] so it executes on a background thread.  All
/// parameters are immutable Dart values (strings) that transfer between
/// isolates without copying native resources.
WordDetail _fetchWordDetailIsolated({
  required String text,
  required String langCode,
  required List<String> targetLangCodes,
  required String basePath,
  required String dictPath,
  required Map<String, String> targetPaths,
}) {
  final Database baseDb = sqlite3.open(basePath, mode: OpenMode.readOnly);
  final Database dictDb = sqlite3.open(dictPath, mode: OpenMode.readOnly);
  final Map<String, Database> targetDbs = {
    for (final MapEntry<String, String> e in targetPaths.entries)
      e.key: sqlite3.open(e.value, mode: OpenMode.readOnly),
  };
  try {
    return _queryWordDetail(
      text: text,
      langCode: langCode,
      targetLangCodes: targetLangCodes,
      baseDb: baseDb,
      dictDb: dictDb,
      targetDbs: targetDbs,
    );
  } finally {
    // Always close in the isolate — the caller's handles are separate objects.
    baseDb.close();
    dictDb.close();
    for (final Database db in targetDbs.values) {
      db.close();
    }
  }
}

// ── Pure query logic ──────────────────────────────────────────────────────────

/// Executes all queries and assembles a [WordDetail] from open [Database] handles.
///
/// Shared by the isolate path ([_fetchWordDetailIsolated]) and the synchronous
/// test path.  Takes no instance state — all inputs are explicit parameters.
WordDetail _queryWordDetail({
  required String text,
  required String langCode,
  required List<String> targetLangCodes,
  required Database baseDb,
  required Database dictDb,
  required Map<String, Database> targetDbs,
}) {
  // ── Step 1: query lemma rows ──────────────────────────────────────────────
  // Exact match first (preserves German capitalisation etc.); fall back to
  // case-insensitive if no exact match is found.
  List<LemmaRow> lemmaRows = _queryLemmaRows(dictDb, text, caseSensitive: true);
  if (lemmaRows.isEmpty) {
    lemmaRows = _queryLemmaRows(dictDb, text, caseSensitive: false);
  }
  if (lemmaRows.isEmpty) {
    return WordDetail(text: text, dictLang: langCode, posSections: const []);
  }

  // ── Step 2: collect concept IDs per lemma row ─────────────────────────────
  // conceptsForRow maps lemma_id → ordered list of concept IDs (by sense_rank).
  final Map<int, List<int>> conceptsForRow = {};
  final Set<int> allConceptIds = {};

  for (final LemmaRow row in lemmaRows) {
    final ResultSet lcRows = dictDb.select(
      '''
      SELECT concept_id FROM lemma_concept
      WHERE lemma_id = ?
      ORDER BY sense_rank
      ''',
      [row.id],
    );
    final List<int> ids = [for (final Row r in lcRows) r['concept_id'] as int];
    conceptsForRow[row.id] = ids;
    allConceptIds.addAll(ids);
  }

  if (allConceptIds.isEmpty) {
    return WordDetail(text: text, dictLang: langCode, posSections: const []);
  }

  // ── Step 3: batch-fetch ConceptInfos from base.db ─────────────────────────
  final String placeholders = List.filled(allConceptIds.length, '?').join(', ');
  final ResultSet conceptRows = baseDb.select('''
    SELECT id, stable_key, gloss_en, pos
    FROM concept
    WHERE id IN ($placeholders)
    ''', allConceptIds.toList());
  final Map<int, ConceptInfo> conceptById = {
    for (final Row r in conceptRows)
      (r['id'] as int): ConceptInfo(
        id: r['id'] as int,
        stableKey: r['stable_key'] as String,
        glossEn: r['gloss_en'] as String?,
        pos: r['pos'] as String?,
      ),
  };

  // ── Step 4: fetch translations per concept from each target pack ──────────
  // translsByConceptId[conceptId] → list of Translation (all target languages)
  // We loop over targetDbs.keys rather than targetLangCodes so that the English
  // pack (added unconditionally when dictLang != 'en') is always queried for
  // headword extraction, even if 'en' is not a user-selected target language.
  final Map<int, List<Translation>> translsByConceptId = {};

  for (final String targetLang in targetDbs.keys) {
    final Database targetDb = targetDbs[targetLang]!;
    final ResultSet tRows = targetDb.select('''
      SELECT l.id AS lemma_id, l.text, l.article, l.gender, l.ipa,
             l.reading, l.romaji, l.freq_rank, lc.concept_id
      FROM lemma l
      JOIN lemma_concept lc ON lc.lemma_id = l.id
      WHERE lc.concept_id IN ($placeholders)
      ''', allConceptIds.toList());
    for (final Row r in tRows) {
      final int conceptId = r['concept_id'] as int;
      translsByConceptId
          .putIfAbsent(conceptId, () => [])
          .add(
            Translation(
              langCode: targetLang,
              lemmaId: r['lemma_id'] as int?,
              lemmaText: r['text'] as String,
              freqRank: r['freq_rank'] as int?,
              article: r['article'] as String?,
              gender: r['gender'] as String?,
              ipa: r['ipa'] as String?,
              reading: r['reading'] as String?,
              romaji: r['romaji'] as String?,
            ),
          );
    }
  }

  // ── Step 5: fetch best example per lemma row ──────────────────────────────
  // "Best" means: has a translation in the dict language, then by example ID.
  // After selecting the best example, fetch ALL its example_translation rows
  // so each LanguageCard can show the translation in its own language.
  final Map<int, ExampleSentence?> exampleByConceptId = {};

  for (final LemmaRow row in lemmaRows) {
    final ResultSet eRows = dictDb.select(
      '''
      SELECT e.id, e.concept_id, e.text, et.source_id
      FROM example e
      LEFT JOIN example_translation et
             ON et.example_id = e.id AND et.lang = ?
      WHERE e.lemma_id = ?
      ORDER BY CASE WHEN et.text IS NOT NULL THEN 0 ELSE 1 END, e.id
      LIMIT 1
      ''',
      [langCode, row.id],
    );
    if (eRows.isEmpty) continue;

    final Row er = eRows.first;
    final int exampleId = er['id'] as int;

    final ResultSet transRows = dictDb.select(
      'SELECT lang, text FROM example_translation WHERE example_id = ?',
      [exampleId],
    );
    final Map<String, String> translsByLang = {
      for (final Row r in transRows) r['lang'] as String: r['text'] as String,
    };

    final ExampleSentence sentence = ExampleSentence(
      text: er['text'] as String,
      translationsByLang: translsByLang,
      sourceId: er['source_id'] as String?,
    );

    final int? exConceptId = er['concept_id'] as int?;
    final List<int> rowConcepts = conceptsForRow[row.id] ?? const [];
    final int assignedConcept =
        (exConceptId != null && rowConcepts.contains(exConceptId))
        ? exConceptId
        : (rowConcepts.isNotEmpty ? rowConcepts.first : -1);

    if (assignedConcept >= 0) {
      exampleByConceptId[assignedConcept] = sentence;
    }
  }

  // ── Step 6: build PosSections ─────────────────────────────────────────────
  final SenseMerger merger = SenseMerger();
  final List<PosSection> sections = [];

  for (final LemmaRow row in lemmaRows) {
    final List<int> ids = conceptsForRow[row.id] ?? const [];
    if (ids.isEmpty) continue;

    final List<ConceptInfo> rowConcepts = [
      for (final int id in ids)
        if (conceptById.containsKey(id)) conceptById[id]!,
    ];
    final Map<int, List<Translation>> rowTransls = {
      for (final int id in ids)
        if (translsByConceptId.containsKey(id)) id: translsByConceptId[id]!,
    };
    final Map<int, ExampleSentence?> rowExamples = {
      for (final int id in ids) id: exampleByConceptId[id],
    };

    final List<SenseGroup> groups = merger.merge(
      rowConcepts,
      rowTransls,
      rowExamples,
    );

    sections.add(PosSection(pos: row.pos, lemmaRow: row, senseGroups: groups));
  }

  return WordDetail(text: text, dictLang: langCode, posSections: sections);
}

/// Queries lemma rows for [text] from [db].
///
/// [caseSensitive] controls whether the WHERE clause uses exact equality
/// (= :text) or case-insensitive equality (lower(text) = lower(:text)).
/// Results are ordered by freq_rank nulls last, then by pos, so the first
/// row for each POS is the most-frequent one.
List<LemmaRow> _queryLemmaRows(
  Database db,
  String text, {
  required bool caseSensitive,
}) {
  final String whereClause = caseSensitive
      ? 'text = ?'
      : 'lower(text) = lower(?)';
  final ResultSet rows = db.select(
    '''
    SELECT *
    FROM lemma
    WHERE $whereClause
    ORDER BY CASE WHEN freq_rank IS NULL THEN 1 ELSE 0 END, freq_rank, pos
    ''',
    [text],
  );
  return [
    for (final Row r in rows)
      LemmaRow(
        id: r['id'] as int,
        text: r['text'] as String,
        textSort: r['text_sort'] as String,
        textUnaccented: r['text_unaccented'] as String,
        reading: r['reading'] as String?,
        romaji: r['romaji'] as String?,
        ipa: r['ipa'] as String?,
        pos: r['pos'] as String,
        gender: r['gender'] as String?,
        article: r['article'] as String?,
        freqRank: r['freq_rank'] as int?,
        isCore: (r['is_core'] as int?) == 1,
      ),
  ];
}
