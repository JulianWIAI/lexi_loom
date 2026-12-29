/// Pure display helpers for words with a native form and a Latin reading.
///
/// Shared by Browse, word detail, practice cards, vocabulary, and translation
/// output so every surface applies the same persisted display mode.
library;

import '../../core/constants.dart';

/// Returns the primary line for a word using [displayMode].
///
/// Latin-only mode falls back to [nativeText] when a pack has no reading.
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

/// Returns the Latin subtitle for Both mode, or null when it is unavailable.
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
