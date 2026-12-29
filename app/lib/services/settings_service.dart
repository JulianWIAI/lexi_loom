/// SharedPreferences-backed service for persistent app settings.
///
/// [SettingsService] is a thin wrapper around [SharedPreferences] that reads
/// and writes each setting using the key constants from core/constants.dart.
/// It knows nothing about Riverpod; providers in data/settings_providers.dart
/// own the reactive layer on top of this service.
///
/// All writes are fire-and-forget (async but not awaited by callers) because
/// SharedPreferences persists synchronously to an in-memory cache and flushes
/// to disk in the background. This is the standard Flutter pattern for
/// settings that do not require transactional guarantees.
///
/// Architecture position: services layer — created once and injected via
/// Riverpod in data/settings_providers.dart.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';

/// Thin wrapper around [SharedPreferences] for Lexi Loom settings.
///
/// Each method reads from or writes to the in-memory [SharedPreferences]
/// cache. Call [SettingsService.create()] to obtain an initialised instance.
class SettingsService {
  /// Creates a [SettingsService] backed by the provided [SharedPreferences].
  ///
  /// Prefer [SettingsService.create()] for production use; pass a custom
  /// instance in tests to avoid touching the real preferences store.
  const SettingsService(this._prefs);

  /// Convenience factory that opens [SharedPreferences] asynchronously.
  static Future<SettingsService> create() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return SettingsService(prefs);
  }

  final SharedPreferences _prefs;

  // ── UI language ─────────────────────────────────────────────────────────────

  /// Returns the saved UI language code, defaulting to 'en'.
  String getUiLanguage() => _prefs.getString(kPrefUiLanguage) ?? 'en';

  /// Persists [code] as the UI language.
  Future<void> setUiLanguage(String code) =>
      _prefs.setString(kPrefUiLanguage, code);

  // ── Dictionary language ──────────────────────────────────────────────────────

  /// Returns the saved dictionary language code, defaulting to 'en'.
  String getDictLanguage() => _prefs.getString(kPrefDictLanguage) ?? 'en';

  /// Persists [code] as the dictionary language.
  Future<void> setDictLanguage(String code) =>
      _prefs.setString(kPrefDictLanguage, code);

  // ── Target languages ─────────────────────────────────────────────────────────

  /// Returns the saved target language codes.
  ///
  /// Defaults to ['de', 'es'] so the app starts with two translation columns.
  List<String> getTargetLanguages() {
    final String? raw = _prefs.getString(kPrefTargetLanguages);
    if (raw == null) return ['de', 'es'];
    // The list is JSON-encoded to avoid SharedPreferences list-type quirks.
    final Object? decoded = jsonDecode(raw);
    if (decoded is List) return decoded.cast<String>();
    return ['de', 'es'];
  }

  /// Persists [codes] as the target language list.
  ///
  /// [codes] must contain at least one entry; callers are responsible for
  /// enforcing this invariant before calling.
  Future<void> setTargetLanguages(List<String> codes) =>
      _prefs.setString(kPrefTargetLanguages, jsonEncode(codes));

  // ── Vocabulary mode ──────────────────────────────────────────────────────────

  /// Returns the saved vocabulary mode string ('core' or 'full').
  ///
  /// Defaults to [kVocabModeCore].
  String getVocabMode() => _prefs.getString(kPrefVocabMode) ?? kVocabModeCore;

  /// Persists [mode] as the vocabulary mode.
  ///
  /// [mode] must be [kVocabModeCore] or [kVocabModeFull].
  Future<void> setVocabMode(String mode) =>
      _prefs.setString(kPrefVocabMode, mode);

  // ── Font scale ───────────────────────────────────────────────────────────────

  /// Returns the saved font scale factor, defaulting to [kFontScaleDefault].
  double getFontScale() =>
      _prefs.getDouble(kPrefFontScale) ?? kFontScaleDefault;

  /// Persists [scale] as the font scale factor.
  ///
  /// [scale] should be clamped to [kFontScaleMin]..[kFontScaleMax] by the
  /// caller before calling this method.
  Future<void> setFontScale(double scale) =>
      _prefs.setDouble(kPrefFontScale, scale);

  // ── Speech rate ──────────────────────────────────────────────────────────────

  /// Returns the saved TTS speech rate, defaulting to [kSpeechRateDefault].
  double getSpeechRate() =>
      _prefs.getDouble(kPrefSpeechRate) ?? kSpeechRateDefault;

  /// Persists [rate] as the TTS speech rate.
  ///
  /// [rate] should be clamped to [kSpeechRateMin]..[kSpeechRateMax] by the
  /// caller before calling this method.
  Future<void> setSpeechRate(double rate) =>
      _prefs.setDouble(kPrefSpeechRate, rate);

  // ── Sound effects ─────────────────────────────────────────────────────────────

  /// Returns whether practice sound effects are enabled.
  ///
  /// Defaults to false so new users are not surprised by audio cues.
  bool getSoundEffects() => _prefs.getBool(kPrefSoundEffects) ?? false;

  /// Persists [enabled] as the sound-effects toggle.
  Future<void> setSoundEffects(bool enabled) =>
      _prefs.setBool(kPrefSoundEffects, enabled);

  // ── Similarity highlight ─────────────────────────────────────────────────────

  /// Returns whether the compare-mode similarity highlight is enabled.
  ///
  /// Defaults to true (highlight on by default per CLAUDE.md §10b).
  bool getShowSimilarity() => _prefs.getBool(kPrefShowSimilarity) ?? true;

  /// Persists [show] as the similarity-highlight toggle.
  Future<void> setShowSimilarity(bool show) =>
      _prefs.setBool(kPrefShowSimilarity, show);

  // ── Theme mode ───────────────────────────────────────────────────────────────

  /// Returns the saved theme mode string ('system', 'light', or 'dark').
  ///
  /// Defaults to 'system'.
  String getThemeMode() => _prefs.getString(kPrefThemeMode) ?? 'system';

  /// Persists [mode] as the theme mode.
  ///
  /// [mode] must be 'system', 'light', or 'dark'.
  Future<void> setThemeMode(String mode) =>
      _prefs.setString(kPrefThemeMode, mode);

  // ── Script display mode ───────────────────────────────────────────────────────

  /// Returns the shared script mode, migrating the former Japanese-only value.
  ///
  /// Existing values are mapped so users retain the closest equivalent:
  /// romaji-only becomes Latin, kana+romaji becomes Both, and kana+kanji
  /// becomes Native. The default preserves the former kana+romaji preference.
  String getScriptDisplay() {
    final String? saved = _prefs.getString(kPrefScriptDisplay);
    if (saved != null) {
      return switch (saved) {
        kScriptDisplayNative ||
        kScriptDisplayLatin ||
        kScriptDisplayBoth => saved,
        _ => kScriptDisplayBoth,
      };
    }

    final String? legacy = _prefs.getString(kPrefJapaneseDisplay);
    return switch (legacy) {
      kJapaneseDisplayRomaji => kScriptDisplayLatin,
      kJapaneseDisplayKanaKanji => kScriptDisplayNative,
      kJapaneseDisplayKanaRomaji || null => kScriptDisplayBoth,
      _ => kScriptDisplayBoth,
    };
  }

  /// Persists one of [kScriptDisplayNative], [kScriptDisplayLatin], or
  /// [kScriptDisplayBoth] and makes it available to all supported languages.
  Future<void> setScriptDisplay(String mode) {
    if (mode != kScriptDisplayNative &&
        mode != kScriptDisplayLatin &&
        mode != kScriptDisplayBoth) {
      throw ArgumentError.value(mode, 'mode', 'Unknown script display mode');
    }
    return _prefs.setString(kPrefScriptDisplay, mode);
  }

  /// Returns [kWordDisplayPair] or [kWordDisplayFocused]; unknown values fall
  /// back to [kWordDisplayDefault].
  String getWordDisplay() {
    final String? saved = _prefs.getString(kPrefWordDisplay);
    return saved == kWordDisplayFocused || saved == kWordDisplayPair
        ? saved!
        : kWordDisplayDefault;
  }

  /// Persists [mode], which must be [kWordDisplayPair] or [kWordDisplayFocused].
  Future<void> setWordDisplay(String mode) {
    if (mode != kWordDisplayPair && mode != kWordDisplayFocused) {
      throw ArgumentError.value(mode, 'mode', 'Unknown word display mode');
    }
    return _prefs.setString(kPrefWordDisplay, mode);
  }

  /// Returns the saved Japanese display mode, defaulting to [kJapaneseDisplayKanaRomaji].
  String getJapaneseDisplay() =>
      _prefs.getString(kPrefJapaneseDisplay) ?? kJapaneseDisplayKanaRomaji;

  /// Persists [mode] as the Japanese display mode.
  ///
  /// [mode] must be one of [kJapaneseDisplayRomaji], [kJapaneseDisplayKanaRomaji],
  /// or [kJapaneseDisplayKanaKanji].
  Future<void> setJapaneseDisplay(String mode) =>
      _prefs.setString(kPrefJapaneseDisplay, mode);

  // ── Speech recognition ───────────────────────────────────────────────────────

  /// Returns whether online speech recognition has been explicitly enabled.
  ///
  /// Defaults to false — the platform STT engine (which may send audio to
  /// external servers) is never used unless the user opts in.
  bool getAllowOnlineSpeechRecognition() =>
      _prefs.getBool(kPrefAllowOnlineSpeech) ?? false;

  /// Persists the online-speech-recognition consent flag.
  Future<void> setAllowOnlineSpeechRecognition(bool allow) =>
      _prefs.setBool(kPrefAllowOnlineSpeech, allow);

  // ── Translate screen TTS ─────────────────────────────────────────────────────

  /// Returns whether the slow-TTS toggle is active on the Translate screen.
  ///
  /// Defaults to false (normal rate).
  bool getTranslateSlowTts() => _prefs.getBool(kPrefTranslateSlowTts) ?? false;

  /// Persists the translate-screen slow-TTS toggle.
  Future<void> setTranslateSlowTts(bool slow) =>
      _prefs.setBool(kPrefTranslateSlowTts, slow);

  // ── Translation model downloads ──────────────────────────────────────────────

  /// Returns whether translation model downloads may use cellular data.
  ///
  /// Defaults to false so model downloads require Wi-Fi unless the user opts in.
  bool getAllowCellularModelDownloads() =>
      _prefs.getBool(kPrefAllowCellularModelDownloads) ?? false;

  /// Persists the user's cellular-download preference.
  Future<void> setAllowCellularModelDownloads(bool allow) =>
      _prefs.setBool(kPrefAllowCellularModelDownloads, allow);

  // ── Practice / SRS settings ──────────────────────────────────────────────────

  /// Maximum number of cards shown per daily practice session.
  ///
  /// Defaults to [kPracticeCapDefault] (20).
  int getPracticeCap() {
    final int? cap = _prefs.getInt(kPrefPracticeCap);
    return kPracticeCapOptions.contains(cap) ? cap! : kPracticeCapDefault;
  }

  /// Persists [cap].  Should be one of [kPracticeCapOptions].
  Future<void> setPracticeCap(int cap) => _prefs.setInt(kPrefPracticeCap, cap);

  /// Practice mode string.  Defaults to [kPracticeModeDefault].
  String getPracticeMode() =>
      _prefs.getString(kPrefPracticeMode) ?? kPracticeModeDefault;

  /// Persists [mode].  Must be one of the [kPracticeMode*] constants.
  Future<void> setPracticeMode(String mode) =>
      _prefs.setString(kPrefPracticeMode, mode);

  /// Practice direction string.  Defaults to [kPracticeDirectionDefault].
  String getPracticeDirection() =>
      _prefs.getString(kPrefPracticeDirection) ?? kPracticeDirectionDefault;

  /// Persists [direction].  Must be one of the [kPracticeDirection*] constants.
  Future<void> setPracticeDirection(String direction) =>
      _prefs.setString(kPrefPracticeDirection, direction);

  // ── Daily study goal and active time ───────────────────────────────────────

  /// Returns the daily active-study goal, defaulting to 15 minutes.
  ///
  /// Unknown or non-positive stored values fall back to the default so a
  /// malformed preference cannot produce an invalid progress denominator.
  int getDailyMinuteGoal() {
    final int stored =
        _prefs.getInt(kPrefDailyMinuteGoal) ?? kDailyMinuteGoalDefault;
    return stored > 0 ? stored : kDailyMinuteGoalDefault;
  }

  /// Persists the daily active-study goal after requiring a positive value.
  Future<void> setDailyMinuteGoal(int minutes) {
    if (minutes <= 0) {
      throw ArgumentError.value(
        minutes,
        'minutes',
        'Daily goal must be positive',
      );
    }
    return _prefs.setInt(kPrefDailyMinuteGoal, minutes);
  }

  /// Returns the accumulated active foreground seconds for [day].
  ///
  /// A stored value from another local calendar day is reported as zero. The
  /// date and seconds are reset together on the next call to [addDailyStudySeconds].
  int getDailyStudySeconds([DateTime? day]) {
    final DateTime currentDay = day ?? DateTime.now();
    if (_prefs.getString(kPrefDailyStudyDate) != _localDayKey(currentDay)) {
      return 0;
    }
    return _prefs.getInt(kPrefDailyStudySeconds) ?? 0;
  }

  /// Adds [seconds] of active foreground study and returns today's total.
  ///
  /// When the stored date differs from [now], the day restarts from zero.
  Future<int> addDailyStudySeconds(int seconds, [DateTime? now]) async {
    if (seconds <= 0) return getDailyStudySeconds(now);
    final DateTime timestamp = now ?? DateTime.now();
    final String dayKey = _localDayKey(timestamp);
    final int current = _prefs.getString(kPrefDailyStudyDate) == dayKey
        ? (_prefs.getInt(kPrefDailyStudySeconds) ?? 0)
        : 0;
    final int next = current + seconds;
    await _prefs.setString(kPrefDailyStudyDate, dayKey);
    await _prefs.setInt(kPrefDailyStudySeconds, next);
    return next;
  }

  /// Stable local-calendar key that intentionally ignores time and timezone text.
  String _localDayKey(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  // ── Daily reminder ───────────────────────────────────────────────────────────

  /// Whether the daily practice reminder is enabled.  Defaults to false.
  bool getReminderEnabled() => _prefs.getBool(kPrefReminderEnabled) ?? false;

  /// Persists the reminder enabled flag.
  Future<void> setReminderEnabled(bool enabled) =>
      _prefs.setBool(kPrefReminderEnabled, enabled);

  /// Hour of day (0–23) for the daily reminder.  Defaults to
  /// [kPracticeReminderHourDefault].
  int getReminderHour() =>
      _prefs.getInt(kPrefReminderHour) ?? kPracticeReminderHourDefault;

  /// Persists [hour].
  Future<void> setReminderHour(int hour) =>
      _prefs.setInt(kPrefReminderHour, hour);

  /// Minute (0–59) for the daily reminder.  Defaults to
  /// [kPracticeReminderMinuteDefault].
  int getReminderMinute() =>
      _prefs.getInt(kPrefReminderMinute) ?? kPracticeReminderMinuteDefault;

  /// Persists [minute].
  Future<void> setReminderMinute(int minute) =>
      _prefs.setInt(kPrefReminderMinute, minute);

  // ── Japanese learning toggle ─────────────────────────────────────────────────

  /// Whether the kana chart and trainer are shown even without a Japanese pack.
  ///
  /// Defaults to false (hidden until the user enables it or installs the pack).
  bool getShowJapaneseLearning() => _prefs.getBool(kPrefShowJapanese) ?? false;

  /// Persists [show] as the Japanese-learning visibility toggle.
  Future<void> setShowJapaneseLearning(bool show) =>
      _prefs.setBool(kPrefShowJapanese, show);

  // ── Path mode (per language) ─────────────────────────────────────────────────

  /// Returns the learning-path mode for [lang].
  ///
  /// 'guided' (default) locks lessons sequentially; 'free' opens all lessons.
  /// Stored per language so one pack can be in guided mode while another is
  /// free.
  Future<String> getPathMode(String lang) async =>
      _prefs.getString('path_mode_$lang') ?? 'guided';

  /// Persists the per-language path mode. [mode] must be 'guided' or 'free'.
  Future<void> setPathMode(String lang, String mode) =>
      _prefs.setString('path_mode_$lang', mode);

  // ── Debug clock offset (debug builds only) ───────────────────────────────────

  /// Number of days added to [DateTime.now()] when constructing the SRS clock.
  ///
  /// Used in Settings → Developer → "Advance practice clock by 1 day" so
  /// box intervals can be tested in one sitting.
  ///
  /// **Always returns 0 in release builds** (enforced by the [kDebugMode]
  /// compile-time constant so the value is dead-code-eliminated at build time).
  /// The developer tile that calls [setDebugClockOffsetDays] is also hidden in
  /// release by the same constant in `settings_screen.dart`.
  int getDebugClockOffsetDays() {
    // kDebugMode is a compile-time constant: the else branch is eliminated in
    // release builds, making any stored offset unreachable.
    if (!kDebugMode) return 0;
    return _prefs.getInt(kPrefDebugClockOffsetDays) ?? 0;
  }

  /// Persists [days] (no-op in release builds).
  Future<void> setDebugClockOffsetDays(int days) async {
    if (!kDebugMode) return;
    await _prefs.setInt(kPrefDebugClockOffsetDays, days);
  }
}
