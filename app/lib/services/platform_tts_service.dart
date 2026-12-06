/// flutter_tts implementation of [TtsService].
///
/// Wraps the flutter_tts plugin for Android (and Windows in Phase 3).  Each
/// call to [speak] stops any current utterance before starting a new one, so
/// the caller never has to manage overlap.
///
/// Architecture position: services layer — created by [ttsProvider] and
/// consumed indirectly through the [TtsService] interface.
library;

import 'package:flutter_tts/flutter_tts.dart';

import 'tts_service.dart';

/// [TtsService] implementation backed by flutter_tts.
class PlatformTtsService implements TtsService {
  /// Creates the service and initialises the flutter_tts engine.
  PlatformTtsService() {
    _tts = FlutterTts();
  }

  late final FlutterTts _tts;

  // ── TtsService interface ──────────────────────────────────────────────────

  @override
  Future<void> speak(String text, String langCode, {double? rate}) async {
    // Stop any current utterance before starting a new one (CLAUDE.md §9).
    await _tts.stop();
    await _tts.setLanguage(langCode);
    if (rate != null) await _tts.setSpeechRate(rate);
    await _tts.speak(text);
  }

  @override
  Future<void> stop() => _tts.stop();

  @override
  Future<bool> isLanguageAvailable(String langCode) async {
    // flutter_tts returns 1 (Android) or true (iOS/desktop) when available.
    final dynamic result = await _tts.isLanguageAvailable(langCode);
    return result == 1 || result == true;
  }

  @override
  Future<void> setSpeechRate(double rate) => _tts.setSpeechRate(rate);

  @override
  Future<void> openVoiceInstallSettings() async {
    // flutter_tts 4.x does not expose a direct method to open the system TTS
    // settings activity.  Launching the deep-link intent requires a separate
    // platform channel or url_launcher call; deferred to a later phase.
    // For now this is intentionally a no-op — the SpeakerButton snackbar
    // tells the user to go to Settings → Accessibility → TTS manually.
  }

  @override
  Future<void> dispose() => _tts.stop();
}
