/// Abstract interface for on-device speech recognition (§10a).
///
/// Two implementations are planned:
///   1. [PlatformSpeechRecognitionService] — uses speech_to_text, delegates to
///      the device's built-in recognizer (Phase 4A spike).
///   2. BundledSpeechRecognitionService — uses sherpa_onnx with downloaded
///      models managed by the app (Phase 4B).
///
/// The UI (search bar, Translate tab, word detail pronunciation check) depends
/// only on this interface and must never import a concrete class.
///
/// Architecture position: services layer — interface only, consumed by
/// [speechRecognitionServiceProvider] and feature widgets.
library;

/// One partial or final recognition result emitted during a listening session.
///
/// [text] is the recognised string so far. [isFinal] is true when the engine
/// has committed to a final result and the session will end. [confidence] is
/// a value between 0.0 and 1.0 when reported by the engine, otherwise null.
class SpeechResult {
  /// Creates a recognition result.
  const SpeechResult({
    required this.text,
    required this.isFinal,
    this.confidence,
  });

  /// The recognised text (partial or final).
  final String text;

  /// True when the engine has produced its final answer for this utterance.
  final bool isFinal;

  /// Engine confidence score (0.0–1.0), or null when not reported.
  final double? confidence;
}

/// Contract for the on-device speech-to-text engine.
///
/// Two implementations are planned: [PlatformSpeechRecognitionService] (using
/// speech_to_text) and BundledSpeechRecognitionService (using sherpa_onnx,
/// Phase 4B). The UI code depends only on this interface.
abstract class SpeechRecognitionService {
  /// Returns true when the engine can recognize speech in [langCode] (BCP-47).
  ///
  /// For the platform engine this checks the device's available offline packs.
  /// For the bundled engine it checks whether the model file is on disk.
  Future<bool> isLanguageAvailable(String langCode);

  /// Starts a listening session for [langCode].
  ///
  /// [onPartial] fires on each partial result while the user is speaking.
  /// [onFinal]   fires once when listening ends with the best recognition.
  /// [onLevel]   fires with the microphone energy level (0.0–1.0) if supported.
  ///
  /// Callers must check [isLanguageAvailable] before calling this method.
  Future<void> startListening(
    String langCode, {
    required void Function(SpeechResult) onPartial,
    required void Function(SpeechResult) onFinal,
    void Function(double level)? onLevel,
  });

  /// Stops listening and delivers the final result via the [onFinal] callback.
  Future<void> stopListening();

  /// Cancels the current session without delivering a result.
  Future<void> cancel();

  /// Ensures the recognition model/resources for [langCode] are available.
  ///
  /// For [PlatformSpeechRecognitionService] this is a no-op (the system manages
  /// offline packs). For the bundled engine it downloads the model file.
  /// Throws if the download fails. Reports progress externally if needed
  /// (the method signature is intentionally simple; a progress-aware variant
  /// can be added in Phase 4B).
  Future<void> ensureModel(String langCode);

  /// Returns the BCP-47 codes of languages whose models are installed locally.
  ///
  /// For [PlatformSpeechRecognitionService] this returns an empty list because
  /// the platform engine manages its own offline pack inventory.
  Future<List<String>> installedModels();

  /// Removes the locally stored model for [langCode] (bundled engine only).
  ///
  /// A no-op for [PlatformSpeechRecognitionService].
  Future<void> removeModel(String langCode);
}
