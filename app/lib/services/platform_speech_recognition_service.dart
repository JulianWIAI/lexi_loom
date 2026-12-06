/// Platform-engine implementation of [SpeechRecognitionService].
///
/// Uses the speech_to_text package, which delegates to the device's built-in
/// recognizer (Google Assistant / on-device voice on Android). Quality and
/// offline availability depend on what language packs the user has installed in
/// the system Settings → Language & Input → Text-to-speech / Voice Recognition.
///
/// ensureModel, installedModels and removeModel are documented no-ops: the
/// platform engine manages its own offline language packs independently of the
/// app. The user installs them via the system settings.
///
/// Architecture position: services layer — concrete implementation; imported
/// only by [speechRecognitionServiceProvider] and [SpeechSpikeScreen].
library;

import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'speech_recognition_service.dart';

/// [SpeechRecognitionService] backed by the platform recognizer via speech_to_text.
///
/// One instance of [SpeechToText] is kept for the lifetime of this service.
/// The [_ensureInit] method lazily initializes it on first use.
class PlatformSpeechRecognitionService implements SpeechRecognitionService {
  /// BCP-47 locale codes forwarded to the platform recognizer.
  ///
  /// The speech_to_text package expects the full locale tag (e.g. 'en-US'),
  /// not the two-letter code. This map converts the app's short codes.
  static const Map<String, String> _localeMap = {
    'en': 'en-US',
    'de': 'de-DE',
    'fr': 'fr-FR',
    'es': 'es-ES',
    'nl': 'nl-NL',
    'it': 'it-IT',
    'ja': 'ja-JP',
  };

  final SpeechToText _speech = SpeechToText();
  bool _initialized = false;

  /// Lazily initializes the speech_to_text engine.
  ///
  /// Returns true when the platform recognizer is available and ready.
  /// Returns false when the platform does not support speech recognition or
  /// the user has not granted the RECORD_AUDIO permission.
  Future<bool> _ensureInit() async {
    if (_initialized) return true;
    // onError is supplied to suppress uncaught error logs during the spike.
    _initialized = await _speech.initialize(onError: (_) {});
    return _initialized;
  }

  @override
  Future<bool> isLanguageAvailable(String langCode) async {
    final bool ok = await _ensureInit();
    if (!ok) return false;
    final String? locale = _localeMap[langCode];
    if (locale == null) return false;
    // locales() returns all locales the platform recognizer supports.
    // We match by prefix (e.g. 'de-DE' starts with 'de') to handle variants.
    final List<LocaleName> locales = await _speech.locales();
    return locales.any((LocaleName l) => l.localeId.startsWith(langCode));
  }

  @override
  Future<void> startListening(
    String langCode, {
    required void Function(SpeechResult) onPartial,
    required void Function(SpeechResult) onFinal,
    void Function(double level)? onLevel,
  }) async {
    final bool ok = await _ensureInit();
    if (!ok) return;
    // Fall back to English if the requested locale is not in the map.
    final String locale = _localeMap[langCode] ?? 'en-US';
    await _speech.listen(
      // Use SpeechListenOptions to pass the locale — the top-level localeId
      // parameter is deprecated in speech_to_text 7.x.
      listenOptions: SpeechListenOptions(localeId: locale),
      onResult: (SpeechRecognitionResult result) {
        final SpeechResult r = SpeechResult(
          text: result.recognizedWords,
          isFinal: result.finalResult,
          // confidence is only valid when the engine reports it.
          confidence: result.hasConfidenceRating ? result.confidence : null,
        );
        if (result.finalResult) {
          onFinal(r);
        } else {
          onPartial(r);
        }
      },
      onSoundLevelChange: onLevel,
    );
  }

  @override
  Future<void> stopListening() => _speech.stop();

  @override
  Future<void> cancel() => _speech.cancel();

  /// No-op: the platform engine manages its own offline packs independently.
  ///
  /// The user installs offline language packs via the system Settings →
  /// Language & Input → Offline speech recognition. This app cannot trigger
  /// or track those installations.
  @override
  Future<void> ensureModel(String langCode) async {}

  /// Returns an empty list: the platform offline pack inventory is not
  /// accessible to third-party apps.
  @override
  Future<List<String>> installedModels() async => const [];

  /// No-op: platform offline packs cannot be removed by the app.
  @override
  Future<void> removeModel(String langCode) async {}
}
