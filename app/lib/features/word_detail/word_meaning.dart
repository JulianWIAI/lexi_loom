/// Pure helper that decides which meaning texts a card or row should show.
///
/// A word can carry a short translation (English headwords such as "hand") and
/// a longer definition ("body part at the end of the arm").  Either may be
/// missing, so this helper applies the Word / Definition vs Word + Definition
/// display option with safe fallbacks.
///
/// Architecture position: features/word_detail layer — no Flutter imports.
library;

import '../../core/constants.dart';

/// The meaning texts to render for one word.
class WordMeaning {
  /// Creates a meaning with a [primary] line and an optional [secondary] line.
  const WordMeaning({this.primary, this.secondary});

  /// Main meaning line; null when the word has neither translation nor definition.
  final String? primary;

  /// Extra line (the definition) shown only in the pairing mode.
  final String? secondary;
}

/// Resolves [translation] and [definition] for the given display [mode].
///
/// - [kWordDisplayPair]: translation as primary and definition as secondary.
///   The definition is dropped when it only repeats the translation.
/// - [kWordDisplayFocused]: a single line, the translation, falling back to
///   the definition when no translation exists.
///
/// When only one of the two fields is available it is always the primary line.
WordMeaning resolveWordMeaning({
  required String? translation,
  required String? definition,
  required String mode,
}) {
  final String? t = _clean(translation);
  final String? d = _clean(definition);
  if (t == null || d == null) return WordMeaning(primary: t ?? d);
  if (mode != kWordDisplayPair) return WordMeaning(primary: t);
  // Equal texts (legacy entries that stored the definition as gloss) would
  // otherwise render twice.
  if (t.toLowerCase() == d.toLowerCase()) return WordMeaning(primary: t);
  return WordMeaning(primary: t, secondary: d);
}

/// Returns [value] trimmed, or null when it is null or blank.
String? _clean(String? value) {
  final String? trimmed = value?.trim();
  return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
}
