// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Lexi Loom';

  @override
  String get navDictionary => 'Dictionary';

  @override
  String get navBrowse => 'A-Z';

  @override
  String get navCategories => 'Categories';

  @override
  String get navLearn => 'Learn';

  @override
  String get navSettings => 'Settings';

  @override
  String get learnMyVocab => 'My Vocabulary';

  @override
  String get learnPractice => 'Practice';

  @override
  String get learnJapanese => 'Japanese';

  @override
  String get learnJaPlaceholder => 'Japanese content is coming in Phase 2.';

  @override
  String get splashLoading => 'Loading…';

  @override
  String get splashErrorTitle => 'Could not open language packs';

  @override
  String get splashErrorBody =>
      'The app data could not be loaded. Please reinstall the app.';

  @override
  String get splashErrorSchemaTitle => 'Data format mismatch';

  @override
  String splashErrorSchemaBody(
    String packVersion,
    String minVersion,
    String maxVersion,
  ) {
    return 'The language pack format ($packVersion) is not supported by this version of the app (requires $minVersion–$maxVersion). Please update the app or reinstall the packs.';
  }

  @override
  String get splashRetry => 'Retry';

  @override
  String get splashErrorDebugMixedPacksTitle => 'Debug pack mismatch';

  @override
  String splashErrorDebugMixedPacksBody(String details) {
    return '$details';
  }

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsSectionDisplay => 'Display';

  @override
  String get settingsSectionLanguage => 'Language';

  @override
  String get settingsSectionVocabulary => 'Vocabulary';

  @override
  String get settingsUiLanguage => 'Interface language';

  @override
  String get settingsDictionaryLanguage => 'Dictionary language';

  @override
  String get settingsDictionaryLanguageHint =>
      'The language you look words up in';

  @override
  String get settingsTargetLanguages => 'Translation languages';

  @override
  String get settingsTargetLanguagesHint =>
      'Languages shown when you tap a word';

  @override
  String get settingsTargetLanguagesAtLeastOne =>
      'Select at least one translation language.';

  @override
  String get settingsVocabMode => 'Vocabulary mode';

  @override
  String get settingsVocabCore => 'Core 3 000';

  @override
  String get settingsVocabFull => 'Full dictionary';

  @override
  String get settingsTheme => 'Theme';

  @override
  String get settingsThemeSystem => 'System';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsFontSize => 'Font size';

  @override
  String get settingsFontSizeSmall => 'Small';

  @override
  String get settingsFontSizeLarge => 'Large';

  @override
  String get browseTitle => 'Browse';

  @override
  String get categoriesTitle => 'Categories';

  @override
  String get errorGeneric => 'Something went wrong.';

  @override
  String get tooltipSettings => 'Open settings';

  @override
  String get searchHint => 'Search words…';

  @override
  String get wordDetailSensesLabel => 'Senses';

  @override
  String get wordDetailExampleLabel => 'Example';

  @override
  String get wordDetailNoTranslation => 'No direct translation found';

  @override
  String get wordDetailNoDirectLabel => 'No direct translation';

  @override
  String get browseSelectDictLang => 'Dictionary language';

  @override
  String get settingsPackNotInstalled => '(not installed)';

  @override
  String get settingsPackNotInstalledLabel => '(pack not installed)';

  @override
  String get settingsFontSizeReset => 'Reset to default';

  @override
  String get errorGoBack => 'Go back';

  @override
  String get settingsSectionTts => 'Text-to-speech';

  @override
  String get settingsSpeechRate => 'Speech rate';

  @override
  String get settingsSpeechRateSlow => 'Slow';

  @override
  String get settingsSpeechRateFast => 'Fast';

  @override
  String get settingsSpeechRateReset => 'Reset speech rate';

  @override
  String get speechModelsTitle => 'Speech models';

  @override
  String get speechModelsSubtitle => 'Download offline speech models';

  @override
  String get speechModelNoOffline => 'No offline model available';

  @override
  String speechModelNotDownloaded(String size) {
    return '~$size · not downloaded';
  }

  @override
  String speechModelDownloading(int percent) {
    return 'Downloading… $percent%';
  }

  @override
  String get speechModelExtracting => 'Extracting…';

  @override
  String speechModelDiskUsage(String size) {
    return '$size on disk';
  }

  @override
  String get speechModelDownloaded => 'Downloaded';

  @override
  String get speechModelDownloadFailed => 'Download failed';

  @override
  String get speechModelDownload => 'Download model';

  @override
  String get speechModelCancel => 'Cancel download';

  @override
  String get speechModelDelete => 'Delete model';

  @override
  String get categoriesEmptyCategory => 'No words found in this category.';

  @override
  String ttsVoiceNotAvailable(String langCode) {
    return 'No voice installed for $langCode. Install it in Settings > Accessibility > Text-to-speech.';
  }

  @override
  String get navTranslate => 'Translate';

  @override
  String get translateTitle => 'Translate';

  @override
  String get translateBeta => 'Beta';

  @override
  String get translateSourceLang => 'Source language';

  @override
  String get translateAutoDetect => 'Auto-detect';

  @override
  String translateDetectedLanguage(String language) {
    return 'Detected: $language';
  }

  @override
  String get translateTargetLang => 'Target language';

  @override
  String get translateSearchLanguages => 'Search languages';

  @override
  String get translatePickerModelInstalled => 'Model installed';

  @override
  String get translatePickerModelNeedsDownload => 'Model needs download';

  @override
  String get translatePickerModelStatusUnavailable => 'Status unavailable';

  @override
  String get translateInputHint => 'Enter text to translate…';

  @override
  String get translateButton => 'Translate';

  @override
  String get translateCopy => 'Copy';

  @override
  String get translateCopied => 'Copied';

  @override
  String get translateResultActions => 'Translation actions';

  @override
  String get translateReverse => 'Reverse languages';

  @override
  String get translateClearResult => 'Clear result';

  @override
  String translateModelNotInstalled(String lang) {
    return 'Model for $lang is not installed';
  }

  @override
  String get translateDownload => 'Download';

  @override
  String get translateRetryDownload => 'Retry';

  @override
  String get translateModelDownloadFailed =>
      'Download failed. Check your connection or mobile-data setting, then retry.';

  @override
  String get translateModelDownloadTimedOut =>
      'The download timed out. Check your connection or mobile-data setting, then retry.';

  @override
  String get translateModelCheckFailed =>
      'Could not check installed models. Try again.';

  @override
  String get translateModelDownloadUnverified =>
      'Download finished, but the model is still unavailable. Check your connection and retry.';

  @override
  String get translateDownloading => 'Downloading…';

  @override
  String get translateCellularDownloadTitle =>
      'Allow model downloads over mobile data';

  @override
  String get translateCellularDownloadHint =>
      'Off by default. When enabled, downloads may use mobile data.';

  @override
  String translateHistory(int count) {
    return 'History ($count)';
  }

  @override
  String get translateHistoryClear => 'Clear history';

  @override
  String get translateHistoryEmpty => 'No translations yet.';

  @override
  String get translateNotAvailablePlatform =>
      'Translation is not available on this platform.';

  @override
  String get settingsSectionJapanese => 'Japanese';

  @override
  String get settingsJapaneseDisplay => 'Japanese text display';

  @override
  String get settingsJpRomaji => 'Romaji only';

  @override
  String get settingsJpKanaRomaji => 'Kana + romaji';

  @override
  String get settingsJpKanaKanji => 'Kana + kanji (full)';

  @override
  String get settingsScriptDisplay => 'Script display';

  @override
  String get settingsScriptNative => 'Native';

  @override
  String get scriptModeChange => 'Change script display';

  @override
  String get recallToday => 'Today';

  @override
  String get recallYesterday => 'Yesterday';

  @override
  String recallDaysAgo(int days) {
    return '${days}d ago';
  }

  @override
  String recallWeeksAgo(int weeks) {
    return '${weeks}w ago';
  }

  @override
  String recallSeenTimes(int count, String time) {
    return 'Seen $count× · $time';
  }

  @override
  String recallSaved(String time) {
    return 'Saved $time';
  }

  @override
  String recallReviewed(String time) {
    return 'Reviewed $time';
  }

  @override
  String get settingsScriptLatin => 'Latin';

  @override
  String get settingsScriptBoth => 'Both (Latin below)';

  @override
  String get navFavorites => 'Favorites';

  @override
  String get navHistory => 'History';

  @override
  String get favoritesEmpty =>
      'No starred words yet.\nTap the star on any word to save it here.';

  @override
  String get historyEmpty => 'No recently viewed words yet.';

  @override
  String get historyToday => 'Today';

  @override
  String get historyYesterday => 'Yesterday';

  @override
  String get historySearchHint => 'Search history';

  @override
  String get historySearchClear => 'Clear search';

  @override
  String get historySortTooltip => 'Sort';

  @override
  String get historySortNewest => 'Newest first';

  @override
  String get historySortOldest => 'Oldest first';

  @override
  String get historySortAlphabetical => 'A–Z';

  @override
  String get historyFilterAll => 'All';

  @override
  String get historyNoMatches => 'No matching entries.';

  @override
  String get historyDeletedSnackbar => 'Removed from history';

  @override
  String get settingsClearHistory => 'Clear history';

  @override
  String get settingsClearHistoryConfirm => 'Clear all history?';

  @override
  String get settingsClearHistoryConfirmBody =>
      'This will permanently delete all recently viewed words.';

  @override
  String get browseNoWords => 'No words found.';

  @override
  String browseNoResults(String query) {
    return 'No results for \"$query\"';
  }

  @override
  String get exploreWordOfTheDay => 'Word of the Day';

  @override
  String get exploreSurpriseMe => 'Surprise me';

  @override
  String exploreProgress(int explored, int total) {
    return '$explored of $total explored';
  }

  @override
  String get exploreSpeakWord => 'Speak word';

  @override
  String get exploreSaveWord => 'Save to vocabulary';

  @override
  String wordDetailNotFound(String text) {
    return 'No entry found for \"$text\"';
  }

  @override
  String wordDetailCouldNotLoad(String text) {
    return 'Could not load \"$text\"';
  }

  @override
  String get wordDetailPackUnavailable =>
      'The dictionary pack for this language is not installed.';

  @override
  String get relatedWordsSectionTitle => 'Related words';

  @override
  String get dialogCancel => 'Cancel';

  @override
  String get dialogClear => 'Clear';

  @override
  String get speechAllowOnline => 'Allow online speech recognition';

  @override
  String get speechOnlineNotice =>
      'Audio is sent to Google\'s servers when this is on.';

  @override
  String get micListeningOffline => 'OFFLINE';

  @override
  String get micListeningOnline => 'ONLINE';

  @override
  String get micUnavailableHint =>
      'Download an offline speech model in Settings → Speech models';

  @override
  String get translateSpeakSource => 'Speak input text';

  @override
  String get translateSpeakTarget => 'Speak translation';

  @override
  String get translateSlowSpeed => 'Slow speed';

  @override
  String get translateSlowSpeedOn => 'Slow speech on';

  @override
  String get translateSlowSpeedOff => 'Slow speech off';

  @override
  String vocabListSaved(int count, String name) {
    return 'Added $count words to “$name”';
  }

  @override
  String vocabListAlreadySaved(int count, String name) {
    return '“$name” is already saved · $count words';
  }

  @override
  String exampleSentenceSource(String language) {
    return 'Example · $language';
  }

  @override
  String exampleSentenceTranslation(String language) {
    return 'Translation · $language';
  }

  @override
  String exampleSentenceSpeak(String language) {
    return 'Speak example in $language';
  }

  @override
  String translateNoVoice(String language) {
    return 'No voice installed for $language';
  }

  @override
  String get translateMicInput => 'Dictate input';

  @override
  String get navVocab => 'Vocab';

  @override
  String get vocabTitle => 'Vocabulary';

  @override
  String get vocabEmpty => 'No words saved yet.';

  @override
  String get vocabEmptyHint =>
      'Open any non-English word and tap “Add to vocabulary”.';

  @override
  String get vocabAddButton => 'Add to vocabulary';

  @override
  String get vocabAddThisSense => 'Add this meaning';

  @override
  String get vocabAdded => 'Added to vocabulary';

  @override
  String get vocabRemoved => 'Removed from vocabulary';

  @override
  String get vocabUndo => 'Undo';

  @override
  String get vocabFilterAll => 'All';

  @override
  String get vocabCategoryAll => 'All categories';

  @override
  String get vocabCategoryUncategorized => 'Uncategorized';

  @override
  String get vocabSearchHint => 'Search vocabulary';

  @override
  String get vocabTransferActions => 'Vocabulary file actions';

  @override
  String get vocabExport => 'Export vocabulary';

  @override
  String get vocabImport => 'Import vocabulary';

  @override
  String get vocabExportEmpty => 'Add vocabulary before exporting.';

  @override
  String get vocabExportFailed =>
      'Could not share the vocabulary file. Please try again.';

  @override
  String get vocabImportInvalid =>
      'That file is not a valid Lexi Loom vocabulary file.';

  @override
  String get vocabImportFailed =>
      'Could not import the vocabulary file. Please try again.';

  @override
  String vocabImportSummary(
    int imported,
    int duplicates,
    int invalid,
    int missing,
  ) {
    return '$imported imported · $duplicates already saved · $invalid invalid · $missing without installed pack';
  }

  @override
  String get vocabDeletedSnackbar => 'Deleted';

  @override
  String get vocabAlreadyAdded => 'Already in vocabulary';

  @override
  String vocabStatsTotal(int count) {
    return 'Total: $count';
  }

  @override
  String vocabStatsDueToday(int count) {
    return 'Due: $count';
  }

  @override
  String vocabStatsMastered(int count) {
    return 'Mastered: $count';
  }

  @override
  String get vocabFilterMastered => 'Mastered';

  @override
  String vocabPracticeButton(int count) {
    return 'Practice ($count due)';
  }

  @override
  String get vocabResetMasteredTooltip => 'Reset mastered entries to unlearned';

  @override
  String get vocabResetMasteredTitle => 'Reset mastered entries?';

  @override
  String get vocabResetMasteredBody =>
      'This will move all mastered entries back to unlearned so they appear in practice sessions again.';

  @override
  String get vocabResetMasteredConfirm => 'Reset';

  @override
  String get cancel => 'Cancel';

  @override
  String get vocabAddToList => 'Add to list';

  @override
  String get vocabAddToListTitle => 'Add to list';

  @override
  String get vocabAddToListDone => 'Done';

  @override
  String get vocabNewList => 'New list';

  @override
  String get vocabListNameHint => 'List name';

  @override
  String get vocabCreateList => 'Create';

  @override
  String get vocabListRename => 'Rename';

  @override
  String get vocabListDelete => 'Delete';

  @override
  String vocabListDeleteTitle(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String get vocabListDeleteBody => 'Your saved words will not be deleted.';

  @override
  String get vocabMyLists => 'My lists';

  @override
  String vocabListSelected(int count) {
    return '$count selected';
  }

  @override
  String get practiceStartFrom => 'Practice from';

  @override
  String get practiceFromAll => 'All my vocabulary';

  @override
  String practiceSummaryListFilter(String name) {
    return 'List: $name';
  }

  @override
  String get learnMyLists => 'My Lists';

  @override
  String learnListWords(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count words',
      one: '1 word',
    );
    return '$_temp0';
  }

  @override
  String learnListDue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count due',
      one: '1 due',
      zero: 'all done',
    );
    return '$_temp0';
  }

  @override
  String get practiceStartTitle => 'Start Practice';

  @override
  String get practiceStartButton => 'Start';

  @override
  String get practiceStartChoiceDisabledHint =>
      'Multiple choice needs at least 4 saved words.';

  @override
  String get practiceTitle => 'Practice';

  @override
  String get practiceEmptySession => 'Nothing due today';

  @override
  String get practiceEmptySessionHint =>
      'Come back tomorrow, or add more words to your vocabulary.';

  @override
  String get practiceChoiceFallbackBanner =>
      'Multiple-choice needs at least 4 saved words — using flashcard mode instead.';

  @override
  String practiceProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String get practiceCorrect => 'Correct';

  @override
  String get practiceWrong => 'Wrong';

  @override
  String get practiceAgain => 'Again';

  @override
  String get practiceGotIt => 'Got it';

  @override
  String get practiceReveal => 'Reveal';

  @override
  String get practiceNext => 'Next';

  @override
  String get practiceCheck => 'Check';

  @override
  String get practiceResultCorrect => 'Correct!';

  @override
  String get practiceResultClose => 'Almost right!';

  @override
  String get practiceResultWrong => 'Incorrect';

  @override
  String practiceResultExpected(String word) {
    return 'Expected: $word';
  }

  @override
  String get practiceTypingHint => 'Type your answer';

  @override
  String get practiceChoiceWhatMeans => 'What does this mean?';

  @override
  String get practiceChoiceHowSay => 'How do you say this?';

  @override
  String get practiceSummaryTitle => 'Session Complete';

  @override
  String practiceSummaryCorrect(int count) {
    return 'Correct: $count';
  }

  @override
  String practiceSummaryClose(int count) {
    return 'Almost right: $count';
  }

  @override
  String practiceSummaryWrong(int count) {
    return 'Wrong: $count';
  }

  @override
  String practiceSummaryMastered(int count) {
    return 'Mastered this session: $count';
  }

  @override
  String get practiceSummaryDone => 'Done';

  @override
  String get settingsSoundEffects => 'Sound effects';

  @override
  String get settingsSoundEffectsHint =>
      'Play sounds on correct and wrong answers';

  @override
  String get settingsSectionPractice => 'Practice';

  @override
  String get settingsPracticeCap => 'Cards per session';

  @override
  String get settingsPracticeMode => 'Practice mode';

  @override
  String get settingsPracticeDirection => 'Direction';

  @override
  String get settingsPracticeModeFlashcard => 'Flashcard';

  @override
  String get settingsPracticeModeChoice => 'Multiple choice';

  @override
  String get settingsPracticeModeTyping => 'Typing';

  @override
  String get settingsPracticeModeMixed => 'Mixed';

  @override
  String get settingsWordDisplay => 'Word and definition';

  @override
  String get settingsWordDisplayHint =>
      'Applies to the learning path, flashcards and My Vocabulary.';

  @override
  String get settingsWordDisplayPair => 'Word + Definition';

  @override
  String get settingsWordDisplayFocused => 'Word / Definition';

  @override
  String get settingsPracticeModeDictation => 'Dictation';

  @override
  String get practiceDictationHint => 'Type what you hear';

  @override
  String get practiceDictationReplay => 'Replay';

  @override
  String get practiceDictationSlow => 'Slow';

  @override
  String get settingsPracticeDirectionForeign => 'Foreign → English';

  @override
  String get settingsPracticeDirectionEn => 'English → Foreign';

  @override
  String get settingsReminderEnabled => 'Daily practice reminder';

  @override
  String get settingsReminderTime => 'Reminder time';

  @override
  String get settingsSectionReminder => 'Daily study reminder';

  @override
  String get settingsReminderHint =>
      'A gentle invitation to study, once a day.';

  @override
  String get settingsReminderTimeDisabledHint =>
      'Choose a time now; it starts after reminders are enabled.';

  @override
  String get settingsReminderDenied =>
      'Notifications are not enabled. Your reminder remains off.';

  @override
  String get settingsReminderFailed =>
      'The reminder could not be updated. Please try again.';

  @override
  String get settingsDailyGoal => 'Daily study goal';

  @override
  String settingsDailyGoalMinutes(int minutes) {
    return '$minutes minutes';
  }

  @override
  String get settingsDailyGoalHint =>
      'Counts only active time while Lexi Loom is in the foreground.';

  @override
  String dailyStudyProgress(int minutes, int goal) {
    return '$minutes / $goal min';
  }

  @override
  String dailyStudyGoalMet(int minutes, int goal) {
    return '$minutes / $goal min · Goal met';
  }

  @override
  String get settingsDeveloper => 'Developer';

  @override
  String get settingsAdvanceClock => 'Advance practice clock by 1 day';

  @override
  String settingsClockOffset(int days) {
    return 'Clock offset: $days day(s)';
  }

  @override
  String get learnPath => 'Learning Path';

  @override
  String get learnPathContinue => 'Continue';

  @override
  String get learnPathAllDone => 'All done!';

  @override
  String learnPathLevel(int level) {
    return 'Level $level';
  }

  @override
  String learnPathLessonProgress(int done, int total) {
    return '$done/$total lessons';
  }

  @override
  String learnPathLesson(int n) {
    return 'Lesson $n';
  }

  @override
  String get learnPathNoData =>
      'The language pack for this language doesn\'t have enough vocabulary data to build a learning path yet.';

  @override
  String get learnPathToggleList => 'Show as list';

  @override
  String get learnPathToggleWinding => 'Show as path';

  @override
  String learnPathShowAll(int total) {
    return 'Show all $total lessons';
  }

  @override
  String get learnPathShowFewer => 'Show fewer';

  @override
  String learnPathUnitTitle(String levelName, String unitName) {
    return '$levelName — $unitName';
  }

  @override
  String learnPathUnitContext(int lessonCount, int wordCount, String preview) {
    return '$lessonCount lessons · $wordCount words · $preview';
  }

  @override
  String get lessonNextWord => 'Next';

  @override
  String get lessonCardFlipHint => 'Tap card to flip';

  @override
  String get lessonMarkWordLearned => 'Mark as learned';

  @override
  String get lessonWordLearned => 'Learned';

  @override
  String get lessonSavingWord => 'Saving…';

  @override
  String lessonMarkLearnedFailed(String error) {
    return 'Could not save word: $error';
  }

  @override
  String get lessonStartQuiz => 'Start Quiz';

  @override
  String get lessonNext => 'Next';

  @override
  String get lessonExitTitle => 'Exit lesson?';

  @override
  String get lessonExitBody =>
      'Your progress in this lesson will not be saved.';

  @override
  String get lessonExitConfirm => 'Exit';

  @override
  String get lessonExitCancel => 'Keep going';

  @override
  String lessonScore(int correct, int total) {
    return '$correct / $total correct';
  }

  @override
  String lessonSaveWords(int n) {
    return 'Save $n words to vocabulary';
  }

  @override
  String get lessonDone => 'Done';

  @override
  String get settingsAbout => 'About & Legal';

  @override
  String get aboutTitle => 'About Lexi Loom';

  @override
  String aboutVersion(String version) {
    return 'Version $version';
  }

  @override
  String get aboutDataSources => 'Data sources';

  @override
  String get aboutWiktionaryLabel => 'Dictionary data';

  @override
  String get aboutWiktionaryDetail =>
      'Wiktionary (CC BY-SA 4.0) via kaikki.org';

  @override
  String get aboutTatoebaLabel => 'Example sentences';

  @override
  String get aboutTatoebaDetail => 'Tatoeba (CC BY 2.0 FR)';

  @override
  String get aboutFrequencyLabel => 'Word frequency data';

  @override
  String get aboutFrequencyDetail =>
      'hermitdave/FrequencyWords via OpenSubtitles (CC BY-SA 4.0)';

  @override
  String get aboutPrivacy => 'Privacy';

  @override
  String get aboutPrivacyDetail =>
      'All dictionary data is stored locally on your device. No personal data is collected or transmitted to external servers. If you enable online speech recognition in Settings, audio is sent to your device\'\'s platform speech service (e.g. Google) and is subject to that service\'\'s privacy policy.';

  @override
  String get aboutLicenses => 'Open source licenses';

  @override
  String get aboutLicensesSubtitle => 'Packages used in this app';

  @override
  String get settingsShowJapaneseLearning => 'Show Japanese learning';

  @override
  String get settingsShowJapaneseLearningHint =>
      'Show kana chart and trainer without installing the Japanese pack';

  @override
  String get kanaChartTitle => 'Kana chart';

  @override
  String get kanaChartSubtitle => 'Hiragana and katakana reference';

  @override
  String get kanaChartHiragana => 'Hiragana';

  @override
  String get kanaChartKatakana => 'Katakana';

  @override
  String get kanaTypeBasic => 'Basic';

  @override
  String get kanaTypeVoiced => 'Voiced (dakuten)';

  @override
  String get kanaTypeSemivoiced => 'Semi-voiced (handakuten)';

  @override
  String get kanaTypeCombined => 'Combined (youon)';

  @override
  String get kanaDetailSpeak => 'Speak';

  @override
  String get kanaDetailHintLabel => 'Memory hint';

  @override
  String get kanaDetailConfusedLabel => 'Often confused with';

  @override
  String get kanaDetailReviewGenerated =>
      'Hint is generated — not yet reviewed';

  @override
  String get kanaTrainerTitle => 'Kana Trainer';

  @override
  String get kanaTrainerSubtitle => 'Practice hiragana and katakana';

  @override
  String get kanaTrainerModeLabel => 'Mode';

  @override
  String get kanaTrainerTyping => 'Typing';

  @override
  String get kanaTrainerChoice => 'Choice';

  @override
  String get kanaTrainerScriptLabel => 'Script';

  @override
  String get kanaTrainerBoth => 'Both';

  @override
  String get kanaTrainerWeakOnly => 'Weak characters only';

  @override
  String get kanaTrainerWeakOnlyHint =>
      'Focus on characters you get wrong most often';

  @override
  String get kanaTrainerSessionLengthLabel => 'Session length';

  @override
  String kanaTrainerSessionCards(int count) {
    return '$count cards';
  }

  @override
  String get kanaTrainerSessionAll => 'All';

  @override
  String get kanaTrainerStart => 'Start';

  @override
  String get kanaTrainerTypingHint => 'Type romaji…';

  @override
  String get kanaTrainerCheck => 'Check';

  @override
  String get kanaTrainerCorrectBanner => 'Correct!';

  @override
  String get kanaTrainerWrongBanner => 'Wrong';

  @override
  String kanaTrainerExpected(String romaji) {
    return 'Correct: $romaji';
  }

  @override
  String get kanaTrainerNext => 'Next';

  @override
  String kanaTrainerProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String kanaTrainerWhichCharacter(String romaji) {
    return 'Which character reads as $romaji?';
  }

  @override
  String get kanaTrainerSummaryTitle => 'Session complete';

  @override
  String kanaTrainerScore(int correct, int total) {
    return '$correct / $total correct';
  }

  @override
  String get kanaTrainerPracticeAgain => 'Practice again';

  @override
  String get kanaTrainerDone => 'Done';

  @override
  String get exploreShelfMostCommon => 'Most Common';

  @override
  String get exploreShelfCategories => 'By Category';

  @override
  String get exploreShelfRecent => 'Recently Viewed';

  @override
  String get exploreShelfRecentEmpty => 'No words viewed yet.';

  @override
  String get exploreShelfSaved => 'Saved';

  @override
  String get exploreShelfSavedEmpty => 'No words saved yet.';

  @override
  String get exploreSeeAll => 'See all';

  @override
  String exploreLevelLabel(int level) {
    return 'Level $level';
  }

  @override
  String get navExplore => 'Explore';

  @override
  String get learnPathModeGuided => 'Guided';

  @override
  String get learnPathModeFree => 'Free';

  @override
  String get learnPathViewAllLevels => 'View all levels';

  @override
  String get learnPathNotInstalled =>
      'Install a language pack to unlock the learning path.';

  @override
  String get learnTranslationLists => 'Translation Lists';

  @override
  String get learnGuidedLists => 'Guided Lists';

  @override
  String get learnGuidedListsEmpty =>
      'Save a unit or category from the path to see it here.';

  @override
  String get learnNewCard => 'New card';

  @override
  String get learnAddCustomCard => 'Add custom card';

  @override
  String get customCardTitle => 'Create custom card';

  @override
  String customCardTargetListName(String language) {
    return '→ $language';
  }

  @override
  String get customCardSourceLanguage => 'Known / source language';

  @override
  String get customCardTargetLanguage => 'Target language';

  @override
  String get customCardRequiredHint => 'Fields marked * are required.';

  @override
  String get customCardSourceWord => 'Word in known language';

  @override
  String get customCardTargetWord => 'Word in target language';

  @override
  String get customCardCategory => 'Category (optional)';

  @override
  String get customCardDefinition => 'Definition (optional)';

  @override
  String get customCardWordType => 'Word type (optional)';

  @override
  String get customCardExampleSentence => 'Example sentence (optional)';

  @override
  String get customCardSave => 'Save card';

  @override
  String get customCardRequired => 'This field is required.';

  @override
  String get customCardLanguagesMustDiffer => 'Choose two different languages.';

  @override
  String get customCardSaved => 'Custom card saved';

  @override
  String get customCardSaveError =>
      'Couldn\'t save the card. Please try again.';

  @override
  String learnListProgress(int learned, int total) {
    return '$learned / $total learned';
  }

  @override
  String get pathOverviewTitle => 'Path Overview';

  @override
  String pathOverviewLevel(int level, String name) {
    return 'Level $level: $name';
  }

  @override
  String pathOverviewProgress(int learned, int total) {
    return '$learned / $total words';
  }
}
