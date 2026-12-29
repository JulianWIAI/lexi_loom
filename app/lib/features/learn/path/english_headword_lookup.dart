/// Looks up English headwords for concept ids in an English language pack.
///
/// The learning path stores only the concept's long English gloss per word.
/// This helper adds the short translation (e.g. "hand") by finding the English
/// lemmas linked to the same concept, mirroring what the word detail screen and
/// [VocabReResolver] do.
///
/// Architecture position: features/learn/path layer — used by
/// [SqlitePathRepository], including inside its background isolate.
library;

import 'package:sqlite3/sqlite3.dart';

/// Maximum number of English headwords joined into one translation string.
const int kPathTranslationMaxHeadwords = 3;

/// Returns concept id → "headword / headword" for every id in [conceptIds].
///
/// [db] must be able to see the English pack under [schema] ('main' when [db]
/// is the English pack itself, or the ATTACH alias such as 'en_db').
/// Concepts without an English lemma are absent from the result.  Headwords are
/// ordered most frequent first (unranked last), at most
/// [kPathTranslationMaxHeadwords] each.
Map<int, String> loadEnglishHeadwords(
  Database db, {
  required String schema,
  required Set<int> conceptIds,
}) {
  if (conceptIds.isEmpty) return const {};

  // Concept ids are ints from our own query, so inlining them is injection-safe
  // and avoids SQLite's bound-variable limit for a few thousand ids.
  final String idList = conceptIds.join(',');

  // One row per (concept, English lemma), most frequent lemma first; ranked
  // lemmas sort before unranked ones (NULL freq_rank) and ties fall back to id
  // so the output is deterministic.
  final ResultSet rows = db.select('''
    SELECT lc.concept_id AS concept_id, l.text AS text
    FROM   $schema.lemma_concept lc
    JOIN   $schema.lemma l ON l.id = lc.lemma_id
    WHERE  lc.concept_id IN ($idList)
    ORDER  BY CASE WHEN l.freq_rank IS NULL THEN 1 ELSE 0 END,
              l.freq_rank, l.id
  ''');

  final Map<int, List<String>> byConcept = {};
  for (final Row row in rows) {
    final List<String> texts = byConcept.putIfAbsent(
      row['concept_id'] as int,
      () => <String>[],
    );
    final String text = row['text'] as String;
    if (texts.length < kPathTranslationMaxHeadwords && !texts.contains(text)) {
      texts.add(text);
    }
  }
  return {for (final e in byConcept.entries) e.key: e.value.join(' / ')};
}
