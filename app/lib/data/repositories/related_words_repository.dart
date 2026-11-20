/// Abstract interface for the related-words repository.
///
/// Finds headwords in the same pack that share a category with the current
/// word. Requires the base.db for category lookups and a pack database for
/// lemma queries — both are injected by the concrete implementation.
///
/// Architecture position: data/repositories layer — consumed by
/// [relatedWordsRepositoryProvider] and [relatedWordsProvider].
library;

import '../models/related_word_item.dart';

/// Repository for fetching related headwords from a dictionary pack.
abstract class RelatedWordsRepository {
  /// Returns headwords in the same category as the given [lemmaIds].
  ///
  /// [lemmaIds]: primary keys of the lemma rows for the current headword.
  ///   Multiple IDs cover polysemous words (e.g. noun + verb "bank").
  /// [headword]: the current word's display text; excluded from results.
  /// [coreOnly]: when true only Core 3 000 lemmas are returned.
  /// [limit]: maximum number of results (default 8, per CLAUDE.md §10b).
  ///
  /// Returns an empty list when there are no category links or when the
  /// base.db has no concept_category rows for the word's concepts.
  Future<List<RelatedWordItem>> fetchRelatedByCategory({
    required List<int> lemmaIds,
    required String headword,
    required bool coreOnly,
    int limit,
  });
}
