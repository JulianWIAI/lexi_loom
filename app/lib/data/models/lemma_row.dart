/// Model representing a single row from the lemma table in a pack database.
///
/// Each row is a dictionary headword entry for one specific part of speech
/// and etymology group. Multiple rows may share the same [text] (e.g. the
/// noun "bank" and the verb "bank" are stored as separate rows).
///
/// Architecture position: data/models layer — returned by [WordDetailRepository]
/// and consumed by [PosSection] and word detail UI widgets.
library;

import 'package:flutter/foundation.dart';

/// Immutable representation of one row from the lemma table.
///
/// Nullable fields are null when the value is not available for this language
/// or part of speech (e.g. [reading] is only set for Japanese).
@immutable
class LemmaRow {
  /// Creates a lemma row from all lemma-table column values.
  const LemmaRow({
    required this.id,
    required this.text,
    required this.textSort,
    required this.textUnaccented,
    this.reading,
    this.romaji,
    this.ipa,
    required this.pos,
    this.gender,
    this.article,
    this.freqRank,
    required this.isCore,
  });

  /// Primary key of this row in the pack database.
  final int id;

  /// Display form of the headword (e.g. 'Bank', 'essen').
  final String text;

  /// Collation key for A-Z ordering (e.g. 'bank', 'essen').
  final String textSort;

  /// Lowercased, diacritic-stripped form used for FTS5 search.
  final String textUnaccented;

  /// Kana reading for Japanese headwords; null for all other languages.
  final String? reading;

  /// Romanised form for Japanese headwords; null for all other languages.
  final String? romaji;

  /// International Phonetic Alphabet transcription; null when not available.
  final String? ipa;

  /// Part of speech (e.g. 'noun', 'verb', 'adj').
  final String pos;

  /// Grammatical gender ('m', 'f', 'n', 'c') or null when not applicable.
  final String? gender;

  /// Definite article for this word (e.g. 'der', 'die', 'das', 'el', 'la').
  final String? article;

  /// Frequency rank in this language (1 = most frequent); null if unknown.
  final int? freqRank;

  /// True when this row belongs to the Core 3 000 headwords.
  final bool isCore;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LemmaRow && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'LemmaRow(id: $id, text: $text, pos: $pos)';
}
