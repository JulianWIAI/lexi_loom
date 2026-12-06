/// Abstract interface for synonym/antonym lookups.
///
/// [SqliteLemmaRelationRepository] is the production implementation.
/// Tests inject a stub or the real SQLite impl via fixture packs.
///
/// Architecture position: data/repositories layer.
library;

import '../models/lemma_relation.dart';

/// Repository for the lemma_relation table (schema v3).
///
/// Returns all synonym and antonym links stored for a given headword lemma.
/// When the pack is v1/v2 (no lemma_relation table), all methods return
/// empty lists rather than throwing — the app works with older packs.
abstract class LemmaRelationRepository {
  /// Returns all [LemmaRelation] rows whose [LemmaRelation.lemmaId] equals
  /// [lemmaId], ordered by relation type then by relatedText alphabetically.
  ///
  /// Returns an empty list when there are no relations or when the pack does
  /// not contain the lemma_relation table (schema < v3).
  Future<List<LemmaRelation>> relationsFor(int lemmaId);
}
