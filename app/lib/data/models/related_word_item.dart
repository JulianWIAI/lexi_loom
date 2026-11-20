/// Model representing one related headword in the "Related words" section.
///
/// A [RelatedWordItem] is produced by [RelatedWordsRepository] when querying
/// words that share a category or concept with the current headword. It carries
/// only the display text and part of speech — no paging keys or freq rank,
/// since related words are shown as a small bounded list, not a lazy feed.
///
/// Architecture position: data/models layer — returned by
/// [RelatedWordsRepository] and consumed by [RelatedWordsSection].
library;

import 'package:flutter/foundation.dart';

/// Immutable representation of one related headword entry.
@immutable
class RelatedWordItem {
  /// Creates a related-word item.
  ///
  /// [text] is the headword display form (e.g. 'money').
  /// [pos] is the part of speech ('noun', 'verb', etc.); may be null when the
  /// word has multiple POS rows and no single POS dominates.
  const RelatedWordItem({required this.text, this.pos});

  /// Display form of the related headword.
  final String text;

  /// Part of speech label, or null when multiple POS rows exist.
  final String? pos;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RelatedWordItem &&
          runtimeType == other.runtimeType &&
          text == other.text &&
          pos == other.pos;

  @override
  int get hashCode => Object.hash(text, pos);

  @override
  String toString() => 'RelatedWordItem(text: $text, pos: $pos)';
}
