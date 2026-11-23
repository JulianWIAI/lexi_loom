/// Display labels for vocabulary lists in navigation and practice selectors.
///
/// Architecture position: features/vocab layer — formats source-to-target
/// translation lists while preserving the names of ordinary user lists.
library;

import '../../data/user_database.dart';
import '../../services/translator_language.dart';

/// Returns a disambiguated label for [list].
///
/// Translation lists show both languages; ordinary lists keep their saved name.
String vocabListDisplayName(VocabList list) {
  final String? sourceCode = list.sourceLanguage;
  if (sourceCode == null || sourceCode.isEmpty) return list.name;

  final String sourceName = _languageName(sourceCode);
  final String targetName = _languageName(list.language);
  if (list.name.startsWith('→')) return '$sourceName → $targetName';
  return '${list.name} · $sourceName → $targetName';
}

/// Looks up the catalog name, falling back to an uppercase language code.
String _languageName(String code) {
  for (final TranslatorLanguage language in TranslatorLanguage.catalog) {
    if (language.code == code) return language.name;
  }
  return code.toUpperCase();
}
