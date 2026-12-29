/// Abstract interface for lemma repository operations.
///
/// Defines the contract for querying lemma rows from a pack database. The
/// concrete implementation [SqliteLemmaRepository] executes SQL against an
/// open sqlite3 [Database]; tests inject an in-memory fixture database.
///
/// Architecture position: data/repositories layer — consumed by
/// [lemmaRepositoryProvider] and the [BrowseScreen] via the provider.
library;

import '../models/form_result.dart';
import '../models/headword.dart';

/// Repository contract for headword listing and search.
///
/// All methods are async so the implementation can run heavy queries in an
/// isolate without changing the calling code (CLAUDE.md §12).
abstract class LemmaRepository {
  /// Returns a page of headwords in A-Z order.
  ///
  /// Uses keyset paging: [afterKey] is the [Headword.textSort] value of the
  /// last item from the previous page. Pass null for the first page.
  /// [coreOnly] restricts results to Core 3 000 lemmas when true.
  /// [limit] is the maximum number of distinct headwords to return.
  Future<List<Headword>> listHeadwords({
    required bool coreOnly,
    String? afterKey,
    required int limit,
  });

  /// Returns the total count of distinct headwords matching [coreOnly].
  ///
  /// Used to show a "N words" count in the UI and to know when paging is
  /// complete.
  Future<int> headwordCount({required bool coreOnly});

  /// Returns a map from each letter to the first [Headword.textSort] value
  /// that starts with that letter.
  ///
  /// The letter strip uses this map to scroll the list to the correct keyset
  /// position when the user taps a letter.
  Future<Map<String, String>> letterIndex({required bool coreOnly});

  /// Returns a map from each letter to the count of distinct headwords
  /// whose [text_sort] starts with that letter.
  ///
  /// Used by the letter rail to show per-letter word counts.
  Future<Map<String, int>> letterCounts({required bool coreOnly});

  /// Returns headwords matching [query] via FTS5 prefix search.
  ///
  /// [query] is the raw user input; the implementation normalises it via
  /// [TextUtils.fts5PrefixQuery] before running the SQL.
  /// Returns an empty list when [query] is blank after normalisation.
  /// [coreOnly] restricts results to Core 3 000 lemmas when true.
  /// [limit] caps the number of distinct headwords returned.
  Future<List<Headword>> searchHeadwords({
    required String query,
    required bool coreOnly,
    required int limit,
  });

  /// Returns a core headword determined deterministically by [seed].
  ///
  /// Uses [seed] modulo the total distinct core headword count as an offset
  /// into the A-Z sorted core list.  The same seed always returns the same
  /// word (deterministic), making it suitable for a "Word of the Day" feature
  /// where the seed is derived from the calendar date.
  ///
  /// Returns null when the pack has no core headwords.
  Future<Headword?> randomCoreHeadword(int seed);

  /// Returns the number of core headwords whose lowercased text appears in [texts].
  ///
  /// Used by [exploreStatsProvider] to count how many of the user's history
  /// entries correspond to core headwords, giving the "N explored" progress
  /// figure.  Returns 0 when [texts] is empty.
  Future<int> countCoreInSet(List<String> texts);

  /// Returns up to [limit] headwords whose [freq_rank] falls within the band
  /// for [level] (1 = ranks 1–500, 2 = 501–1000, … 6 = 2501–3000).
  ///
  /// Used by the Explore screen's "Most Common" shelf to populate level chips
  /// and their preview rows.  Returns an empty list when [level] is out of
  /// range or no matching rows exist.
  Future<List<Headword>> headwordsForLevel(int level, {required int limit});

  /// Returns form-index hits for [query] using a case-insensitive exact match.
  ///
  /// Searches the optional form_index table for inflected surface forms (e.g.
  /// "ran" → "run") so the Browse screen can show "form of" entries when the
  /// user's input matches a known inflection rather than a headword directly.
  ///
  /// Returns an empty list when [query] is blank or when the pack does not
  /// contain a form_index table (graceful fallback for older packs).
  /// [limit] caps the number of results returned.
  Future<List<FormResult>> searchForms({
    required String query,
    required int limit,
  });

  /// Returns the kana reading for [headwordText], or null if not set.
  ///
  /// Used to show kana/romaji subtitles on flashcards and practice screens
  /// for Japanese entries whose headword is stored in kanji form.  Returns
  /// null for non-Japanese packs where the reading column is always NULL.
  Future<String?> readingForText(String headwordText);

  /// Returns the pack-stored Latin romanization for [headwordText], or null.
  ///
  /// The [romaji] column holds the pipeline-computed Latin form for all
  /// non-Latin-script languages (Russian, Korean, Chinese, Vietnamese, Japanese,
  /// Arabic).  Used by [headwordRomanizationProvider] to show a Latin hint
  /// below the translate screen output.  Returns null when no lemma row for
  /// [headwordText] carries a non-empty [romaji] value.
  Future<String?> romanizationForText(String headwordText);
}
