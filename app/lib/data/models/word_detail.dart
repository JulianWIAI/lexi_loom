/// Model representing the full data needed for the word detail screen.
///
/// [WordDetail] is the top-level result returned by [WordDetailRepository].
/// It contains all POS sections for a headword in one dictionary language,
/// with translations, sense groups and example sentences already assembled.
///
/// Architecture position: data/models layer — returned by [WordDetailRepository]
/// and consumed by [WordDetailScreen] via [wordDetailProvider].
library;

import 'package:flutter/foundation.dart';

import 'pos_section.dart';

/// Immutable container for all data needed to render the word detail screen.
@immutable
class WordDetail {
  /// Creates a word detail record.
  ///
  /// [text] is the headword display form (e.g. 'bank').
  /// [dictLang] is the BCP-47 code of the dictionary language (e.g. 'en').
  /// [posSections] is the ordered list of POS sections (noun first, then verb,
  /// etc.); empty when no lemma rows were found.
  const WordDetail({
    required this.text,
    required this.dictLang,
    required this.posSections,
  });

  /// The headword display form (e.g. 'bank', 'Hand').
  final String text;

  /// BCP-47 code of the dictionary language this detail was fetched from.
  final String dictLang;

  /// Ordered list of POS sections.
  ///
  /// A single-POS word (e.g. a pure noun) has exactly one section.
  /// A polysemous word like "bank" has two sections (noun, verb).
  /// An empty list means no matching lemma was found.
  final List<PosSection> posSections;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WordDetail &&
          runtimeType == other.runtimeType &&
          text == other.text &&
          dictLang == other.dictLang;

  @override
  int get hashCode => Object.hash(text, dictLang);

  @override
  String toString() =>
      'WordDetail(text: $text, lang: $dictLang, sections: ${posSections.length})';
}
