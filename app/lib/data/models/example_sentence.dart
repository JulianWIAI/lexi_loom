/// Model representing an example sentence and its translations.
///
/// Example sentences come from Tatoeba and are stored in the example table of
/// a pack database. [example_translation] rows supply translations of the same
/// sentence in other languages. Each [LanguageCard] shows the translation in
/// that card's language when available.
///
/// Architecture position: data/models layer — stored inside [SenseGroup] and
/// displayed by [ExampleTile].
library;

import 'package:flutter/foundation.dart';

/// Immutable representation of one example sentence row.
@immutable
class ExampleSentence {
  /// Creates an example sentence record.
  ///
  /// [text] is the sentence in the dictionary language.
  /// [translationsByLang] maps BCP-47 language codes to their translations of
  /// this sentence (from the example_translation table). Empty when no
  /// translations are available.
  /// [sourceId] is the Tatoeba sentence ID for attribution; null for other
  /// sources.
  const ExampleSentence({
    required this.text,
    this.translationsByLang = const {},
    this.sourceId,
  });

  /// The example sentence in the dictionary language (e.g. 'She went to the bank.').
  final String text;

  /// Translations of this sentence keyed by BCP-47 language code.
  ///
  /// Populated from the pack's [example_translation] table. Each [LanguageCard]
  /// shows [translationsByLang][langCode] when present.
  final Map<String, String> translationsByLang;

  /// Tatoeba sentence ID kept for CC BY attribution; null for non-Tatoeba rows.
  final String? sourceId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExampleSentence &&
          runtimeType == other.runtimeType &&
          text == other.text;

  @override
  int get hashCode => text.hashCode;

  @override
  String toString() =>
      'ExampleSentence(${text.length > 30 ? text.substring(0, 30) : text}…)';
}
