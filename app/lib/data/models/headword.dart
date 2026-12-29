/// Model representing a dictionary headword as shown in the Browse list.
///
/// A headword groups all lemma rows that share the same lowercased text
/// (e.g. the noun and verb "bank" are one headword). The [text] field
/// comes from the row with the lowest [freqRank] among those rows.
///
/// Architecture position: data/models layer — returned by [LemmaRepository]
/// and consumed by Browse UI widgets.
library;

import 'package:flutter/foundation.dart';

/// Immutable representation of one entry in the A-Z browse list.
///
/// Distinct from [LemmaRow]: a headword merges multiple POS rows that share
/// the same lowercased text so that the browse list shows each word once.
@immutable
class Headword {
  /// Creates a headword.
  ///
  /// [text] is the canonical display form (from the row with the lowest
  /// [freqRank]).  [textSort] is the collation key used for keyset paging.
  /// [isCore] is true when the headword belongs to the Core 3 000 list.
  /// [posList] is the deduplicated, sorted list of parts of speech for this
  /// headword (e.g. ['noun', 'verb']).
  /// [freqRank] is the corpus frequency rank (1 = most frequent); null when
  /// not available.
  /// [reading] is the Japanese kana reading when available. [romaji] is the
  /// Latin reading or romanization stored in the pack.
  const Headword({
    required this.text,
    required this.textSort,
    required this.isCore,
    required this.posList,
    this.freqRank,
    this.reading,
    this.romaji,
  });

  /// The canonical display form of the word (e.g. 'bank').
  final String text;

  /// Collation key used for keyset paging on the [idx_lemma_sort] index.
  final String textSort;

  /// True when this headword is in the Core 3 000 word list.
  final bool isCore;

  /// Deduplicated, sorted list of parts of speech for this headword.
  ///
  /// E.g. ['noun', 'verb'] when the same text has both a noun and a verb row.
  /// Single-POS headwords have a list of length 1.
  final List<String> posList;

  /// Corpus frequency rank of this headword (1 = most frequent).
  ///
  /// Null when the pack does not provide frequency data.  Used by the Browse
  /// screen to render frequency dot indicators (§ D2 richer A-Z rows).
  final int? freqRank;

  /// Kana reading for Japanese headwords; null when unavailable.
  final String? reading;

  /// Latin reading or romanization from the pack; null when unavailable.
  final String? romaji;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Headword &&
          runtimeType == other.runtimeType &&
          text == other.text &&
          textSort == other.textSort &&
          isCore == other.isCore &&
          freqRank == other.freqRank &&
          romaji == other.romaji &&
          _listEquals(posList, other.posList);

  @override
  int get hashCode => Object.hash(
    text,
    textSort,
    isCore,
    freqRank,
    romaji,
    Object.hashAll(posList),
  );

  @override
  String toString() => 'Headword(text: $text, pos: $posList, isCore: $isCore)';

  // Helper: compares two lists for equality without importing collection package.
  static bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
