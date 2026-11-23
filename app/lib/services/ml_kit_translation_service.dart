/// ML Kit on-device translation implementation of [TranslationService].
///
/// Uses the [google_mlkit_translation] package (Android only). Each language's
/// model must be downloaded once (~30 MB). After that, translation is fully
/// offline. Models are managed via [OnDeviceTranslatorModelManager].
///
/// Architecture position: services layer — only constructed on Android,
/// gated by [translationServiceProvider] in translation_service_provider.dart.
library;

import 'package:google_mlkit_translation/google_mlkit_translation.dart';

import 'translation_service.dart';

/// Translation service backed by ML Kit's on-device translation API.
///
/// Maps our BCP-47 language codes to [TranslateLanguage] enum values.
/// Creates one [OnDeviceTranslator] per [translate] call and closes it
/// immediately after to avoid holding native resources.
class MlKitTranslationService implements TranslationService {
  /// Creates the service with an optional model-download override for tests.
  ///
  /// Production callers should omit [downloadModel] to use ML Kit directly.
  MlKitTranslationService({
    Future<bool> Function(String modelCode, {required bool isWifiRequired})?
    downloadModel,
  }) : _downloadModel = downloadModel ?? _downloadMlKitModel;

  final Future<bool> Function(
    String modelCode, {
    required bool isWifiRequired,
  })
  _downloadModel;

  /// Maps Lexi Loom's BCP-47 codes to [TranslateLanguage] enum values.
  ///
  /// All seven app languages are included. Desktop-only builds never
  /// construct this class (see [translationServiceProvider]).
  static const Map<String, TranslateLanguage> _langMap = {
    'en': TranslateLanguage.english,
    'de': TranslateLanguage.german,
    'fr': TranslateLanguage.french,
    'es': TranslateLanguage.spanish,
    'nl': TranslateLanguage.dutch,
    'it': TranslateLanguage.italian,
    'ja': TranslateLanguage.japanese,
  };

  @override
  List<String> get supportedLanguages => _langMap.keys.toList();

  /// Translates [text] from [from] to [to] using an on-device ML Kit model.
  ///
  /// Creates a fresh [OnDeviceTranslator] for the language pair, runs the
  /// translation, then closes the translator to release native resources.
  /// Throws [UnsupportedError] when [from] or [to] are not in [_langMap].
  /// Throws [StateError] when the model for [to] (or [from]) is not installed.
  @override
  Future<String> translate(String text, String from, String to) async {
    final TranslateLanguage? fromLang = _langMap[from];
    final TranslateLanguage? toLang = _langMap[to];

    if (fromLang == null) {
      throw UnsupportedError(
        'Translation source language not supported: $from',
      );
    }
    if (toLang == null) {
      throw UnsupportedError('Translation target language not supported: $to');
    }

    // Create a translator for this specific language pair.
    // OnDeviceTranslator must be closed after use to avoid native resource leaks.
    final OnDeviceTranslator translator = OnDeviceTranslator(
      sourceLanguage: fromLang,
      targetLanguage: toLang,
    );

    try {
      return await translator.translateText(text);
    } finally {
      // Always close the translator, even if translation throws.
      translator.close();
    }
  }

  /// Downloads the ML Kit model for [langCode] if not already installed.
  ///
  /// Downloads through [OnDeviceTranslatorModelManager] and requires an
  /// internet connection once.
  /// Wi-Fi is required unless [allowCellularDownload] is true.
  /// Throws [UnsupportedError] when [langCode] is not in [_langMap].
  @override
  Future<void> ensureModel(
    String langCode, {
    bool allowCellularDownload = false,
  }) async {
    final TranslateLanguage? lang = _langMap[langCode];
    if (lang == null) {
      throw UnsupportedError('Language not supported: $langCode');
    }
    await _downloadModel(
      lang.bcpCode,
      isWifiRequired: !allowCellularDownload,
    );
  }

  static Future<bool> _downloadMlKitModel(
    String modelCode, {
    required bool isWifiRequired,
  }) => OnDeviceTranslatorModelManager().downloadModel(
    modelCode,
    isWifiRequired: isWifiRequired,
  );

  /// Returns true when the ML Kit model for [langCode] is already downloaded.
  ///
  /// Throws [UnsupportedError] when [langCode] is not in [_langMap].
  @override
  Future<bool> isModelInstalled(String langCode) async {
    final TranslateLanguage? lang = _langMap[langCode];
    if (lang == null) {
      throw UnsupportedError('Language not supported: $langCode');
    }
    return OnDeviceTranslatorModelManager().isModelDownloaded(lang.bcpCode);
  }

  /// Removes the ML Kit model for [langCode] to free storage.
  ///
  /// No-op when the model is not installed.
  /// Throws [UnsupportedError] when [langCode] is not in [_langMap].
  @override
  Future<void> removeModel(String langCode) async {
    final TranslateLanguage? lang = _langMap[langCode];
    if (lang == null) {
      throw UnsupportedError('Language not supported: $langCode');
    }
    await OnDeviceTranslatorModelManager().deleteModel(lang.bcpCode);
  }
}
