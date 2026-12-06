/// One-time migration service that back-fills the [VocabEntry.englishGloss]
/// and [VocabEntry.senseDefinition] columns for entries saved before schema v3.
///
/// **Problem:** Before schema v3, [VocabEntry.englishGloss] stored the sense
/// definition text (e.g. 'body part at the end of the arm') rather than the
/// English headword(s) (e.g. 'hand / arm').  Schema v3 added the
/// [senseDefinition] column so the headword can serve as a stable unique key
/// while the description remains displayable.
///
/// **What this service does:** For every vocab entry where [senseDefinition] is
/// NULL and [englishGloss] is non-empty, it looks up the word in the installed
/// dict pack and English pack to find the English headword(s).  On success:
///   - [englishGloss] is updated to the headword(s) (e.g. 'hand / arm').
///   - [senseDefinition] is set to the former [englishGloss] value (the description).
/// When no English headwords can be resolved (pack not installed, word not
/// found), [senseDefinition] is set to the existing [englishGloss] text so the
/// row is never re-processed on subsequent launches.
///
/// **Idempotency:** Entries that already have [senseDefinition] set are skipped,
/// so re-running this service on subsequent launches is a cheap no-op once all
/// rows have been processed.
///
/// Architecture position: data/repositories layer — triggered once at app start
/// by [vocabReResolveProvider] after packs are ready.
library;

import 'package:drift/drift.dart';
import 'package:sqlite3/sqlite3.dart';

import '../pack_manager.dart';
import '../user_database.dart';

/// Resolves English headwords for pre-v3 vocab entries.
class VocabReResolver {
  /// Creates the resolver.
  ///
  /// [db] is the user database to read and update.
  /// [packManager] provides access to the installed language packs.
  const VocabReResolver({required this.db, required this.packManager});

  final UserDatabase db;
  final PackManager packManager;

  /// Scans for unresolved entries and updates them with English headwords.
  ///
  /// Entries where [VocabEntry.senseDefinition] is already set are skipped.
  /// An entry is considered unresolved when:
  ///   - [VocabEntry.senseDefinition] IS NULL
  ///   - [VocabEntry.englishGloss] is non-empty (not a migrated favorite)
  ///
  /// Returns the number of entries that were updated.
  Future<int> reResolve() async {
    // Find candidates: senseDefinition is NULL and englishGloss is non-empty.
    final List<VocabEntry> entries =
        await (db.select(db.vocabEntries)
              ..where(
                (t) => t.senseDefinition.isNull() & t.englishGloss.isNotValue(''),
              ))
            .get();

    if (entries.isEmpty) return 0;

    int updated = 0;
    for (final VocabEntry entry in entries) {
      final List<String>? headwords = _fetchEnglishHeadwords(
        entry.language,
        entry.headwordText,
      );

      if (headwords != null && headwords.isNotEmpty) {
        // Success: update englishGloss to headwords, move old value to senseDefinition.
        final String newGloss = headwords.take(3).join(' / ');
        await (db.update(db.vocabEntries)
              ..where((t) => t.id.equals(entry.id)))
            .write(
              VocabEntriesCompanion(
                englishGloss: Value(newGloss),
                senseDefinition: Value(entry.englishGloss),
              ),
            );
      } else {
        // Pack not installed or word not found: set senseDefinition so the
        // row is not re-processed.  englishGloss keeps its current value
        // (the description) which at least shows something to the user.
        await (db.update(db.vocabEntries)
              ..where((t) => t.id.equals(entry.id)))
            .write(
              VocabEntriesCompanion(
                senseDefinition: Value(entry.englishGloss),
              ),
            );
      }
      updated++;
    }

    return updated;
  }

  // ── Private helpers ──────────────────────────────────────────────────────────

  /// Returns up to 3 English lemma texts for [headwordText] in [language],
  /// ordered by frequency rank ascending (most frequent first).
  ///
  /// Returns null when the dict pack for [language] or the English pack is not
  /// installed.  Returns an empty list when the word has no English translations.
  List<String>? _fetchEnglishHeadwords(String language, String headwordText) {
    if (language == 'en') {
      // English words are their own headword; nothing to resolve.
      return [headwordText];
    }

    final Database? dictDb = packManager.packFor(language);
    if (dictDb == null) return null;

    final Database? enDb = packManager.packFor('en');
    if (enDb == null) return null;

    // Find concept IDs linked to this lemma (case-insensitive fallback).
    final ResultSet lcRows = dictDb.select(
      '''
      SELECT DISTINCT lc.concept_id
      FROM lemma l
      JOIN lemma_concept lc ON lc.lemma_id = l.id
      WHERE lower(l.text) = lower(?)
      LIMIT 20
      ''',
      [headwordText],
    );
    if (lcRows.isEmpty) return const [];

    final List<int> conceptIds = [
      for (final Row r in lcRows) r['concept_id'] as int,
    ];
    final String placeholders = List.filled(conceptIds.length, '?').join(', ');

    // Look up English lemmas that share any of these concepts.
    // Sorted by freq_rank ascending (nulls last) so the most common word leads.
    final ResultSet enRows = enDb.select(
      '''
      SELECT DISTINCT l.text, l.freq_rank
      FROM lemma l
      JOIN lemma_concept lc ON lc.lemma_id = l.id
      WHERE lc.concept_id IN ($placeholders)
      ORDER BY CASE WHEN l.freq_rank IS NULL THEN 1 ELSE 0 END, l.freq_rank
      LIMIT 3
      ''',
      conceptIds,
    );

    return [for (final Row r in enRows) r['text'] as String];
  }
}
