/// Fake [TtsService] for widget tests.
///
/// Records the most-recent [speak] call and tracks the [stopped] flag so tests
/// can assert that the correct language was used and that TTS was stopped on
/// screen disposal.
///
/// Pass [availableLanguages] to restrict which codes [isLanguageAvailable]
/// returns true for. When null (the default) every language is considered
/// available.
///
/// Architecture position: test layer — imported only from app/test/.
library;

import 'package:lexi_loom/services/tts_service.dart';

/// Fake [TtsService] that records calls without touching platform channels.
class FakeTtsService implements TtsService {
  /// Creates a fake.
  ///
  /// [availableLanguages]: when null every language is available; when
  /// provided only the listed codes return true from [isLanguageAvailable].
  FakeTtsService({this.availableLanguages});

  /// Languages reported as available. Null means all languages are available.
  final Set<String>? availableLanguages;

  /// The last text passed to [speak], or null if not yet called.
  String? lastText;

  /// The last language code passed to [speak], or null if not yet called.
  String? lastLang;

  /// The last rate passed to [speak], or null if none was given.
  double? lastRate;

  /// True when [stop] was called at least once since creation.
  bool stopped = false;

  /// Number of times [speak] was called.
  int speakCallCount = 0;

  /// Resets all recorded state.
  void reset() {
    lastText = null;
    lastLang = null;
    lastRate = null;
    stopped = false;
    speakCallCount = 0;
  }

  @override
  Future<void> speak(String text, String langCode, {double? rate}) async {
    lastText = text;
    lastLang = langCode;
    lastRate = rate;
    speakCallCount++;
  }

  @override
  Future<void> stop() async => stopped = true;

  @override
  Future<bool> isLanguageAvailable(String langCode) async {
    // null means all available; otherwise check the set.
    return availableLanguages?.contains(langCode) ?? true;
  }

  @override
  Future<void> setSpeechRate(double rate) async {}

  @override
  Future<void> openVoiceInstallSettings() async {}

  @override
  Future<void> dispose() async {}
}
