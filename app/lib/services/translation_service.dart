/// Abstract interface for on-device sentence translation.
///
/// Implementations: [MlKitTranslationService] (Android via ML Kit),
/// with a future desktop implementation planned for Phase 3.
/// The UI code depends only on this interface and never on a concrete class.
///
/// Architecture position: services layer — consumed by [TranslateScreen] and
/// [translationServiceProvider].
library;

/// Contract for the on-device sentence translation engine.
///
/// All methods are async because model management and translation involve
/// platform calls or file I/O that must not block the UI thread.
abstract class TranslationService {
  /// Translates [text] from [from] to [to] (BCP-47 language codes).
  ///
  /// Throws a [StateError] if the required model is not installed.
  /// Throws an [UnsupportedError] if [from] or [to] are not in
  /// [supportedLanguages].
  /// Throws on engine errors.
  Future<String> translate(String text, String from, String to);

  /// Ensures the on-device model for [langCode] is downloaded.
  ///
  /// A no-op when the model is already installed. The caller should check
  /// [isModelInstalled] first if it needs to show download progress UI.
  /// Throws an [UnsupportedError] if [langCode] is not in [supportedLanguages].
  Future<void> ensureModel(
    String langCode, {
    bool allowCellularDownload = false,
  });

  /// Returns true when the model for [langCode] is already installed locally.
  ///
  /// Throws an [UnsupportedError] if [langCode] is not in [supportedLanguages].
  Future<bool> isModelInstalled(String langCode);

  /// Removes the locally stored model for [langCode] to free storage.
  ///
  /// A no-op when the model is not installed.
  /// Throws an [UnsupportedError] if [langCode] is not in [supportedLanguages].
  Future<void> removeModel(String langCode);

  /// All BCP-47 language codes supported by this implementation.
  ///
  /// Callers must check this before calling [translate], [ensureModel] etc.
  List<String> get supportedLanguages;
}
