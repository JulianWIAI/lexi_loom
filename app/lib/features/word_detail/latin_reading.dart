/// Shared lookup of a Latin reading for free text in any language.
///
/// Combines the pack-provided romanization (exact headwords), the Japanese
/// kana-to-romaji conversion, and the runtime Russian transliteration fallback.
///
/// Architecture position: features/word_detail layer — used by history,
/// translator and example widgets so they all resolve readings identically.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/cyrillic_to_latin.dart';
import '../../core/kana_to_romaji.dart';
import '../../data/headword_romanization_provider.dart';
import '../../data/lemma_repository_provider.dart';

/// Watches the providers needed to resolve a Latin reading of [text].
///
/// Returns null while loading or when no reading exists for [langCode].
String? watchLatinReading(WidgetRef ref, String text, String langCode) {
  final String? romanization = ref
      .watch(headwordRomanizationProvider((text: text, langCode: langCode)))
      .asData
      ?.value;
  if (romanization != null && romanization.isNotEmpty) return romanization;
  if (langCode == 'ja') {
    final String? reading = ref
        .watch(headwordReadingProvider((text: text, langCode: langCode)))
        .asData
        ?.value;
    return reading == null || reading.isEmpty ? null : kanaToRomaji(reading);
  }
  // Sentences and phrases have no pack row; romanize them at runtime.
  return fallbackLatinReading(text, langCode);
}
