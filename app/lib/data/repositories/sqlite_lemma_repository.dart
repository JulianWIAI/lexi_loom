/// SQLite implementation of [LemmaRepository].
///
/// Executes SQL against an open pack [Database] provided at construction time.
/// Heavy queries are synchronous for now; if profiling shows they exceed ~16 ms
/// they should be moved to an isolate (CLAUDE.md §12).
///
/// Architecture position: data/repositories layer — created by
/// [lemmaRepositoryProvider] and never touched directly by UI code.
library;

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:sqlite3/sqlite3.dart';

import '../../core/text_utils.dart';
import '../models/form_result.dart';
import '../models/headword.dart';
import 'lemma_repository.dart';

/// Concrete [LemmaRepository] backed by an open sqlite3 pack [Database].
class SqliteLemmaRepository implements LemmaRepository {
  /// Creates a repository for the given open [packDb].
  ///
  /// [packDb] must already be open and must remain open for the lifetime of
  /// this repository. Closing it externally while queries are in flight is
  /// undefined behaviour.
  SqliteLemmaRepository(this._packDb, {this.languageCode});

  final Database _packDb;

  /// Optional BCP-47 code used for language-specific lookup normalization.
  final String? languageCode;

  // ── LemmaRepository interface ─────────────────────────────────────────────

  @override
  Future<List<Headword>> listHeadwords({
    required bool coreOnly,
    String? afterKey,
    String? startKey,
    required int limit,
  }) async {
    // Fetch limit*3 raw rows to have headroom for Dart-side deduplication.
    // Keyset paging on text_sort avoids full scans on deep pages (see
    // docs/decisions-app.md §2026-11-18 — Keyset paging on text_sort).
    final int batchSize = limit * 3;
    final Stopwatch? sw = kDebugMode ? (Stopwatch()..start()) : null;

    final ResultSet rows = _packDb.select(
      '''
      SELECT text, text_sort, pos, freq_rank, is_core, reading, romaji
      FROM lemma
      WHERE (:coreOnly = 0 OR is_core = 1)
        AND (:afterKey IS NULL OR text_sort > :afterKey)
        AND (:startKey IS NULL OR text_sort >= :startKey)
      ORDER BY text_sort,
               CASE WHEN freq_rank IS NULL THEN 1 ELSE 0 END,
               freq_rank ASC
      LIMIT :batchSize
      ''',
      [coreOnly ? 1 : 0, afterKey, startKey, batchSize],
    );

    final List<Headword> result = _deduplicateHeadwords(rows, limit);

    if (kDebugMode) {
      sw!.stop();
      // 'firstPage' on first call (afterKey == null); 'keysetPage' on letter-jumps.
      // If this exceeds ~50 ms on the phone, move the SQL call to a background
      // isolate (see CLAUDE.md §12 and docs/HANDOFF_app.md perf section).
      final String label = afterKey == null ? 'firstPage' : 'keysetPage';
      debugPrint(
        '[LexiLoom] $label: ${sw.elapsedMilliseconds} ms  (${result.length} headwords)',
      );
    }

    return result;
  }

  @override
  Future<int> headwordCount({required bool coreOnly}) async {
    // COUNT(DISTINCT lower(text)) counts each unique headword once regardless
    // of how many POS rows share the same text.
    final ResultSet rows = _packDb.select(
      '''
      SELECT COUNT(DISTINCT lower(text)) AS cnt
      FROM lemma
      WHERE (:coreOnly = 0 OR is_core = 1)
      ''',
      [coreOnly ? 1 : 0],
    );
    return (rows.first['cnt'] as int?) ?? 0;
  }

  @override
  Future<Map<String, String>> letterIndex({required bool coreOnly}) async {
    // One row per distinct first character of text_sort, with the smallest
    // text_sort value that starts with that character.  The LetterStrip uses
    // the first_key to keyset-page directly to that letter.
    final ResultSet rows = _packDb.select(
      '''
      SELECT DISTINCT substr(text_sort, 1, 1) AS letter,
                      min(text_sort) AS first_key
      FROM lemma
      WHERE (:coreOnly = 0 OR is_core = 1)
      GROUP BY letter
      ORDER BY letter
      ''',
      [coreOnly ? 1 : 0],
    );

    final Map<String, String> index = {};
    for (final Row row in rows) {
      final String? letter = row['letter'] as String?;
      final String? firstKey = row['first_key'] as String?;
      if (letter != null && firstKey != null) {
        index[letter] = firstKey;
      }
    }
    return index;
  }

  @override
  Future<Map<String, int>> letterCounts({required bool coreOnly}) async {
    // COUNT(DISTINCT lower(text)) counts each unique headword once, matching
    // the deduplication that listHeadwords applies on the Dart side.
    final Stopwatch? sw = kDebugMode ? (Stopwatch()..start()) : null;

    final ResultSet rows = _packDb.select(
      '''
      SELECT substr(text_sort, 1, 1) AS letter,
             COUNT(DISTINCT lower(text)) AS cnt
      FROM lemma
      WHERE (:coreOnly = 0 OR is_core = 1)
      GROUP BY letter
      ORDER BY letter
      ''',
      [coreOnly ? 1 : 0],
    );

    final Map<String, int> counts = {};
    for (final Row row in rows) {
      final String? letter = row['letter'] as String?;
      final int? cnt = row['cnt'] as int?;
      if (letter != null && cnt != null) {
        counts[letter] = cnt;
      }
    }

    if (kDebugMode) {
      sw!.stop();
      debugPrint(
        '[LexiLoom] letterCounts: ${sw.elapsedMilliseconds} ms  (${counts.length} letters)',
      );
    }
    return counts;
  }

  @override
  Future<List<Headword>> searchHeadwords({
    required String query,
    required bool coreOnly,
    required int limit,
  }) async {
    // Build the FTS5 prefix query term; returns '' when input is blank.
    final String ftsQuery = TextUtils.fts5PrefixQuery(query);
    if (ftsQuery.isEmpty) return const [];

    final int batchSize = limit * 3;
    final Stopwatch? sw = kDebugMode ? (Stopwatch()..start()) : null;

    // FTS5 column filter syntax: 'text_unaccented : "term"*' restricts the
    // prefix match to the text_unaccented column so accented input (e.g. 'bän')
    // matches the stored unaccented form 'ban'.  The 'OR romaji : "term"*'
    // branch lets Latin-alphabet input find entries whose pack-provided
    // romanization starts with those letters. FTS5's default unicode61
    // tokenizer removes common tone and accent marks from both sides.
    final ResultSet rows = _packDb.select(
      '''
      SELECT l.text, l.text_sort, l.pos, l.freq_rank, l.is_core, l.reading,
             l.romaji
      FROM lemma l
      JOIN lemma_fts f ON f.rowid = l.id
      WHERE (:coreOnly = 0 OR l.is_core = 1)
        AND lemma_fts MATCH ('text_unaccented : ' || :query || ' OR romaji : ' || :query)
      ORDER BY l.text_sort,
               CASE WHEN l.freq_rank IS NULL THEN 1 ELSE 0 END,
               l.freq_rank
      LIMIT :batchSize
      ''',
      [coreOnly ? 1 : 0, ftsQuery, batchSize],
    );

    final List<Headword> result = _deduplicateHeadwords(rows, limit);

    if (kDebugMode) {
      sw!.stop();
      debugPrint(
        '[LexiLoom] search "$query": ${sw.elapsedMilliseconds} ms  (${result.length} headwords)',
      );
    }

    return result;
  }

  @override
  Future<List<FormResult>> searchForms({
    required String query,
    required int limit,
  }) async {
    if (query.isEmpty) return const [];

    // form_index is an optional table added in a later pipeline version.
    // Packs that pre-date it return empty rather than throwing.
    if (!_hasTable('form_index')) return const [];

    // Exact case-insensitive match: the user typed the full inflected form.
    final ResultSet rows = _packDb.select(
      '''
      SELECT fi.form, fi.lemma_id, l.text AS lemma_text, fi.pos, fi.features
      FROM form_index fi
      JOIN lemma l ON l.id = fi.lemma_id
      WHERE lower(fi.form) = lower(?)
      LIMIT ?
      ''',
      [query, limit],
    );

    return [
      for (final Row r in rows)
        FormResult(
          form: r['form'] as String,
          lemmaId: r['lemma_id'] as int,
          lemmaText: r['lemma_text'] as String,
          pos: (r['pos'] as String?) ?? '',
          features: r['features'] as String?,
        ),
    ];
  }

  @override
  Future<Headword?> randomCoreHeadword(int seed) async {
    final int count = await headwordCount(coreOnly: true);
    if (count == 0) return null;
    final int offset = seed.abs() % count;

    // Step 1: get the lower(text) value at [offset] in the A-Z sorted core
    // headword list.  GROUP BY deduplicates multi-POS rows that share the same
    // text; ORDER BY MIN(text_sort) gives stable A-Z ordering.
    final ResultSet keyRows = _packDb.select(
      '''
      SELECT lower(text) AS key
      FROM lemma
      WHERE is_core = 1
      GROUP BY lower(text)
      ORDER BY MIN(text_sort)
      LIMIT 1 OFFSET ?
      ''',
      [offset],
    );
    if (keyRows.isEmpty) return null;
    final String key = keyRows.first['key'] as String;

    // Step 2: fetch all POS rows for that text so the deduplicator can build
    // the full [Headword.posList].  ORDER BY freq_rank ensures the canonical
    // (most frequent) row comes first.
    final ResultSet rows = _packDb.select(
      '''
      SELECT text, text_sort, pos, freq_rank, is_core, reading, romaji
      FROM lemma
      WHERE is_core = 1
        AND lower(text) = ?
      ORDER BY CASE WHEN freq_rank IS NULL THEN 1 ELSE 0 END, freq_rank ASC
      ''',
      [key],
    );

    final List<Headword> headwords = _deduplicateHeadwords(rows, 1);
    return headwords.isNotEmpty ? headwords.first : null;
  }

  @override
  Future<List<Headword>> headwordsForLevel(
    int level, {
    required int limit,
  }) async {
    // Level N covers freq_rank (N-1)*500+1 … N*500 (1-based, 500-word bands).
    // Non-positive levels have no valid 1-based rank band.
    if (level < 1) return const [];
    final int rankFrom = (level - 1) * 500 + 1;
    final int rankTo = level * 500;
    final Stopwatch? sw = kDebugMode ? (Stopwatch()..start()) : null;

    // Keep all rows in the bounded rank band together by headword before
    // deduplication; a headword can have more than three POS rows.
    final ResultSet rows = _packDb.select(
      '''
      SELECT text, text_sort, pos, freq_rank, is_core, reading, romaji
      FROM lemma
      WHERE freq_rank >= ? AND freq_rank <= ?
      ORDER BY MIN(freq_rank) OVER (PARTITION BY lower(text)),
               lower(text), freq_rank, text_sort
      ''',
      [rankFrom, rankTo],
    );

    final List<Headword> result = _deduplicateHeadwords(rows, limit);

    if (kDebugMode) {
      sw!.stop();
      debugPrint(
        '[LexiLoom] headwordsForLevel($level): ${sw.elapsedMilliseconds} ms  (${result.length} headwords)',
      );
    }
    return result;
  }

  @override
  Future<int> countCoreInSet(List<String> texts) async {
    if (texts.isEmpty) return 0;

    // Build a '?,?,?,...' placeholder list for the IN clause. sqlite3 does not
    // support binding a Dart list directly, so we construct the SQL string.
    final String placeholders = List.filled(texts.length, '?').join(', ');
    final List<String> lowered = texts.map((t) => t.toLowerCase()).toList();

    // COUNT(DISTINCT ...) ignores the multi-POS dedup issue: a word with noun
    // and verb rows is counted once whether one or both texts appear in [texts].
    final ResultSet rows = _packDb.select('''
      SELECT COUNT(DISTINCT lower(text)) AS cnt
      FROM lemma
      WHERE is_core = 1
        AND lower(text) IN ($placeholders)
      ''', lowered);
    return (rows.first['cnt'] as int?) ?? 0;
  }

  // ── Private helpers ───────────────────────────────────────────────────────

  /// Returns true when [tableName] exists in the pack database.
  ///
  /// Used to gracefully handle packs that pre-date optional schema additions
  /// such as form_index; querying sqlite_master is O(1) and cached by SQLite.
  bool _hasTable(String tableName) {
    final ResultSet rows = _packDb.select(
      "SELECT 1 FROM sqlite_master WHERE type='table' AND name=?",
      [tableName],
    );
    return rows.isNotEmpty;
  }

  /// Deduplicates a [ResultSet] of lemma rows into at most [limit] [Headword]s.
  ///
  /// Rows are already sorted by text_sort + freq_rank (nulls last), so we
  /// iterate once and group consecutive rows that share the same lower(text).
  /// The first row in each group (the one with the lowest freq_rank) becomes
  /// the canonical headword; subsequent rows in the group contribute their POS
  /// to [Headword.posList].
  List<Headword> _deduplicateHeadwords(ResultSet rows, int limit) {
    final List<Headword> result = [];
    String? currentKey; // lower(text) of the current group
    String currentText = '';
    String currentTextSort = '';
    bool currentIsCore = false;
    int? currentFreqRank;
    String? currentReading;
    String? currentRomaji;
    final List<String> currentPosList = [];

    void flush() {
      if (currentKey == null) return;
      final List<String> sortedPos = List<String>.from(
        currentPosList.toSet().toList()..sort(),
      );
      result.add(
        Headword(
          text: currentText,
          textSort: currentTextSort,
          isCore: currentIsCore,
          posList: sortedPos,
          freqRank: currentFreqRank,
          reading: currentReading,
          romaji: currentRomaji,
        ),
      );
      currentPosList.clear();
      currentReading = null;
      currentRomaji = null;
    }

    for (final Row row in rows) {
      if (result.length >= limit) break;

      final String text = row['text'] as String;
      final String key = text.toLowerCase();
      final String textSort = row['text_sort'] as String;
      final String pos = (row['pos'] as String?) ?? '';
      final int? freqRank = row['freq_rank'] as int?;
      final bool isCore = (row['is_core'] as int?) == 1;
      // reading is only set for Japanese packs; null for all others.
      final String? reading = row['reading'] as String?;
      final String? romaji = row['romaji'] as String?;

      if (key != currentKey) {
        // Starting a new headword group — flush the previous one first.
        flush();
        currentKey = key;
        currentText = text;
        currentTextSort = textSort;
        currentFreqRank = freqRank;
        currentIsCore = isCore;
        currentReading = reading;
        currentRomaji = romaji;
        if (pos.isNotEmpty) currentPosList.add(pos);
        currentReading ??= reading;
        currentRomaji ??= romaji;
      } else {
        // Same headword, different POS row — accumulate POS only.
        // The canonical text and textSort stay from the first (lowest-rank) row.
        // Update freq_rank if this row has a lower value (should not happen
        // given the ORDER BY, but guard anyway).
        if (freqRank != null &&
            (currentFreqRank == null || freqRank < currentFreqRank)) {
          currentFreqRank = freqRank;
          currentText = text;
          currentTextSort = textSort;
        }
        if (pos.isNotEmpty) currentPosList.add(pos);
      }
    }
    // Flush the last group.
    if (result.length < limit) flush();

    return result;
  }

  // ── LemmaRepository.readingForText ───────────────────────────────────────

  @override
  Future<String?> readingForText(String headwordText) async {
    // Single-row lookup by exact text match — fast via the text column's
    // implicit rowid index.  LIMIT 1 stops after the first matching lemma row
    // (there may be multiple rows for the same text with different POS, but
    // they all share the same kana reading for a given headword).
    final ResultSet rows = _packDb.select(
      'SELECT reading FROM lemma WHERE text = ? LIMIT 1',
      [headwordText],
    );
    if (rows.isEmpty) return null;
    return rows.first['reading'] as String?;
  }

  /// Returns a non-empty pack-provided Latin reading for [headwordText].
  ///
  /// Multi-POS headwords may have several lemma rows, so the first available
  /// romanization is returned rather than a null value from an earlier row.
  @override
  Future<String?> romanizationForText(String headwordText) async {
    // The ordering keeps selection deterministic when multiple POS rows exist.
    final ResultSet rows = _packDb.select(
      '''
      SELECT romaji
      FROM lemma
      WHERE text = ? AND romaji IS NOT NULL AND trim(romaji) != ''
      ORDER BY CASE WHEN freq_rank IS NULL THEN 1 ELSE 0 END, freq_rank, pos
      LIMIT 1
      ''',
      [headwordText],
    );
    if (rows.isNotEmpty) return rows.first['romaji'] as String?;
    if (languageCode != 'ru') return null;

    // Russian translation output may differ from the pack headword by case or
    // by optional stress marks. The pack's text_unaccented column is already
    // lowercase and has combining marks removed by the data pipeline.
    final String normalizedText = _normalizeRussianLookupText(headwordText);
    final ResultSet normalizedRows = _packDb.select(
      '''
      SELECT romaji
      FROM lemma
      WHERE text_unaccented = ?
        AND romaji IS NOT NULL
        AND trim(romaji) != ''
      ORDER BY CASE WHEN freq_rank IS NULL THEN 1 ELSE 0 END, freq_rank, pos
      LIMIT 1
      ''',
      [normalizedText],
    );
    if (normalizedRows.isEmpty) return null;
    return normalizedRows.first['romaji'] as String?;
  }

  String _normalizeRussianLookupText(String text) {
    final StringBuffer buffer = StringBuffer();
    for (final int rune in text.trim().runes) {
      // Remove combining diacritics such as U+0301, which marks Russian stress.
      if (rune >= 0x0300 && rune <= 0x036F) continue;
      buffer.write(String.fromCharCode(rune));
    }
    return buffer.toString().toLowerCase();
  }
}
