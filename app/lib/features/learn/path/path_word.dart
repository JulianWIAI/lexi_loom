/// One headword entry that belongs to the structured learning path.
///
/// Carries just enough data to render the learn card, build the quiz and add
/// the word to vocabulary on lesson completion.  Created by
/// [SqlitePathRepository] from a cross-database query and consumed by
/// [PathGenerator] and the lesson screens.
///
/// Architecture position: features/learn/path layer — pure data, no Flutter.
library;

import 'package:flutter/foundation.dart' show immutable;

/// A single vocabulary word in the learning path.
@immutable
class PathWord {
  /// Creates a path word.
  const PathWord({
    required this.lemmaId,
    required this.text,
    required this.pos,
    required this.freqRank,
    this.englishGloss,
    this.categoryKey,
    this.categoryName,
    this.reading,
  });

  /// ID of the lemma row in the pack database.
  final int lemmaId;

  /// Display form of the headword (e.g. 'Hand', 'gehen').
  final String text;

  /// Part-of-speech tag from the pack (e.g. 'noun', 'verb', 'prep').
  final String pos;

  /// Frequency rank in the pack (lower = more frequent).
  ///
  /// Used to assign words to levels (bands of [kPathLevelBandSize]) and to
  /// order words within a lesson.
  final int freqRank;

  /// English sense gloss from base.db (e.g. 'body part at end of the arm').
  ///
  /// Null when the lemma has no concept link or the concept has no gloss.
  final String? englishGloss;

  /// Stable category key from base.db (e.g. 'body', 'food').
  ///
  /// Null for grammar words placed in the Basics unit and for uncategorised
  /// words placed in the Everyday unit.
  final String? categoryKey;

  /// Localised category display name (e.g. 'Body', 'Food & Drink').
  ///
  /// Null when [categoryKey] is null.
  final String? categoryName;

  /// Kana reading of the headword; non-null only for Japanese packs.
  ///
  /// Used to show kana/romaji subtitles on lesson learn cards when
  /// [text] contains kanji.
  final String? reading;

  @override
  String toString() =>
      'PathWord($text, rank=$freqRank, pos=$pos, cat=$categoryKey)';
}
