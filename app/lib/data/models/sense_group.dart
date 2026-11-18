/// Model representing a merged group of semantically similar concepts.
///
/// [SenseMerger] groups concepts from one lemma row by Jaccard similarity of
/// their translation sets. Concepts that are translated similarly across
/// target languages are merged so the word detail screen shows fewer but
/// more meaningful sense chips.
///
/// Architecture position: data/models layer — built by [SenseMerger],
/// stored inside [PosSection], and consumed by [PosSectionWidget].
library;

import 'package:flutter/foundation.dart';

import 'example_sentence.dart';
import 'translation.dart';

/// Immutable group of one or more concepts merged by translation similarity.
///
/// The UI displays one [SenseGroup] per sense chip on the word detail screen.
/// When [isNoTranslation] is true, the chip is the final catch-all group for
/// concepts that have no translation in any selected target language.
@immutable
class SenseGroup {
  /// Creates a sense group.
  ///
  /// [conceptIds] contains the IDs of all concepts merged into this group.
  /// [label] is the display label (up to 3 English glosses joined with ', ',
  /// or 'No direct translation' for no-translation groups).
  /// [translationsByLang] maps each target language code to the list of
  /// [Translation]s for the concepts in this group.
  /// [example] is the best available example sentence, or null if none exists.
  /// [isNoTranslation] marks the final catch-all group for untranslated concepts.
  const SenseGroup({
    required this.conceptIds,
    required this.label,
    required this.translationsByLang,
    this.example,
    this.isNoTranslation = false,
  });

  /// The IDs of all concepts merged into this group.
  final Set<int> conceptIds;

  /// Display label shown in the sense-chip bar (e.g. 'financial institution, bank').
  ///
  /// For no-translation groups this is 'No direct translation'.
  final String label;

  /// Translations keyed by target language code (e.g. {'de': [...], 'es': [...]}).
  ///
  /// A language may be absent if it has no matching lemma rows for this group.
  final Map<String, List<Translation>> translationsByLang;

  /// Best available example sentence for this sense; null when none exists.
  final ExampleSentence? example;

  /// True when this group contains only concepts with no translation in any
  /// selected target language.  The word detail card shows "No direct
  /// translation found" for this group (CLAUDE.md §6 rule 10).
  final bool isNoTranslation;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SenseGroup &&
          runtimeType == other.runtimeType &&
          label == other.label &&
          isNoTranslation == other.isNoTranslation;

  @override
  int get hashCode => Object.hash(label, isNoTranslation);

  @override
  String toString() =>
      'SenseGroup(label: $label, isNoTranslation: $isNoTranslation)';
}
