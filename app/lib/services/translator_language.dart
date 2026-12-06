/// Curated translator languages and their ML Kit mappings.
///
/// Architecture position: services layer — shared by the translation service,
/// language identification service, and Translate language picker.
library;

import 'package:google_mlkit_translation/google_mlkit_translation.dart';

/// One language supported by the on-device translator.
class TranslatorLanguage {
  /// Creates a translator language with its app code, display name, and ML Kit value.
  const TranslatorLanguage({
    required this.code,
    required this.name,
    required this.mlKitLanguage,
  });

  /// BCP-47 base code used by the app and data packs.
  final String code;

  /// Human-readable name shown in the translator picker.
  final String name;

  /// ML Kit language used for translation and model management.
  final TranslateLanguage mlKitLanguage;

  /// Curated language catalog supported by Google ML Kit translation.
  static const List<TranslatorLanguage> catalog = [
    TranslatorLanguage(
      code: 'en',
      name: 'English',
      mlKitLanguage: TranslateLanguage.english,
    ),
    TranslatorLanguage(
      code: 'de',
      name: 'Deutsch',
      mlKitLanguage: TranslateLanguage.german,
    ),
    TranslatorLanguage(
      code: 'fr',
      name: 'Français',
      mlKitLanguage: TranslateLanguage.french,
    ),
    TranslatorLanguage(
      code: 'es',
      name: 'Español',
      mlKitLanguage: TranslateLanguage.spanish,
    ),
    TranslatorLanguage(
      code: 'nl',
      name: 'Nederlands',
      mlKitLanguage: TranslateLanguage.dutch,
    ),
    TranslatorLanguage(
      code: 'it',
      name: 'Italiano',
      mlKitLanguage: TranslateLanguage.italian,
    ),
    TranslatorLanguage(
      code: 'ja',
      name: '日本語',
      mlKitLanguage: TranslateLanguage.japanese,
    ),
    TranslatorLanguage(
      code: 'pt',
      name: 'Português',
      mlKitLanguage: TranslateLanguage.portuguese,
    ),
    TranslatorLanguage(
      code: 'ru',
      name: 'Русский',
      mlKitLanguage: TranslateLanguage.russian,
    ),
    TranslatorLanguage(
      code: 'zh',
      name: '中文',
      mlKitLanguage: TranslateLanguage.chinese,
    ),
    TranslatorLanguage(
      code: 'ko',
      name: '한국어',
      mlKitLanguage: TranslateLanguage.korean,
    ),
    TranslatorLanguage(
      code: 'ar',
      name: 'العربية',
      mlKitLanguage: TranslateLanguage.arabic,
    ),
    TranslatorLanguage(
      code: 'hi',
      name: 'हिन्दी',
      mlKitLanguage: TranslateLanguage.hindi,
    ),
    TranslatorLanguage(
      code: 'tr',
      name: 'Türkçe',
      mlKitLanguage: TranslateLanguage.turkish,
    ),
    TranslatorLanguage(
      code: 'pl',
      name: 'Polski',
      mlKitLanguage: TranslateLanguage.polish,
    ),
    TranslatorLanguage(
      code: 'sv',
      name: 'Svenska',
      mlKitLanguage: TranslateLanguage.swedish,
    ),
    TranslatorLanguage(
      code: 'da',
      name: 'Dansk',
      mlKitLanguage: TranslateLanguage.danish,
    ),
    TranslatorLanguage(
      code: 'no',
      name: 'Norsk',
      mlKitLanguage: TranslateLanguage.norwegian,
    ),
    TranslatorLanguage(
      code: 'fi',
      name: 'Suomi',
      mlKitLanguage: TranslateLanguage.finnish,
    ),
    TranslatorLanguage(
      code: 'cs',
      name: 'Čeština',
      mlKitLanguage: TranslateLanguage.czech,
    ),
    TranslatorLanguage(
      code: 'el',
      name: 'Ελληνικά',
      mlKitLanguage: TranslateLanguage.greek,
    ),
    TranslatorLanguage(
      code: 'he',
      name: 'עברית',
      mlKitLanguage: TranslateLanguage.hebrew,
    ),
    TranslatorLanguage(
      code: 'id',
      name: 'Bahasa Indonesia',
      mlKitLanguage: TranslateLanguage.indonesian,
    ),
    TranslatorLanguage(
      code: 'th',
      name: 'ไทย',
      mlKitLanguage: TranslateLanguage.thai,
    ),
    TranslatorLanguage(
      code: 'vi',
      name: 'Tiếng Việt',
      mlKitLanguage: TranslateLanguage.vietnamese,
    ),
    TranslatorLanguage(
      code: 'uk',
      name: 'Українська',
      mlKitLanguage: TranslateLanguage.ukrainian,
    ),
    TranslatorLanguage(
      code: 'ro',
      name: 'Română',
      mlKitLanguage: TranslateLanguage.romanian,
    ),
    TranslatorLanguage(
      code: 'hu',
      name: 'Magyar',
      mlKitLanguage: TranslateLanguage.hungarian,
    ),
    TranslatorLanguage(
      code: 'ca',
      name: 'Català',
      mlKitLanguage: TranslateLanguage.catalan,
    ),
    TranslatorLanguage(
      code: 'bg',
      name: 'Български',
      mlKitLanguage: TranslateLanguage.bulgarian,
    ),
  ];
}
