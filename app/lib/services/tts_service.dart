/// Abstract interface for the text-to-speech service.
///
/// Consumers call [speak] and [stop] without knowing the underlying engine.
/// The production implementation ([PlatformTtsService]) uses flutter_tts.
/// Tests inject a fake implementation so no platform channel is needed.
///
/// Architecture position: services layer — consumed by [SpeakerButton] and
/// [PosSectionWidget]; never imported by data-layer code.
library;

/// Contract for the text-to-speech engine.
///
/// All methods are async because the underlying platform call is asynchronous.
abstract class TtsService {
  /// Speaks [text] in the language identified by BCP-47 [langCode].
  ///
  /// Stops any current speech before starting the new utterance.
  /// [rate] overrides the global speech-rate setting for this call; when null
  /// the implementation uses the last value set via [setSpeechRate].
  Future<void> speak(String text, String langCode, {double? rate});

  /// Stops any in-progress speech immediately.
  Future<void> stop();

  /// Returns true when a TTS voice for [langCode] is installed on the device.
  ///
  /// A false result means the user needs to install the system voice first.
  Future<bool> isLanguageAvailable(String langCode);

  /// Sets the global speech rate.
  ///
  /// [rate] is passed directly to the underlying engine (0.0–1.0 for
  /// flutter_tts, where 0.5 is the default normal rate).
  Future<void> setSpeechRate(double rate);

  /// Opens the system text-to-speech settings so the user can install voices.
  Future<void> openVoiceInstallSettings();

  /// Releases engine resources.  Called when the Riverpod provider disposes.
  Future<void> dispose();
}
