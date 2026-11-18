/// Model representing an example sentence and its optional translation.
///
/// Example sentences come from Tatoeba and are stored in the example table of
/// a pack database. If an example_translation row exists for the dictionary
/// language, [translationText] is set so the word detail screen can show both
/// the source-language sentence and its translation.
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
  /// [text] is the sentence in the source (dictionary) language.
  /// [translationText] is the translation into the UI/dict language; null if
  /// no translation row exists.
  /// [sourceId] is the Tatoeba sentence ID for attribution; null for other
  /// sources.
  const ExampleSentence({
    required this.text,
    this.translationText,
    this.sourceId,
  });

  /// The example sentence in the dictionary language (e.g. 'She went to the bank.').
  final String text;

  /// Translation of the example into the display language; null when absent.
  final String? translationText;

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
