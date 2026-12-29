/// Model representing a translation of a concept in one target language.
///
/// Built by [WordDetailRepository] when fetching the target-pack rows linked
/// to a given concept ID. Each Translation is one lemma row from the target
/// pack that shares a concept with the dictionary-language lemma.
///
/// Architecture position: data/models layer — stored inside [SenseGroup] and
/// displayed by [LanguageCard].
library;

import 'package:flutter/foundation.dart';

/// Immutable representation of a translated word in one target language.
@immutable
class Translation {
  /// Creates a translation record.
  ///
  /// [langCode] is the BCP-47 code of the target language (e.g. 'de').
  /// [lemmaText] is the display form (e.g. 'Bank').
  /// [lemmaId] is the primary key of the target lemma row; used by
  /// [SenseMerger] to deduplicate entries that appear under multiple concepts.
  /// [freqRank] is the target lemma's frequency rank; used to sort deduplicated
  /// entries (lower rank = more frequent = shown first).
  /// [article], [gender], [ipa], [reading], and [romaji] are null when absent.
  const Translation({
    required this.langCode,
    required this.lemmaText,
    this.lemmaId,
    this.freqRank,
    this.article,
    this.gender,
    this.ipa,
    this.reading,
    this.romaji,
  });

  /// BCP-47 code of the language this translation belongs to (e.g. 'de').
  final String langCode;

  /// Display form of the translated word (e.g. 'Bank', 'banco').
  final String lemmaText;

  /// Primary key of the target lemma row; null when built from fixture data
  /// that pre-dates the field.  Used for deduplication — not for display.
  final int? lemmaId;

  /// Frequency rank of the target lemma (1 = most frequent); null when absent.
  /// Lower value = higher frequency = preferred when multiple entries remain
  /// after deduplication by [lemmaId].
  final int? freqRank;

  /// Definite article in the target language (e.g. 'die', 'la'); null if none.
  final String? article;

  /// Grammatical gender ('m', 'f', 'n', 'c'); null when not applicable.
  final String? gender;

  /// IPA transcription in the target language; null when unavailable.
  final String? ipa;

  /// Kana reading for Japanese; null for all other languages.
  final String? reading;

  /// Latin romanization or transliteration from the pack's [romaji] column.
  ///
  /// Non-null for Russian, Korean, Chinese, Vietnamese, Japanese, and Arabic
  /// entries where the pipeline stores a Latin lookup form.  Null for Latin-
  /// script languages (de, es, fr, …) where no romanization is needed.
  final String? romaji;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Translation &&
          runtimeType == other.runtimeType &&
          langCode == other.langCode &&
          lemmaText == other.lemmaText;

  @override
  int get hashCode => Object.hash(langCode, lemmaText);

  @override
  String toString() => 'Translation($langCode: $lemmaText)';
}
