/// App-wide compile-time constants.
///
/// A single source of truth for values that appear in multiple places (title
/// bar, about screen, asset paths, schema version guard). Import this file
/// rather than repeating string literals.
///
/// Architecture position: core layer — imported by any layer.
library;

// ── Identity ─────────────────────────────────────────────────────────────────

/// Human-readable application name shown in the title bar and about screen.
const String kAppName = 'Lexi Loom';

/// Human-readable version string shown on the About screen.
///
/// Keep in sync with the `version` field in pubspec.yaml.
const String kAppVersion = '1.0.0';

// ── Asset paths ───────────────────────────────────────────────────────────────

/// Asset path for the placeholder application logo.
///
/// The user replaces the file at this path; keep the reference behind this
/// constant so renaming requires only one edit.
const String kLogoPath = 'assets/logo/logo.png';

/// Asset folder that contains the shipped SQLite database packs.
const String kDbAssetDir = 'assets/db';

// ── Database filenames ────────────────────────────────────────────────────────

/// Filename of the base database (shared concept / language / category tables).
const String kBaseDbFile = 'base.db';

// ── Schema version guard ──────────────────────────────────────────────────────

/// Minimum supported pack schema_version (inclusive). v1 packs lack form_index and lemma_relation but are still readable.
///
/// Bump [kSchemaVersionMin] only when older packs become truly incompatible.
const int kSchemaVersionMin = 1;

/// Maximum supported pack schema_version (inclusive).
///
/// Bump [kSchemaVersionMax] when a new schema version ships.
const int kSchemaVersionMax = 3;

// ── Settings keys ─────────────────────────────────────────────────────────────
// Used by SettingsService to read/write SharedPreferences.

/// SharedPreferences key for the UI display language code (e.g. 'en').
const String kPrefUiLanguage = 'ui_language';

/// SharedPreferences key for the dictionary language code (e.g. 'de').
const String kPrefDictLanguage = 'dict_language';

/// SharedPreferences key for the JSON-encoded list of target language codes.
const String kPrefTargetLanguages = 'target_languages';

/// SharedPreferences key for the vocabulary mode string ('core' or 'full').
const String kPrefVocabMode = 'vocab_mode';

/// SharedPreferences key for the font scale factor (double, 0.8–1.6).
const String kPrefFontScale = 'font_scale';

/// SharedPreferences key for the theme mode string ('system', 'light', 'dark').
const String kPrefThemeMode = 'theme_mode';

/// SharedPreferences key for the TTS speech rate (double, 0.0–1.0).
///
/// 0.5 is the flutter_tts default normal rate; lower values speak more slowly.
const String kPrefSpeechRate = 'speech_rate';

// ── Vocabulary modes ──────────────────────────────────────────────────────────

/// Value stored in SharedPreferences when Core 3 000 mode is selected.
const String kVocabModeCore = 'core';

/// Value stored in SharedPreferences when Full dictionary mode is selected.
const String kVocabModeFull = 'full';

// ── Font scale bounds ─────────────────────────────────────────────────────────

/// Minimum font scale factor (applied via MediaQuery.textScaler).
const double kFontScaleMin = 0.8;

/// Maximum font scale factor.
const double kFontScaleMax = 1.6;

/// Default font scale factor (normal / 1× text size).
const double kFontScaleDefault = 1.0;

// ── Compare mode ─────────────────────────────────────────────────────────────

/// Maximum number of words that can be held in the compare tray simultaneously.
const int kCompareMaxWords = 4;

/// SharedPreferences key for the "show similarity highlight" toggle (bool).
const String kPrefShowSimilarity = 'show_similarity';

/// Levenshtein-ratio threshold above which two words are considered similar.
///
/// Both words are normalized (lowercase, diacritics stripped, articles removed)
/// before comparison. Set to 0.70 so the Familie/family/famille/familia cluster
/// (ratio ≈ 0.714) scores "high". Negative example house/maison (ratio ≈ 0.17)
/// stays at "none" with margin to spare.
const double kSimilarityThresholdHigh = 0.70;

/// Levenshtein-ratio threshold above which two words are "maybe similar".
///
/// Words between [kSimilarityThresholdMaybe] and [kSimilarityThresholdHigh]
/// receive a lighter highlight.
const double kSimilarityThresholdMaybe = 0.60;

// ── Script display mode ───────────────────────────────────────────────────────

/// SharedPreferences key for the shared Native / Latin / Both display mode.
const String kPrefScriptDisplay = 'script_display';

/// SharedPreferences key retained for migrating the former Japanese-only mode.
const String kPrefJapaneseDisplay = 'japanese_display';

/// Show the word in its native script.
const String kScriptDisplayNative = 'native';

/// Show the Latin reading or romanization only.
const String kScriptDisplayLatin = 'latin';

/// Show the native script with its Latin reading below.
const String kScriptDisplayBoth = 'both';

/// Legacy value for showing Japanese romaji only.
const String kJapaneseDisplayRomaji = 'romaji';

/// Legacy value for showing Japanese kana with romaji below.
const String kJapaneseDisplayKanaRomaji = 'kana_romaji';

/// Legacy value for showing Japanese kanji with kana below.
const String kJapaneseDisplayKanaKanji = 'kana_kanji';

// ── Speech-rate bounds ────────────────────────────────────────────────────────

/// Minimum TTS speech rate exposed in Settings (slow).
const double kSpeechRateMin = 0.1;

/// Maximum TTS speech rate exposed in Settings (fast).
const double kSpeechRateMax = 1.0;

/// Default TTS speech rate (flutter_tts normal rate).
const double kSpeechRateDefault = 0.5;

// ── Speech recognition ────────────────────────────────────────────────────────

/// SharedPreferences key for "Allow online speech recognition" (bool, default false).
///
/// When false the app only uses the bundled Vosk engine. When true the platform
/// STT engine (Google) is permitted as a fallback — audio leaves the device.
const String kPrefAllowOnlineSpeech = 'allow_online_speech';

/// SharedPreferences key for the translate-screen slow-TTS toggle (bool).
///
/// When true both speaker buttons on the Translate screen speak at
/// [kTranslateSlowTtsRate] instead of the global speech rate.
const String kPrefTranslateSlowTts = 'translate_slow_tts';

/// TTS rate used when the slow-speed toggle is active on the Translate screen.
/// Set to 0.3 — clearly below [kSpeechRateDefault] (0.5) so the difference
/// is audible. 0.5 was identical to the normal rate and produced no effect.
const double kTranslateSlowTtsRate = 0.3;

/// SharedPreferences key for allowing translation model downloads on cellular.
const String kPrefAllowCellularModelDownloads =
    'allow_cellular_model_downloads';

// ── Practice / SRS ────────────────────────────────────────────────────────────

/// Leitner-box review intervals in days.  Index 0 = box 1, index 4 = box 5.
const List<int> kSrsIntervalDays = [1, 2, 4, 7, 14];

/// Consecutive-correct-answer count required to master an entry.
const int kSrsMasteredStreak = 5;

/// SharedPreferences key for the daily-session cap (int).
const String kPrefPracticeCap = 'practice_cap';

/// Default maximum number of cards per daily session.
const int kPracticeCapDefault = 20;

/// Available cap options shown in Settings.
const List<int> kPracticeCapOptions = [10, 20, 30];

/// SharedPreferences key for the practice mode string.
const String kPrefPracticeMode = 'practice_mode';

/// Flashcard flip mode (front = word, back = gloss + speaker).
const String kPracticeModeFlashcard = 'flashcard';

/// Multiple-choice mode (4 options from the user's own vocabulary).
const String kPracticeModeChoice = 'choice';

/// Typing mode (show gloss, type the word).
const String kPracticeModeTyping = 'typing';

/// Dictation mode (app speaks the foreign word; user types it).
const String kPracticeModeDictation = 'dictation';

/// Mixed mode: each word is practised in a randomly chosen concrete mode.
const String kPracticeModeMixed = 'mixed';

/// Default practice mode.
const String kPracticeModeDefault = kPracticeModeFlashcard;

// ── Word / definition display ─────────────────────────────────────────────────

/// SharedPreferences key for the Word / Definition vs Word + Definition option.
const String kPrefWordDisplay = 'word_display';

/// Full pairing: the word/translation and its definition are shown together.
const String kWordDisplayPair = 'pair';

/// Focused view: one side at a time (word, then the translation/definition).
const String kWordDisplayFocused = 'focused';

/// Default word display mode: users see full pairings.
const String kWordDisplayDefault = kWordDisplayPair;

/// TTS speech rate used for the slow-replay button in dictation mode.
///
/// Lower than the user's global rate so individual phonemes are easier to
/// distinguish.  Approximately 0.3× the flutter_tts full range (0.0–1.0).
const double kDictationSlowSpeechRate = 0.3;

// ── Learning path ─────────────────────────────────────────────────────────────

/// Number of frequency-rank positions covered by each path level.
///
/// Level 1 = ranks 1–500, Level 2 = 501–1000, up to [kPathLevelCount] levels.
/// Six 500-word bands span the full core-3 000 vocabulary, giving roughly
/// 30–50 lessons per level depending on the number of category units.
/// Parameterised so [PathGenerator] can accept a different value in tests.
const int kPathLevelBandSize = 500;

/// Number of levels generated from the core word list (6 × 500 = core 3 000).
const int kPathLevelCount = 6;

/// Maximum number of words in one lesson.
///
/// Units with fewer than this many words are merged into the next unit of the
/// same level (or into the Everyday unit) so every lesson is at full capacity.
const int kPathLessonSize = 10;

/// Diameter of a node circle in the winding path view, in logical pixels.
///
/// Used by [PathWindingView] to lay out nodes and by [PathLessonNode] to size
/// the outer [CircularProgressIndicator] ring.
const double kPathNodeSize = 60.0;

/// Unit key for the grammar-word unit at the start of Level 1.
const String kPathBasicsUnitKey = 'basics';

/// Unit key for the catch-all unit that holds words with no category.
const String kPathEverydayUnitKey = 'everyday';

/// Route name for the lesson flow screen.
const String kRouteLesson = 'lesson';

/// Route name for the learning-path overview screen.
///
/// Shows all 6 levels at once with a progress ring per level.  Reached from
/// the Learning Path section on the Learn tab via a map/overview icon button.
const String kRoutePathOverview = 'path-overview';

/// Human-readable names for each of the six path levels.
///
/// Keyed by level number (1–6).  Used by the overview screen heading and the
/// level section titles so the number is paired with a short descriptive name.
const Map<int, String> kPathLevelNames = {
  1: 'First Steps',
  2: 'Building Blocks',
  3: 'Everyday Life',
  4: 'Expanding Horizons',
  5: 'Advanced Fluency',
  6: 'Fluency',
};

/// Per-language accent colors for [LanguageCard] left-strip decorations.
///
/// Keys are BCP-47 language codes.  Missing keys (e.g. 'en') fall back to
/// [ColorScheme.primaryContainer] in the widget so the English card stays
/// neutral-emerald consistent with the app's primary color.
const Map<String, int> kLanguageAccentColorValues = {
  'de': 0xFFD4870A, // saffron
  'es': 0xFFCC3528, // vermilion
  'fr': 0xFF2457A0, // cobalt
  'it': 0xFF7B3FA0, // plum
  'nl': 0xFF3380BB, // sky blue
  'ja': 0xFFCE6A88, // sakura
};

/// POS tags that classify a word as a grammar / function word.
///
/// Words whose sole POS is one of these go into the Basics unit of Level 1
/// instead of a category or the Everyday unit.
const Set<String> kPathGrammarPos = {'prep', 'pron', 'art', 'conj', 'part'};

/// SharedPreferences key for the practice direction string.
const String kPrefPracticeDirection = 'practice_direction';

/// Show foreign word first, ask for English meaning (default).
const String kPracticeDirectionForeignFirst = 'foreign_first';

/// Show English meaning first, ask for the foreign word.
const String kPracticeDirectionEnFirst = 'en_first';

/// Default practice direction.
const String kPracticeDirectionDefault = kPracticeDirectionForeignFirst;

/// SharedPreferences key for the user's daily active-study minute target.
const String kPrefDailyMinuteGoal = 'daily_minute_goal';

/// Default active foreground study goal in minutes.
const int kDailyMinuteGoalDefault = 15;

/// Preset daily minute goals offered in Settings.
const List<int> kDailyMinuteGoalOptions = [5, 10, 15, 20, 30];

/// SharedPreferences key for the local calendar day currently being tracked.
const String kPrefDailyStudyDate = 'daily_study_date';

/// SharedPreferences key for active foreground study seconds on [kPrefDailyStudyDate].
const String kPrefDailyStudySeconds = 'daily_study_seconds';

/// SharedPreferences key for the daily-reminder enabled flag (bool).
const String kPrefReminderEnabled = 'reminder_enabled';

/// SharedPreferences key for the reminder hour (int, 0–23).
const String kPrefReminderHour = 'reminder_hour';

/// SharedPreferences key for the reminder minute (int, 0–59).
const String kPrefReminderMinute = 'reminder_minute';

/// Default reminder hour (20:00).
const int kPracticeReminderHourDefault = 20;

/// Default reminder minute.
const int kPracticeReminderMinuteDefault = 0;

/// Local-notification ID reserved for the daily practice reminder.
const int kPracticeNotificationId = 1001;

/// SharedPreferences key for debug clock offset in days (int, debug only).
const String kPrefDebugClockOffsetDays = 'debug_clock_offset_days';

// ── Kana learning ─────────────────────────────────────────────────────────────

/// SharedPreferences key for the "Show Japanese learning" toggle (bool).
///
/// When true the kana chart and trainer are visible on the Learn tab even
/// without an installed Japanese pack, so users can study the scripts
/// independently of the full dictionary.
const String kPrefShowJapanese = 'show_japanese_learning';

/// SharedPreferences key for the "Sound effects" toggle (bool).
///
/// When true the app plays a brief audio cue on correct and wrong answers
/// during flashcard practice.  Defaults to false so new users are not
/// surprised by sounds.
const String kPrefSoundEffects = 'sound_effects';
