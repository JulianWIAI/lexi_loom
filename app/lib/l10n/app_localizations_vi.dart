// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AppLocalizationsVi extends AppLocalizations {
  AppLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get appTitle => 'Lexi Loom';

  @override
  String get navDictionary => 'Từ điển';

  @override
  String get navBrowse => 'Tra cứu';

  @override
  String get navCategories => 'Danh mục';

  @override
  String get navLearn => 'Học';

  @override
  String get navSettings => 'Cài đặt';

  @override
  String get learnMyVocab => 'Từ vựng của tôi';

  @override
  String get learnPractice => 'Luyện tập';

  @override
  String get learnJapanese => 'Japanese';

  @override
  String get learnJaPlaceholder => 'Japanese content is coming in Phase 2.';

  @override
  String get splashLoading => 'Đang tải…';

  @override
  String get splashErrorTitle => 'Không thể mở gói ngôn ngữ';

  @override
  String get splashErrorBody =>
      'Không thể tải dữ liệu ứng dụng. Vui lòng cài đặt lại ứng dụng.';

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
  String get splashRetry => 'Thử lại';

  @override
  String get splashErrorDebugMixedPacksTitle => 'Debug pack mismatch';

  @override
  String splashErrorDebugMixedPacksBody(String details) {
    return '$details';
  }

  @override
  String get settingsTitle => 'Cài đặt';

  @override
  String get settingsSectionDisplay => 'Hiển thị';

  @override
  String get settingsSectionLanguage => 'Ngôn ngữ';

  @override
  String get settingsSectionVocabulary => 'Từ vựng';

  @override
  String get settingsUiLanguage => 'Ngôn ngữ giao diện';

  @override
  String get settingsDictionaryLanguage => 'Ngôn ngữ từ điển';

  @override
  String get settingsDictionaryLanguageHint => 'Ngôn ngữ dùng để tra từ';

  @override
  String get settingsTargetLanguages => 'Ngôn ngữ dịch';

  @override
  String get settingsTargetLanguagesHint =>
      'Ngôn ngữ hiển thị khi bạn chọn một từ';

  @override
  String get settingsTargetLanguagesAtLeastOne =>
      'Hãy chọn ít nhất một ngôn ngữ dịch.';

  @override
  String get settingsVocabMode => 'Chế độ từ vựng';

  @override
  String get settingsVocabCore => '3.000 từ cốt lõi';

  @override
  String get settingsVocabFull => 'Toàn bộ từ điển';

  @override
  String get settingsTheme => 'Giao diện';

  @override
  String get settingsThemeSystem => 'Theo hệ thống';

  @override
  String get settingsThemeLight => 'Sáng';

  @override
  String get settingsThemeDark => 'Tối';

  @override
  String get settingsFontSize => 'Cỡ chữ';

  @override
  String get settingsFontSizeSmall => 'Nhỏ';

  @override
  String get settingsFontSizeLarge => 'Lớn';

  @override
  String get browseTitle => 'Tra cứu';

  @override
  String get categoriesTitle => 'Danh mục';

  @override
  String get errorGeneric => 'Something went wrong.';

  @override
  String get tooltipSettings => 'Mở cài đặt';

  @override
  String get searchHint => 'Tìm từ…';

  @override
  String get wordDetailSensesLabel => 'Nghĩa';

  @override
  String get wordDetailExampleLabel => 'Ví dụ';

  @override
  String get wordDetailNoTranslation => 'Không tìm thấy bản dịch trực tiếp';

  @override
  String get wordDetailNoDirectLabel => 'Không có bản dịch trực tiếp';

  @override
  String get browseSelectDictLang => 'Ngôn ngữ từ điển';

  @override
  String get settingsPackNotInstalled => '(not installed)';

  @override
  String get settingsPackNotInstalledLabel => '(pack not installed)';

  @override
  String get settingsFontSizeReset => 'Đặt lại mặc định';

  @override
  String get errorGoBack => 'Go back';

  @override
  String get settingsSectionTts => 'Chuyển văn bản thành giọng nói';

  @override
  String get settingsSpeechRate => 'Tốc độ đọc';

  @override
  String get settingsSpeechRateSlow => 'Chậm';

  @override
  String get settingsSpeechRateFast => 'Nhanh';

  @override
  String get settingsSpeechRateReset => 'Đặt lại tốc độ đọc';

  @override
  String get speechModelsTitle => 'Mô hình giọng nói';

  @override
  String get speechModelsSubtitle => 'Tải mô hình giọng nói ngoại tuyến';

  @override
  String get speechModelNoOffline => 'Không có mô hình ngoại tuyến';

  @override
  String speechModelNotDownloaded(String size) {
    return 'Khoảng $size · chưa tải';
  }

  @override
  String speechModelDownloading(int percent) {
    return 'Đang tải… $percent%';
  }

  @override
  String get speechModelExtracting => 'Đang giải nén…';

  @override
  String speechModelDiskUsage(String size) {
    return 'Dung lượng $size';
  }

  @override
  String get speechModelDownloaded => 'Đã tải';

  @override
  String get speechModelDownloadFailed => 'Tải xuống thất bại';

  @override
  String get speechModelDownload => 'Tải mô hình';

  @override
  String get speechModelCancel => 'Hủy tải xuống';

  @override
  String get speechModelDelete => 'Xóa mô hình';

  @override
  String get categoriesEmptyCategory => 'Không tìm thấy từ trong danh mục này.';

  @override
  String ttsVoiceNotAvailable(String langCode) {
    return 'No voice installed for $langCode. Install it in Settings > Accessibility > Text-to-speech.';
  }

  @override
  String get navTranslate => 'Dịch';

  @override
  String get translateTitle => 'Dịch';

  @override
  String get translateBeta => 'Bản beta';

  @override
  String get translateSourceLang => 'Ngôn ngữ nguồn';

  @override
  String get translateAutoDetect => 'Tự động nhận diện';

  @override
  String translateDetectedLanguage(String language) {
    return 'Detected: $language';
  }

  @override
  String get translateTargetLang => 'Ngôn ngữ đích';

  @override
  String get translateSearchLanguages => 'Tìm ngôn ngữ';

  @override
  String get translatePickerModelInstalled => 'Đã cài mô hình';

  @override
  String get translatePickerModelNeedsDownload => 'Cần tải mô hình';

  @override
  String get translatePickerModelStatusUnavailable => 'Không có trạng thái';

  @override
  String get translateInputHint => 'Nhập văn bản cần dịch…';

  @override
  String get translateButton => 'Dịch';

  @override
  String get translateCopy => 'Sao chép';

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
  String get translateDownload => 'Tải xuống';

  @override
  String get translateRetryDownload => 'Thử lại';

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
  String get translateDownloading => 'Đang tải…';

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
  String get translateHistoryClear => 'Xóa lịch sử';

  @override
  String get translateHistoryEmpty => 'Chưa có bản dịch nào.';

  @override
  String get translateNotAvailablePlatform =>
      'Tính năng dịch không khả dụng trên nền tảng này.';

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
  String get settingsScriptDisplay => 'Cách hiển thị chữ';

  @override
  String get settingsScriptNative => 'Chữ bản ngữ';

  @override
  String get scriptModeChange => 'Thay đổi hiển thị chữ';

  @override
  String get recallToday => 'Hôm nay';

  @override
  String get recallYesterday => 'Hôm qua';

  @override
  String recallDaysAgo(int days) {
    return '$days ngày trước';
  }

  @override
  String recallWeeksAgo(int weeks) {
    return '$weeks tuần trước';
  }

  @override
  String recallSeenTimes(int count, String time) {
    return 'Đã xem $count lần · $time';
  }

  @override
  String recallSaved(String time) {
    return 'Đã lưu $time';
  }

  @override
  String recallReviewed(String time) {
    return 'Đã ôn $time';
  }

  @override
  String get settingsScriptLatin => 'Chữ Latinh';

  @override
  String get settingsScriptBoth => 'Cả hai (Latinh bên dưới)';

  @override
  String get navFavorites => 'Yêu thích';

  @override
  String get navHistory => 'Lịch sử';

  @override
  String get favoritesEmpty =>
      'Chưa có từ yêu thích.\nNhấn vào biểu tượng sao để lưu từ tại đây.';

  @override
  String get historyEmpty => 'Chưa có từ nào được xem gần đây.';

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
  String get historyDeletedSnackbar => 'Đã xóa khỏi lịch sử';

  @override
  String get settingsClearHistory => 'Xóa lịch sử';

  @override
  String get settingsClearHistoryConfirm => 'Xóa toàn bộ lịch sử?';

  @override
  String get settingsClearHistoryConfirmBody =>
      'This will permanently delete all recently viewed words.';

  @override
  String get browseNoWords => 'Không tìm thấy từ.';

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
  String get dialogCancel => 'Hủy';

  @override
  String get dialogClear => 'Xóa';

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
  String get translateSpeakSource => 'Đọc văn bản đầu vào';

  @override
  String get translateSpeakTarget => 'Đọc bản dịch';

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
  String get navVocab => 'Từ vựng';

  @override
  String get vocabTitle => 'Từ vựng';

  @override
  String get vocabEmpty => 'Chưa lưu từ nào.';

  @override
  String get vocabEmptyHint =>
      'Open any non-English word and tap “Add to vocabulary”.';

  @override
  String get vocabAddButton => 'Thêm vào từ vựng';

  @override
  String get vocabAddThisSense => 'Add this meaning';

  @override
  String get vocabAdded => 'Đã thêm vào từ vựng';

  @override
  String get vocabRemoved => 'Đã xóa khỏi từ vựng';

  @override
  String get vocabUndo => 'Hoàn tác';

  @override
  String get vocabFilterAll => 'All';

  @override
  String get vocabCategoryAll => 'All categories';

  @override
  String get vocabCategoryUncategorized => 'Uncategorized';

  @override
  String get vocabSearchHint => 'Tìm từ vựng';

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
  String get cancel => 'Hủy';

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
  String get practiceStartTitle => 'Bắt đầu luyện tập';

  @override
  String get practiceStartButton => 'Bắt đầu';

  @override
  String get practiceStartChoiceDisabledHint =>
      'Multiple choice needs at least 4 saved words.';

  @override
  String get practiceTitle => 'Luyện tập';

  @override
  String get practiceEmptySession => 'Hôm nay không có từ cần ôn';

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
  String get practiceCorrect => 'Đúng';

  @override
  String get practiceWrong => 'Sai';

  @override
  String get practiceAgain => 'Lại';

  @override
  String get practiceGotIt => 'Đã nhớ';

  @override
  String get practiceReveal => 'Hiện đáp án';

  @override
  String get practiceNext => 'Tiếp';

  @override
  String get practiceCheck => 'Kiểm tra';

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
  String get practiceSummaryTitle => 'Hoàn thành phiên học';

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
  String get practiceSummaryDone => 'Xong';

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
  String get learnPath => 'Lộ trình học';

  @override
  String get learnPathContinue => 'Tiếp tục';

  @override
  String get learnPathAllDone => 'Đã hoàn thành!';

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
  String get lessonNextWord => 'Tiếp theo';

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
  String get lessonStartQuiz => 'Bắt đầu bài kiểm tra';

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
  String get lessonDone => 'Xong';

  @override
  String get settingsAbout => 'Giới thiệu và pháp lý';

  @override
  String get aboutTitle => 'Giới thiệu Lexi Loom';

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
      'Wiktionary (CC BY-SA 3.0) via kaikki.org';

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
  String get aboutPrivacy => 'Quyền riêng tư';

  @override
  String get aboutPrivacyDetail =>
      'All dictionary data is stored locally on your device. No personal data is collected or transmitted to external servers. If you enable online speech recognition in Settings, audio is sent to your device\'\'s platform speech service (e.g. Google) and is subject to that service\'\'s privacy policy.';

  @override
  String get aboutLicenses => 'Giấy phép mã nguồn mở';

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
  String get navExplore => 'Khám phá';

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
