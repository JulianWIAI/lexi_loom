/// Pure display helpers for words that have both a native script form and a
/// Latin reading or romanization.
///
/// Used by Browse, word detail, practice cards, vocabulary, and the translate
/// output so every surface applies the same persisted [scriptDisplayProvider]
/// mode without duplicating the switch logic.
///
/// Architecture position: features/word_detail layer — stateless helpers
/// consumed by [LanguageCard], the translate screen, and future surfaces.
library;

import '../../core/constants.dart';

/// Returns the primary display line for a word given [displayMode].
///
/// When [displayMode] is [kScriptDisplayLatin] and [latinText] is available,
/// the Latin form is shown as the primary line. In all other modes the native
/// script is the primary line and the Latin text (if any) moves to the subtitle.
///
/// Falls back to [nativeText] when [latinText] is null or empty regardless of
/// mode, so callers never receive an empty string.
String scriptDisplayText({
  required String nativeText,
  required String? latinText,
  required String displayMode,
}) {
  if (displayMode == kScriptDisplayLatin &&
      latinText != null &&
      latinText.isNotEmpty) {
    return latinText;
  }
  return nativeText;
}

/// Returns the subtitle (second line) for Both mode, or null when unavailable.
///
/// Returns null when [displayMode] is not [kScriptDisplayBoth], when
/// [latinText] is absent, or when [latinText] equals [nativeText] (no extra
/// information added by showing it twice).
String? scriptDisplaySubtitle({
  required String nativeText,
  required String? latinText,
  required String displayMode,
}) {
  if (displayMode != kScriptDisplayBoth ||
      latinText == null ||
      latinText.isEmpty ||
      latinText == nativeText) {
    return null;
  }
  return latinText;
}
