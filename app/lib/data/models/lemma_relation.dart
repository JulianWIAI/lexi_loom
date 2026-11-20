/// Immutable model for one row from the lemma_relation table (schema v3).
///
/// Represents a synonym or antonym link from one headword lemma to another.
/// Used by [LemmaRelationRepository] and shown in the word detail screen
/// (Phase 2 UI; this model and repository are built in Phase 1 schema prep).
///
/// Architecture position: data/models layer.
library;

import 'package:flutter/foundation.dart' show immutable;

/// One synonym / antonym relation for a headword lemma.
@immutable
class LemmaRelation {
  /// Creates a lemma relation.
  const LemmaRelation({
    required this.lemmaId,
    required this.relation,
    required this.relatedText,
    this.relatedLemmaId,
    this.senseHint,
  });

  /// Primary key of the headword lemma this relation belongs to.
  final int lemmaId;

  /// Relation type: 'syn' (synonym) or 'ant' (antonym).
  final String relation;

  /// Display text of the related word (e.g. "sprint" for "run → sprint").
  final String relatedText;

  /// Primary key of the related lemma row, or null when the pipeline could not
  /// link to a specific row (the text is still present for display).
  final int? relatedLemmaId;

  /// Optional sense qualifier (e.g. "financial sense") to disambiguate
  /// polysemous words. Null when no hint is stored.
  final String? senseHint;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LemmaRelation &&
          lemmaId == other.lemmaId &&
          relation == other.relation &&
          relatedText == other.relatedText &&
          relatedLemmaId == other.relatedLemmaId &&
          senseHint == other.senseHint;

  @override
  int get hashCode =>
      Object.hash(lemmaId, relation, relatedText, relatedLemmaId, senseHint);
}
