/// Model representing one kana character entry from assets/kana.json.
///
/// Each entry covers one hiragana or katakana character with its Hepburn
/// romaji, accepted romaji variants, type (basic / voiced / semivoiced /
/// combined), gojuon row, a mnemonic memory hint, and a list of characters
/// it is commonly confused with.
///
/// Architecture position: data/models layer — returned by [KanaRepository]
/// and consumed by kana-chart and kana-trainer widgets.
library;

import 'package:flutter/foundation.dart';

/// Immutable representation of one kana character entry.
@immutable
class KanaEntry {
  /// Creates a kana entry.
  const KanaEntry({
    required this.character,
    required this.script,
    required this.romaji,
    required this.romajiVariants,
    required this.type,
    required this.row,
    required this.hint,
    required this.confusedWith,
    required this.reviewStatus,
  });

  /// Builds a [KanaEntry] from a JSON map (one element of the `characters`
  /// array in `assets/kana.json`).
  factory KanaEntry.fromJson(Map<String, dynamic> json) => KanaEntry(
    character: json['character'] as String,
    script: json['script'] as String,
    romaji: json['romaji'] as String,
    romajiVariants: (json['romaji_variants'] as List<dynamic>)
        .cast<String>(),
    type: json['type'] as String,
    row: json['row'] as String,
    hint: json['hint'] as String,
    confusedWith: (json['confused_with'] as List<dynamic>).cast<String>(),
    reviewStatus: json['review_status'] as String,
  );

  /// The kana character, e.g. 'あ', 'ア'.
  final String character;

  /// Either 'hiragana' or 'katakana'.
  final String script;

  /// Primary Hepburn romaji, e.g. 'shi', 'tsu'.
  final String romaji;

  /// Alternative accepted spellings, e.g. ['si'] for 'shi'.
  final List<String> romajiVariants;

  /// One of 'basic', 'voiced', 'semivoiced', or 'combined'.
  final String type;

  /// Gojuon row key, e.g. 'sa', 'ta', 'sha'.
  final String row;

  /// One-sentence mnemonic hint for remembering this character.
  final String hint;

  /// Characters often confused with this one.
  final List<String> confusedWith;

  /// 'generated' until a human review marks it 'reviewed'.
  final String reviewStatus;

  /// All romaji accepted as correct — primary plus variants.
  List<String> get allRomaji => [romaji, ...romajiVariants];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KanaEntry &&
          runtimeType == other.runtimeType &&
          character == other.character &&
          script == other.script;

  @override
  int get hashCode => Object.hash(character, script);

  @override
  String toString() => 'KanaEntry($character, $romaji, $script)';
}
