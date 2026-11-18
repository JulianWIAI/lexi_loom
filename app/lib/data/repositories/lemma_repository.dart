/// Abstract interface for lemma repository operations.
///
/// Defines the contract for querying lemma rows from a pack database. The
/// concrete implementation [SqliteLemmaRepository] executes SQL against an
/// open sqlite3 [Database]; tests inject an in-memory fixture database.
///
/// Architecture position: data/repositories layer — consumed by
/// [lemmaRepositoryProvider] and the [BrowseScreen] via the provider.
library;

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
}
