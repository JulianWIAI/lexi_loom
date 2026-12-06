/// Pure-Dart engine selector for speech recognition.
///
/// Encapsulates the three-step engine-choice policy (Vosk → platform → none)
/// so it can be unit-tested independently of platform channels, Riverpod
/// providers and Flutter widgets.
///
/// Architecture position: services layer — consumed by BrowseScreen and
/// TranslateScreen to decide which speech engine to activate on mic tap.
library;

/// The speech recognition engine chosen for a given situation.
enum SpeechEngine {
  /// Vosk offline model — audio never leaves the device.
  vosk,

  /// Platform engine (e.g. Android SpeechRecognizer / Google STT) — audio
  /// may be sent to external servers.  Only selected when the user has
  /// explicitly opted in via "Allow online speech recognition".
  platform,

  /// No suitable engine is available; the mic button is disabled.
  none,
}

/// Selects the best [SpeechEngine] for a given language and user settings.
///
/// Policy (checked in priority order):
///  1. [SpeechEngine.vosk] when [voskReady] is true — always offline.
///  2. [SpeechEngine.platform] when [allowOnline] is true (user consent) **and**
///     [platformSupportsLang] is true (the OS engine knows the language).
///  3. [SpeechEngine.none] in all other cases; mic button disabled.
class SpeechEngineSelector {
  /// Creates a [SpeechEngineSelector].
  const SpeechEngineSelector();

  /// Returns the best [SpeechEngine] for the current configuration.
  ///
  /// [voskReady]: true when the Vosk model for the target language is on disk
  ///   and loadable without a network connection.
  /// [allowOnline]: true when the user has enabled "Allow online speech
  ///   recognition" in Settings.  Never true by default; opt-in required.
  /// [platformSupportsLang]: true when the platform STT engine reports the
  ///   target language as a supported locale (or pass true if unverified, so
  ///   the caller gets a runtime error rather than a silently disabled mic).
  SpeechEngine select({
    required bool voskReady,
    required bool allowOnline,
    required bool platformSupportsLang,
  }) {
    if (voskReady) return SpeechEngine.vosk;
    if (allowOnline && platformSupportsLang) return SpeechEngine.platform;
    return SpeechEngine.none;
  }
}
