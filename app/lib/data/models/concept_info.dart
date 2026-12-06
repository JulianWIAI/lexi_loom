/// Model representing a row from the concept table in base.db.
///
/// A concept is a language-independent sense — the shared semantic unit that
/// links translations across packs. For example, concept 1 ('bank.noun.finance')
/// links the English "bank" (finance sense) to the German "Bank" (die Bank) and
/// the Spanish "banco".
///
/// Architecture position: data/models layer — used by [SenseMerger] and
/// [WordDetailRepository] to build [SenseGroup]s.
library;

import 'package:flutter/foundation.dart';

/// Immutable representation of one row from the base.db concept table.
@immutable
class ConceptInfo {
  /// Creates a concept info record.
  ///
  /// [id] is the integer primary key shared across all packs.
  /// [stableKey] is a human-readable slug that must remain stable across
  /// pipeline rebuilds (e.g. 'bank.noun.finance').
  /// [glossEn] is the short English definition; may be null for older data.
  /// [pos] is the part of speech; may be null.
  const ConceptInfo({
    required this.id,
    required this.stableKey,
    this.glossEn,
    this.pos,
  });

  /// Integer primary key — the shared concept ID used in lemma_concept tables.
  final int id;

  /// Stable slug identifying this concept across pipeline rebuilds.
  final String stableKey;

  /// Short English gloss (e.g. 'financial institution'); null when unavailable.
  final String? glossEn;

  /// Part of speech ('noun', 'verb', 'adj', …); null when unset.
  final String? pos;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ConceptInfo &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'ConceptInfo(id: $id, key: $stableKey)';
}
