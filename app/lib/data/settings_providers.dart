/// Riverpod providers for all persistent app settings.
///
/// Each setting is exposed as an [AsyncNotifierProvider] that:
///   1. Reads the initial value from [SettingsService] on first access.
///   2. Exposes a [set*()] method on the notifier that writes back to
///      [SettingsService] and updates the in-memory state so the UI rebuilds.
///
/// Widgets read these providers with [ref.watch] to react to live changes.
/// The settings screen calls the notifier's setter methods directly.
///
/// [settingsServiceProvider] is an override point: tests inject a fake
/// [SharedPreferences] instance so no real preferences file is touched.
///
/// Architecture position: data layer — imported by settings/settings_screen.dart
/// and app.dart (for theme and font scale).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../services/settings_service.dart';

// ── Service provider ──────────────────────────────────────────────────────────

/// Provides the [SettingsService] singleton.
///
/// Override this in tests:
/// ```dart
/// final container = ProviderContainer(overrides: [
///   settingsServiceProvider.overrideWith((ref) async => SettingsService(fakePrefs)),
/// ]);
/// ```
final settingsServiceProvider = FutureProvider<SettingsService>(
  (Ref ref) => SettingsService.create(),
);

// ── UI language ───────────────────────────────────────────────────────────────

/// Notifier for the UI display language code (e.g. 'en', 'de').
class UiLanguageNotifier extends AsyncNotifier<String> {
  @override
  Future<String> build() async {
    final SettingsService svc = await ref.watch(settingsServiceProvider.future);
    return svc.getUiLanguage();
  }

  /// Persists [code] and rebuilds any watching widgets.
  Future<void> set(String code) async {
    final SettingsService svc = await ref.read(settingsServiceProvider.future);
    await svc.setUiLanguage(code);
    state = AsyncData(code);
  }
}

/// Provider for the UI language code.
final uiLanguageProvider = AsyncNotifierProvider<UiLanguageNotifier, String>(
  UiLanguageNotifier.new,
);

// ── Dictionary language ───────────────────────────────────────────────────────

/// Notifier for the dictionary language code (the language the user looks up).
class DictLanguageNotifier extends AsyncNotifier<String> {
  @override
  Future<String> build() async {
    final SettingsService svc = await ref.watch(settingsServiceProvider.future);
    return svc.getDictLanguage();
  }

  /// Persists [code] and rebuilds any watching widgets.
  Future<void> set(String code) async {
    final SettingsService svc = await ref.read(settingsServiceProvider.future);
    await svc.setDictLanguage(code);
    state = AsyncData(code);
  }
}

/// Provider for the dictionary language code.
final dictLanguageProvider =
    AsyncNotifierProvider<DictLanguageNotifier, String>(
      DictLanguageNotifier.new,
    );

// ── Target languages ──────────────────────────────────────────────────────────

/// Notifier for the list of target language codes shown on the word detail screen.
class TargetLanguagesNotifier extends AsyncNotifier<List<String>> {
  @override
  Future<List<String>> build() async {
    final SettingsService svc = await ref.watch(settingsServiceProvider.future);
    return svc.getTargetLanguages();
  }

  /// Persists [codes] and rebuilds.
  ///
  /// [codes] must be non-empty; this is enforced in the UI before calling.
  Future<void> set(List<String> codes) async {
    final SettingsService svc = await ref.read(settingsServiceProvider.future);
    await svc.setTargetLanguages(codes);
    state = AsyncData(List<String>.unmodifiable(codes));
  }
}

/// Provider for the list of target language codes.
final targetLanguagesProvider =
    AsyncNotifierProvider<TargetLanguagesNotifier, List<String>>(
      TargetLanguagesNotifier.new,
    );

// ── Vocabulary mode ───────────────────────────────────────────────────────────

/// Notifier for the vocabulary mode ('core' or 'full').
class VocabModeNotifier extends AsyncNotifier<String> {
  @override
  Future<String> build() async {
    final SettingsService svc = await ref.watch(settingsServiceProvider.future);
    return svc.getVocabMode();
  }

  /// Persists [mode] ([kVocabModeCore] or [kVocabModeFull]) and rebuilds.
  Future<void> set(String mode) async {
    final SettingsService svc = await ref.read(settingsServiceProvider.future);
    await svc.setVocabMode(mode);
    state = AsyncData(mode);
  }
}

/// Provider for the vocabulary mode string.
final vocabModeProvider = AsyncNotifierProvider<VocabModeNotifier, String>(
  VocabModeNotifier.new,
);

// ── Font scale ────────────────────────────────────────────────────────────────

/// Notifier for the font scale factor (0.8–1.6).
class FontScaleNotifier extends AsyncNotifier<double> {
  @override
  Future<double> build() async {
    final SettingsService svc = await ref.watch(settingsServiceProvider.future);
    return svc.getFontScale();
  }

  /// Persists [scale] clamped to [kFontScaleMin]..[kFontScaleMax] and rebuilds.
  Future<void> set(double scale) async {
    final double clamped = scale.clamp(kFontScaleMin, kFontScaleMax);
    final SettingsService svc = await ref.read(settingsServiceProvider.future);
    await svc.setFontScale(clamped);
    state = AsyncData(clamped);
  }
}

/// Provider for the font scale factor.
final fontScaleProvider = AsyncNotifierProvider<FontScaleNotifier, double>(
  FontScaleNotifier.new,
);

// ── Theme mode ────────────────────────────────────────────────────────────────

/// Notifier for the theme mode string ('system', 'light', or 'dark').
class ThemeModeNotifier extends AsyncNotifier<ThemeMode> {
  @override
  Future<ThemeMode> build() async {
    final SettingsService svc = await ref.watch(settingsServiceProvider.future);
    return _parse(svc.getThemeMode());
  }

  /// Persists [mode] and rebuilds.
  Future<void> set(ThemeMode mode) async {
    final SettingsService svc = await ref.read(settingsServiceProvider.future);
    await svc.setThemeMode(_serialize(mode));
    state = AsyncData(mode);
  }

  /// Converts the stored string to [ThemeMode].
  static ThemeMode _parse(String raw) => switch (raw) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  /// Converts [ThemeMode] to the string stored in SharedPreferences.
  static String _serialize(ThemeMode mode) => switch (mode) {
    ThemeMode.light => 'light',
    ThemeMode.dark => 'dark',
    ThemeMode.system => 'system',
  };
}

/// Provider for the [ThemeMode] value.
final themeModeProvider = AsyncNotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

// ── Speech rate ───────────────────────────────────────────────────────────────

/// Notifier for the TTS speech rate (0.0–1.0, default 0.5).
class SpeechRateNotifier extends AsyncNotifier<double> {
  @override
  Future<double> build() async {
    final SettingsService svc = await ref.watch(settingsServiceProvider.future);
    return svc.getSpeechRate();
  }

  /// Persists [rate] clamped to [kSpeechRateMin]..[kSpeechRateMax] and rebuilds.
  Future<void> set(double rate) async {
    final double clamped = rate.clamp(kSpeechRateMin, kSpeechRateMax);
    final SettingsService svc = await ref.read(settingsServiceProvider.future);
    await svc.setSpeechRate(clamped);
    state = AsyncData(clamped);
  }
}

/// Provider for the TTS speech rate.
final speechRateProvider = AsyncNotifierProvider<SpeechRateNotifier, double>(
  SpeechRateNotifier.new,
);

// ── Sound effects ─────────────────────────────────────────────────────────────

/// Notifier for the practice sound-effects toggle.
///
/// When true the app plays a brief audio cue on correct and wrong flashcard
/// answers.  Defaults to false (opt-in) so new users are not surprised.
class SoundEffectsNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final SettingsService svc = await ref.watch(settingsServiceProvider.future);
    return svc.getSoundEffects();
  }

  /// Persists [enabled] and notifies listeners.
  Future<void> set(bool enabled) async {
    final SettingsService svc = await ref.read(settingsServiceProvider.future);
    await svc.setSoundEffects(enabled);
    state = AsyncData(enabled);
  }
}

/// Provider for the sound-effects toggle.
final soundEffectsProvider =
    AsyncNotifierProvider<SoundEffectsNotifier, bool>(
      SoundEffectsNotifier.new,
    );

// ── Similarity highlight ──────────────────────────────────────────────────────

/// Notifier for the compare-mode "show similarity highlight" toggle.
class ShowSimilarityNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final SettingsService svc = await ref.watch(settingsServiceProvider.future);
    return svc.getShowSimilarity();
  }

  /// Persists [show] and rebuilds any watching widgets.
  Future<void> set(bool show) async {
    final SettingsService svc = await ref.read(settingsServiceProvider.future);
    await svc.setShowSimilarity(show);
    state = AsyncData(show);
  }
}

/// Provider for the similarity-highlight toggle.
final showSimilarityProvider =
    AsyncNotifierProvider<ShowSimilarityNotifier, bool>(
      ShowSimilarityNotifier.new,
    );

// ── Japanese display mode ─────────────────────────────────────────────────────

/// Notifier for the Japanese text display mode.
///
/// Controls whether Japanese words are shown as romaji, kana+romaji, or
/// kana+kanji in the word detail screen and translation cards.
class JapaneseDisplayNotifier extends AsyncNotifier<String> {
  @override
  Future<String> build() async {
    final SettingsService svc = await ref.watch(settingsServiceProvider.future);
    return svc.getJapaneseDisplay();
  }

  /// Persists [mode] and rebuilds any watching widgets.
  ///
  /// [mode] must be [kJapaneseDisplayRomaji], [kJapaneseDisplayKanaRomaji]
  /// or [kJapaneseDisplayKanaKanji].
  Future<void> set(String mode) async {
    final SettingsService svc = await ref.read(settingsServiceProvider.future);
    await svc.setJapaneseDisplay(mode);
    state = AsyncData(mode);
  }
}

/// Provider for the Japanese display mode string.
final japaneseDisplayProvider =
    AsyncNotifierProvider<JapaneseDisplayNotifier, String>(
      JapaneseDisplayNotifier.new,
    );

// ── Online speech recognition consent ────────────────────────────────────────

/// Notifier for the "Allow online speech recognition" toggle.
///
/// Defaults to false — the platform STT engine is never used without explicit
/// user opt-in. When false only the Vosk offline engine is permitted.
class AllowOnlineSpeechNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final SettingsService svc = await ref.watch(settingsServiceProvider.future);
    return svc.getAllowOnlineSpeechRecognition();
  }

  /// Persists [allow] and notifies listeners.
  Future<void> set(bool allow) async {
    final SettingsService svc = await ref.read(settingsServiceProvider.future);
    await svc.setAllowOnlineSpeechRecognition(allow);
    state = AsyncData(allow);
  }
}

/// Provider for the online-speech-recognition consent flag.
final allowOnlineSpeechProvider =
    AsyncNotifierProvider<AllowOnlineSpeechNotifier, bool>(
      AllowOnlineSpeechNotifier.new,
    );

// ── Translate-screen slow TTS ─────────────────────────────────────────────────

/// Notifier for the translate-screen slow-TTS toggle.
///
/// When true the speaker buttons on the Translate screen speak at
/// [kTranslateSlowTtsRate] (0.5×) instead of the global speech rate.
class TranslateSlowTtsNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final SettingsService svc = await ref.watch(settingsServiceProvider.future);
    return svc.getTranslateSlowTts();
  }

  /// Persists [slow] and notifies listeners.
  Future<void> set(bool slow) async {
    final SettingsService svc = await ref.read(settingsServiceProvider.future);
    await svc.setTranslateSlowTts(slow);
    state = AsyncData(slow);
  }
}

/// Provider for the translate-screen slow-TTS toggle.
final translateSlowTtsProvider =
    AsyncNotifierProvider<TranslateSlowTtsNotifier, bool>(
      TranslateSlowTtsNotifier.new,
    );

// ── Practice session cap ──────────────────────────────────────────────────────

/// Notifier for the daily-practice session cap (10 / 20 / 30 / 50).
class PracticeCapNotifier extends AsyncNotifier<int> {
  @override
  Future<int> build() async {
    final SettingsService svc = await ref.watch(settingsServiceProvider.future);
    return svc.getPracticeCap();
  }

  /// Persists [cap] and rebuilds.  [cap] must be one of [kPracticeCapOptions].
  Future<void> set(int cap) async {
    final SettingsService svc = await ref.read(settingsServiceProvider.future);
    await svc.setPracticeCap(cap);
    state = AsyncData(cap);
  }
}

/// Provider for the daily-session cap.
final practiceCapProvider = AsyncNotifierProvider<PracticeCapNotifier, int>(
  PracticeCapNotifier.new,
);

// ── Practice mode ─────────────────────────────────────────────────────────────

/// Notifier for the practice mode string ('flashcard', 'choice', or 'typing').
class PracticeModeNotifier extends AsyncNotifier<String> {
  @override
  Future<String> build() async {
    final SettingsService svc = await ref.watch(settingsServiceProvider.future);
    return svc.getPracticeMode();
  }

  /// Persists [mode] and rebuilds.  Must be a [kPracticeMode*] constant.
  Future<void> set(String mode) async {
    final SettingsService svc = await ref.read(settingsServiceProvider.future);
    await svc.setPracticeMode(mode);
    state = AsyncData(mode);
  }
}

/// Provider for the practice mode string.
final practiceModeProvider =
    AsyncNotifierProvider<PracticeModeNotifier, String>(
      PracticeModeNotifier.new,
    );

// ── Practice direction ────────────────────────────────────────────────────────

/// Notifier for the practice direction string ('foreign_first' or 'en_first').
class PracticeDirectionNotifier extends AsyncNotifier<String> {
  @override
  Future<String> build() async {
    final SettingsService svc = await ref.watch(settingsServiceProvider.future);
    return svc.getPracticeDirection();
  }

  /// Persists [direction] and rebuilds.  Must be a [kPracticeDirection*] constant.
  Future<void> set(String direction) async {
    final SettingsService svc = await ref.read(settingsServiceProvider.future);
    await svc.setPracticeDirection(direction);
    state = AsyncData(direction);
  }
}

/// Provider for the practice direction string.
final practiceDirectionProvider =
    AsyncNotifierProvider<PracticeDirectionNotifier, String>(
      PracticeDirectionNotifier.new,
    );

// ── Daily reminder ────────────────────────────────────────────────────────────

/// Notifier for the daily-reminder enabled flag.
class ReminderEnabledNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final SettingsService svc = await ref.watch(settingsServiceProvider.future);
    return svc.getReminderEnabled();
  }

  /// Persists [enabled] and rebuilds.
  Future<void> set(bool enabled) async {
    final SettingsService svc = await ref.read(settingsServiceProvider.future);
    await svc.setReminderEnabled(enabled);
    state = AsyncData(enabled);
  }
}

/// Provider for the daily-reminder enabled flag.
final reminderEnabledProvider =
    AsyncNotifierProvider<ReminderEnabledNotifier, bool>(
      ReminderEnabledNotifier.new,
    );

/// Notifier for the reminder hour (0–23).
class ReminderHourNotifier extends AsyncNotifier<int> {
  @override
  Future<int> build() async {
    final SettingsService svc = await ref.watch(settingsServiceProvider.future);
    return svc.getReminderHour();
  }

  /// Persists [hour] and rebuilds.  Caller must ensure 0 ≤ hour ≤ 23.
  Future<void> set(int hour) async {
    final SettingsService svc = await ref.read(settingsServiceProvider.future);
    await svc.setReminderHour(hour);
    state = AsyncData(hour);
  }
}

/// Provider for the reminder hour of day.
final reminderHourProvider = AsyncNotifierProvider<ReminderHourNotifier, int>(
  ReminderHourNotifier.new,
);

/// Notifier for the reminder minute (0–59).
class ReminderMinuteNotifier extends AsyncNotifier<int> {
  @override
  Future<int> build() async {
    final SettingsService svc = await ref.watch(settingsServiceProvider.future);
    return svc.getReminderMinute();
  }

  /// Persists [minute] and rebuilds.  Caller must ensure 0 ≤ minute ≤ 59.
  Future<void> set(int minute) async {
    final SettingsService svc = await ref.read(settingsServiceProvider.future);
    await svc.setReminderMinute(minute);
    state = AsyncData(minute);
  }
}

/// Provider for the reminder minute of hour.
final reminderMinuteProvider =
    AsyncNotifierProvider<ReminderMinuteNotifier, int>(
      ReminderMinuteNotifier.new,
    );

// ── Japanese learning toggle ─────────────────────────────────────────────────

/// Notifier for the "Show Japanese learning" toggle.
///
/// When true the kana chart and trainer appear on the Learn tab even without
/// the Japanese pack installed, letting users study kana independently.
class ShowJapaneseLearningNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final SettingsService svc = await ref.watch(settingsServiceProvider.future);
    return svc.getShowJapaneseLearning();
  }

  /// Persists [show] and notifies listeners.
  Future<void> set(bool show) async {
    final SettingsService svc = await ref.read(settingsServiceProvider.future);
    await svc.setShowJapaneseLearning(show);
    state = AsyncData(show);
  }
}

/// Provider for the Japanese-learning visibility toggle.
final showJapaneseLearningProvider =
    AsyncNotifierProvider<ShowJapaneseLearningNotifier, bool>(
      ShowJapaneseLearningNotifier.new,
    );

// ── Debug clock offset ────────────────────────────────────────────────────────

/// Notifier for the debug clock offset in days (debug builds only).
///
/// Adding N to [DateTime.now()] simulates advancing the SRS clock by N days,
/// making it possible to test box intervals in one sitting.
class DebugClockOffsetNotifier extends AsyncNotifier<int> {
  @override
  Future<int> build() async {
    final SettingsService svc = await ref.watch(settingsServiceProvider.future);
    return svc.getDebugClockOffsetDays();
  }

  /// Persists [days] and rebuilds.
  Future<void> set(int days) async {
    final SettingsService svc = await ref.read(settingsServiceProvider.future);
    await svc.setDebugClockOffsetDays(days);
    state = AsyncData(days);
  }
}

/// Provider for the debug clock offset.  Always 0 in release builds.
final debugClockOffsetDaysProvider =
    AsyncNotifierProvider<DebugClockOffsetNotifier, int>(
      DebugClockOffsetNotifier.new,
    );

// ── Learning-path mode (per language) ────────────────────────────────────────

/// Per-language learning-path mode: 'guided' (locked, sequential) or 'free'
/// (all lessons open).  Stored per language so one pack can be guided while
/// another is free, matching how learners progress differently in each.
///
/// Reading: `ref.watch(pathModeProvider(lang))` → `AsyncValue<String>`.
/// Writing: call [setPathMode] which persists and invalidates the provider.
final pathModeProvider = FutureProvider.autoDispose
    .family<String, String>((ref, lang) async {
  final SettingsService svc = await ref.watch(settingsServiceProvider.future);
  return svc.getPathMode(lang);
});

/// Persists [mode] ('guided' or 'free') for [lang] and refreshes the provider.
///
/// Usage: `await ref.read(setPathModeProvider)(lang, mode)`.
/// Calling [ProviderRef.invalidate] after writing causes [pathModeProvider]
/// to re-read the new value from [SettingsService] on the next frame.
Future<void> setPathMode(WidgetRef ref, String lang, String mode) async {
  final SettingsService svc =
      await ref.read(settingsServiceProvider.future);
  await svc.setPathMode(lang, mode);
  ref.invalidate(pathModeProvider(lang));
}
