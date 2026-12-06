/// Model for one entry in the in-memory translation history.
///
/// [TranslationEntry] is a plain immutable data class used by
/// [TranslationHistoryNotifier] to record completed translations.
/// It has no database backing — the history lives only in memory for the
/// current session.
///
/// Architecture position: data/models layer — imported by
/// features/translate only.
library;

import 'package:flutter/foundation.dart' show immutable;

/// One completed translation stored in [TranslationHistoryNotifier].
///
/// [sourceText] and [translatedText] are the raw strings before and after
/// translation. [fromLang] and [toLang] are BCP-47 codes (e.g. 'en', 'de').
/// [timestamp] records when the translation was produced.
@immutable
class TranslationEntry {
  /// Creates an immutable translation history entry.
  const TranslationEntry({
    required this.sourceText,
    required this.translatedText,
    required this.fromLang,
    required this.toLang,
    required this.timestamp,
  });

  /// The original text that was submitted for translation.
  final String sourceText;

  /// The translated output returned by the translation service.
  final String translatedText;

  /// BCP-47 source language code (e.g. 'en').
  final String fromLang;

  /// BCP-47 target language code (e.g. 'de').
  final String toLang;

  /// When this translation was produced (used for display ordering).
  final DateTime timestamp;
}
