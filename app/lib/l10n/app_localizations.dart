import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ko.dart';
import 'app_localizations_ru.dart';
import 'app_localizations_vi.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ko'),
    Locale('ru'),
    Locale('vi'),
    Locale('zh'),
  ];

  /// The name of the application shown in the title bar and about screen.
  ///
  /// In en, this message translates to:
  /// **'Lexi Loom'**
  String get appTitle;

  /// Bottom navigation / rail label for the Dictionary tab (Browse + Categories + History).
  ///
  /// In en, this message translates to:
  /// **'Dictionary'**
  String get navDictionary;

  /// Segmented button label for the A-Z browse sub-screen inside the Dictionary tab.
  ///
  /// In en, this message translates to:
  /// **'A-Z'**
  String get navBrowse;

  /// Segmented button label for the Categories sub-screen inside the Dictionary tab.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get navCategories;

  /// Bottom navigation / rail label for the Learn tab (vocabulary, practice).
  ///
  /// In en, this message translates to:
  /// **'Learn'**
  String get navLearn;

  /// Bottom navigation / rail label for the Settings tab.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// Section heading on the Learn screen for the user's saved words.
  ///
  /// In en, this message translates to:
  /// **'My Vocabulary'**
  String get learnMyVocab;

  /// Section heading on the Learn screen for practice modes.
  ///
  /// In en, this message translates to:
  /// **'Practice'**
  String get learnPractice;

  /// Section heading on the Learn screen for Japanese content (shown only when the Japanese pack is installed).
  ///
  /// In en, this message translates to:
  /// **'Japanese'**
  String get learnJapanese;

  /// Placeholder text for the Japanese section on the Learn screen.
  ///
  /// In en, this message translates to:
  /// **'Japanese content is coming in Phase 2.'**
  String get learnJaPlaceholder;

  /// Status text shown on the splash screen while packs are being initialised.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get splashLoading;

  /// Heading shown on the splash error screen when pack initialisation fails.
  ///
  /// In en, this message translates to:
  /// **'Could not open language packs'**
  String get splashErrorTitle;

  /// Detail text shown below the splash error heading.
  ///
  /// In en, this message translates to:
  /// **'The app data could not be loaded. Please reinstall the app.'**
  String get splashErrorBody;

  /// Heading shown when the pack schema_version is outside the supported range.
  ///
  /// In en, this message translates to:
  /// **'Data format mismatch'**
  String get splashErrorSchemaTitle;

  /// Detail text explaining a schema-version mismatch.
  ///
  /// In en, this message translates to:
  /// **'The language pack format ({packVersion}) is not supported by this version of the app (requires {minVersion}–{maxVersion}). Please update the app or reinstall the packs.'**
  String splashErrorSchemaBody(
    String packVersion,
    String minVersion,
    String maxVersion,
  );

  /// Button label that retries pack initialisation after an error.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get splashRetry;

  /// Splash error title when debug folder has packs but no base_app.db.
  ///
  /// In en, this message translates to:
  /// **'Debug pack mismatch'**
  String get splashErrorDebugMixedPacksTitle;

  /// Detail body for the debug pack mismatch error. Shows the technical reason from DebugMixedPacksException.
  ///
  /// In en, this message translates to:
  /// **'{details}'**
  String splashErrorDebugMixedPacksBody(String details);

  /// AppBar title for the Settings screen.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// Section header for display-related settings (theme, font size).
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get settingsSectionDisplay;

  /// Section header for language-related settings.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsSectionLanguage;

  /// Section header for vocabulary-related settings (mode).
  ///
  /// In en, this message translates to:
  /// **'Vocabulary'**
  String get settingsSectionVocabulary;

  /// Label for the UI language picker.
  ///
  /// In en, this message translates to:
  /// **'Interface language'**
  String get settingsUiLanguage;

  /// Label for the dictionary language selector. This is the language the user looks words up in.
  ///
  /// In en, this message translates to:
  /// **'Dictionary language'**
  String get settingsDictionaryLanguage;

  /// Help text shown below the dictionary language selector.
  ///
  /// In en, this message translates to:
  /// **'The language you look words up in'**
  String get settingsDictionaryLanguageHint;

  /// Label for the target-language multi-select. These are the languages shown on the word detail screen.
  ///
  /// In en, this message translates to:
  /// **'Translation languages'**
  String get settingsTargetLanguages;

  /// Help text shown below the target-language selector.
  ///
  /// In en, this message translates to:
  /// **'Languages shown when you tap a word'**
  String get settingsTargetLanguagesHint;

  /// Validation message shown when the user deselects all target languages.
  ///
  /// In en, this message translates to:
  /// **'Select at least one translation language.'**
  String get settingsTargetLanguagesAtLeastOne;

  /// Label for the Core 3000 / Full vocabulary toggle.
  ///
  /// In en, this message translates to:
  /// **'Vocabulary mode'**
  String get settingsVocabMode;

  /// Label for the Core 3000 vocabulary mode option.
  ///
  /// In en, this message translates to:
  /// **'Core 3 000'**
  String get settingsVocabCore;

  /// Label for the Full vocabulary mode option.
  ///
  /// In en, this message translates to:
  /// **'Full dictionary'**
  String get settingsVocabFull;

  /// Label for the theme selector.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsTheme;

  /// Theme option that follows the OS light/dark setting.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsThemeSystem;

  /// Light theme option.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsThemeLight;

  /// Dark theme option.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsThemeDark;

  /// Label for the font-size slider.
  ///
  /// In en, this message translates to:
  /// **'Font size'**
  String get settingsFontSize;

  /// Small end label for the font-size slider.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get settingsFontSizeSmall;

  /// Large end label for the font-size slider.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get settingsFontSizeLarge;

  /// AppBar title for the A-Z browse screen.
  ///
  /// In en, this message translates to:
  /// **'Browse'**
  String get browseTitle;

  /// AppBar title for the Categories screen.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get categoriesTitle;

  /// Generic error fallback text.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong.'**
  String get errorGeneric;

  /// Tooltip for the settings icon button in the top bar.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get tooltipSettings;

  /// Placeholder text in the Browse screen search field.
  ///
  /// In en, this message translates to:
  /// **'Search words…'**
  String get searchHint;

  /// Label above the sense-chip bar on the word detail screen.
  ///
  /// In en, this message translates to:
  /// **'Senses'**
  String get wordDetailSensesLabel;

  /// Label above the example sentence on the word detail screen.
  ///
  /// In en, this message translates to:
  /// **'Example'**
  String get wordDetailExampleLabel;

  /// Text shown on a language card when no direct translation exists.
  ///
  /// In en, this message translates to:
  /// **'No direct translation found'**
  String get wordDetailNoTranslation;

  /// Sense-chip label for the no-translation group.
  ///
  /// In en, this message translates to:
  /// **'No direct translation'**
  String get wordDetailNoDirectLabel;

  /// Label on the dict-lang selector button in the Browse app bar.
  ///
  /// In en, this message translates to:
  /// **'Dictionary language'**
  String get browseSelectDictLang;

  /// Suffix shown in the dictionary-language dropdown next to a language whose pack is not installed.
  ///
  /// In en, this message translates to:
  /// **'(not installed)'**
  String get settingsPackNotInstalled;

  /// Subtitle hint shown next to a target language whose pack is not installed.
  ///
  /// In en, this message translates to:
  /// **'(pack not installed)'**
  String get settingsPackNotInstalledLabel;

  /// Button label that resets the font size to the default value.
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get settingsFontSizeReset;

  /// Button label on the release-mode error widget that pops the navigator.
  ///
  /// In en, this message translates to:
  /// **'Go back'**
  String get errorGoBack;

  /// Section header for text-to-speech settings.
  ///
  /// In en, this message translates to:
  /// **'Text-to-speech'**
  String get settingsSectionTts;

  /// Label for the speech rate slider.
  ///
  /// In en, this message translates to:
  /// **'Speech rate'**
  String get settingsSpeechRate;

  /// Slow end label for the speech rate slider.
  ///
  /// In en, this message translates to:
  /// **'Slow'**
  String get settingsSpeechRateSlow;

  /// Fast end label for the speech rate slider.
  ///
  /// In en, this message translates to:
  /// **'Fast'**
  String get settingsSpeechRateFast;

  /// Tooltip for the reset button on the speech rate slider.
  ///
  /// In en, this message translates to:
  /// **'Reset speech rate'**
  String get settingsSpeechRateReset;

  /// App bar title for the offline speech-model manager.
  ///
  /// In en, this message translates to:
  /// **'Speech models'**
  String get speechModelsTitle;

  /// Settings hint for the offline speech-model manager.
  ///
  /// In en, this message translates to:
  /// **'Download offline speech models'**
  String get speechModelsSubtitle;

  /// Status for a language without a verified downloadable offline recognition model.
  ///
  /// In en, this message translates to:
  /// **'No offline model available'**
  String get speechModelNoOffline;

  /// Status showing an available speech model's approximate size.
  ///
  /// In en, this message translates to:
  /// **'~{size} · not downloaded'**
  String speechModelNotDownloaded(String size);

  /// Progress label for an offline speech-model download.
  ///
  /// In en, this message translates to:
  /// **'Downloading… {percent}%'**
  String speechModelDownloading(int percent);

  /// Status shown while an offline speech model archive is extracted.
  ///
  /// In en, this message translates to:
  /// **'Extracting…'**
  String get speechModelExtracting;

  /// Downloaded speech model's storage use.
  ///
  /// In en, this message translates to:
  /// **'{size} on disk'**
  String speechModelDiskUsage(String size);

  /// Status shown when an offline speech model is ready.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get speechModelDownloaded;

  /// Fallback error shown when an offline speech-model download fails.
  ///
  /// In en, this message translates to:
  /// **'Download failed'**
  String get speechModelDownloadFailed;

  /// Tooltip for downloading an offline speech model.
  ///
  /// In en, this message translates to:
  /// **'Download model'**
  String get speechModelDownload;

  /// Tooltip for cancelling a speech-model download.
  ///
  /// In en, this message translates to:
  /// **'Cancel download'**
  String get speechModelCancel;

  /// Tooltip for deleting a downloaded speech model.
  ///
  /// In en, this message translates to:
  /// **'Delete model'**
  String get speechModelDelete;

  /// Shown on the category detail screen when no headwords are linked to the category.
  ///
  /// In en, this message translates to:
  /// **'No words found in this category.'**
  String get categoriesEmptyCategory;

  /// SnackBar message shown when TTS has no voice for the requested language.
  ///
  /// In en, this message translates to:
  /// **'No voice installed for {langCode}. Install it in Settings > Accessibility > Text-to-speech.'**
  String ttsVoiceNotAvailable(String langCode);

  /// Nav label for the Translate tab.
  ///
  /// In en, this message translates to:
  /// **'Translate'**
  String get navTranslate;

  /// AppBar title for the translate screen.
  ///
  /// In en, this message translates to:
  /// **'Translate'**
  String get translateTitle;

  /// Chip label marking the translate feature as Beta.
  ///
  /// In en, this message translates to:
  /// **'Beta'**
  String get translateBeta;

  /// Dropdown label for source language picker.
  ///
  /// In en, this message translates to:
  /// **'Source language'**
  String get translateSourceLang;

  /// Source-language option that detects the language of the input text.
  ///
  /// In en, this message translates to:
  /// **'Auto-detect'**
  String get translateAutoDetect;

  /// Action chip showing the automatically detected source language; tapping it locks that language as the manual source.
  ///
  /// In en, this message translates to:
  /// **'Detected: {language}'**
  String translateDetectedLanguage(String language);

  /// Dropdown label for target language picker.
  ///
  /// In en, this message translates to:
  /// **'Target language'**
  String get translateTargetLang;

  /// Search hint in the translator language picker.
  ///
  /// In en, this message translates to:
  /// **'Search languages'**
  String get translateSearchLanguages;

  /// Language picker status when the on-device translation model is installed.
  ///
  /// In en, this message translates to:
  /// **'Model installed'**
  String get translatePickerModelInstalled;

  /// Language picker status when the on-device translation model is not installed.
  ///
  /// In en, this message translates to:
  /// **'Model needs download'**
  String get translatePickerModelNeedsDownload;

  /// Language picker status when checking a model fails.
  ///
  /// In en, this message translates to:
  /// **'Status unavailable'**
  String get translatePickerModelStatusUnavailable;

  /// Hint text for the source text input field.
  ///
  /// In en, this message translates to:
  /// **'Enter text to translate…'**
  String get translateInputHint;

  /// Button label that triggers translation.
  ///
  /// In en, this message translates to:
  /// **'Translate'**
  String get translateButton;

  /// Tooltip for the copy button on translation output.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get translateCopy;

  /// Confirmation shown after copying a translation result.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get translateCopied;

  /// Tooltip for the translation-result overflow menu.
  ///
  /// In en, this message translates to:
  /// **'Translation actions'**
  String get translateResultActions;

  /// Menu action that uses the output as source and swaps translation direction.
  ///
  /// In en, this message translates to:
  /// **'Reverse languages'**
  String get translateReverse;

  /// Menu action that removes only the current translation result.
  ///
  /// In en, this message translates to:
  /// **'Clear result'**
  String get translateClearResult;

  /// Banner text shown when ML Kit models for the selected source or target languages are missing.
  ///
  /// In en, this message translates to:
  /// **'Model for {lang} is not installed'**
  String translateModelNotInstalled(String lang);

  /// Button label to download a missing ML Kit model.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get translateDownload;

  /// Button label to retry a failed ML Kit model download.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get translateRetryDownload;

  /// Inline error shown when an ML Kit model download fails.
  ///
  /// In en, this message translates to:
  /// **'Download failed. Check your connection or mobile-data setting, then retry.'**
  String get translateModelDownloadFailed;

  /// User-friendly feedback shown when an ML Kit model download times out.
  ///
  /// In en, this message translates to:
  /// **'The download timed out. Check your connection or mobile-data setting, then retry.'**
  String get translateModelDownloadTimedOut;

  /// Inline feedback shown when installed ML Kit model status cannot be checked.
  ///
  /// In en, this message translates to:
  /// **'Could not check installed models. Try again.'**
  String get translateModelCheckFailed;

  /// Inline error shown when a completed model download is not visible as installed.
  ///
  /// In en, this message translates to:
  /// **'Download finished, but the model is still unavailable. Check your connection and retry.'**
  String get translateModelDownloadUnverified;

  /// In-progress state text for model download.
  ///
  /// In en, this message translates to:
  /// **'Downloading…'**
  String get translateDownloading;

  /// Opt-in toggle for allowing translation models to download over cellular data.
  ///
  /// In en, this message translates to:
  /// **'Allow model downloads over mobile data'**
  String get translateCellularDownloadTitle;

  /// Explains that translation model downloads use mobile data only when the user opts in.
  ///
  /// In en, this message translates to:
  /// **'Off by default. When enabled, downloads may use mobile data.'**
  String get translateCellularDownloadHint;

  /// Expansion tile header showing number of history entries.
  ///
  /// In en, this message translates to:
  /// **'History ({count})'**
  String translateHistory(int count);

  /// Button to clear all translation history.
  ///
  /// In en, this message translates to:
  /// **'Clear history'**
  String get translateHistoryClear;

  /// Empty state text for the history list.
  ///
  /// In en, this message translates to:
  /// **'No translations yet.'**
  String get translateHistoryEmpty;

  /// Shown when ML Kit is unavailable on the current platform.
  ///
  /// In en, this message translates to:
  /// **'Translation is not available on this platform.'**
  String get translateNotAvailablePlatform;

  /// Section header for Japanese-specific display settings.
  ///
  /// In en, this message translates to:
  /// **'Japanese'**
  String get settingsSectionJapanese;

  /// Label for the Japanese display mode selector (romaji / kana+romaji / kana+kanji).
  ///
  /// In en, this message translates to:
  /// **'Japanese text display'**
  String get settingsJapaneseDisplay;

  /// Japanese display option: show only the romanized reading.
  ///
  /// In en, this message translates to:
  /// **'Romaji only'**
  String get settingsJpRomaji;

  /// Japanese display option: show kana reading with romaji below (default).
  ///
  /// In en, this message translates to:
  /// **'Kana + romaji'**
  String get settingsJpKanaRomaji;

  /// Japanese display option: show kanji text with kana reading below.
  ///
  /// In en, this message translates to:
  /// **'Kana + kanji (full)'**
  String get settingsJpKanaKanji;

  /// Shared script-display mode setting for languages with a Latin romanization.
  ///
  /// In en, this message translates to:
  /// **'Script display'**
  String get settingsScriptDisplay;

  /// Display only the language's native writing system.
  ///
  /// In en, this message translates to:
  /// **'Native'**
  String get settingsScriptNative;

  /// Tooltip for the compact Native, Latin, Both header selector.
  ///
  /// In en, this message translates to:
  /// **'Change script display'**
  String get scriptModeChange;

  /// Relative recall label for a timestamp from today or the future.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get recallToday;

  /// Relative recall label for yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get recallYesterday;

  /// Relative recall label for dates less than one week old.
  ///
  /// In en, this message translates to:
  /// **'{days}d ago'**
  String recallDaysAgo(int days);

  /// Relative recall label for dates at least one week old.
  ///
  /// In en, this message translates to:
  /// **'{weeks}w ago'**
  String recallWeeksAgo(int weeks);

  /// History cue combining consecutive lookup count and recency.
  ///
  /// In en, this message translates to:
  /// **'Seen {count}× · {time}'**
  String recallSeenTimes(int count, String time);

  /// Vocabulary recency cue before a word has been reviewed.
  ///
  /// In en, this message translates to:
  /// **'Saved {time}'**
  String recallSaved(String time);

  /// Vocabulary recency cue using the latest SRS review timestamp.
  ///
  /// In en, this message translates to:
  /// **'Reviewed {time}'**
  String recallReviewed(String time);

  /// Display only the Latin romanization or transliteration when available.
  ///
  /// In en, this message translates to:
  /// **'Latin'**
  String get settingsScriptLatin;

  /// Display the native writing system with its Latin form below.
  ///
  /// In en, this message translates to:
  /// **'Both (Latin below)'**
  String get settingsScriptBoth;

  /// Nav label for the Favorites tab.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get navFavorites;

  /// Nav label for the History tab (recently viewed).
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get navHistory;

  /// Placeholder shown on the Favorites screen when the list is empty.
  ///
  /// In en, this message translates to:
  /// **'No starred words yet.\nTap the star on any word to save it here.'**
  String get favoritesEmpty;

  /// Placeholder shown on the History screen when the list is empty.
  ///
  /// In en, this message translates to:
  /// **'No recently viewed words yet.'**
  String get historyEmpty;

  /// History day header for entries from today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get historyToday;

  /// History day header for entries from yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get historyYesterday;

  /// Hint of the history search field; matches native text, Latin readings and translations.
  ///
  /// In en, this message translates to:
  /// **'Search history'**
  String get historySearchHint;

  /// Tooltip of the button that clears the history search field.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get historySearchClear;

  /// Tooltip of the history sort menu.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get historySortTooltip;

  /// History sort option: newest entries first.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get historySortNewest;

  /// History sort option: oldest entries first.
  ///
  /// In en, this message translates to:
  /// **'Oldest first'**
  String get historySortOldest;

  /// History sort option: alphabetical.
  ///
  /// In en, this message translates to:
  /// **'A–Z'**
  String get historySortAlphabetical;

  /// History language filter chip that shows every language.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get historyFilterAll;

  /// Shown when the history search or filter matches nothing.
  ///
  /// In en, this message translates to:
  /// **'No matching entries.'**
  String get historyNoMatches;

  /// Snackbar message after a history entry is swiped to delete.
  ///
  /// In en, this message translates to:
  /// **'Removed from history'**
  String get historyDeletedSnackbar;

  /// Settings action that deletes all recently-viewed words.
  ///
  /// In en, this message translates to:
  /// **'Clear history'**
  String get settingsClearHistory;

  /// Confirmation dialog title for clearing history.
  ///
  /// In en, this message translates to:
  /// **'Clear all history?'**
  String get settingsClearHistoryConfirm;

  /// Confirmation dialog body for clearing history.
  ///
  /// In en, this message translates to:
  /// **'This will permanently delete all recently viewed words.'**
  String get settingsClearHistoryConfirmBody;

  /// Shown in the A-Z list when no headwords are loaded for the current language.
  ///
  /// In en, this message translates to:
  /// **'No words found.'**
  String get browseNoWords;

  /// Shown in the search list when neither headword nor form-index search returns anything.
  ///
  /// In en, this message translates to:
  /// **'No results for \"{query}\"'**
  String browseNoResults(String query);

  /// Section label above the Word of the Day card in the Browse header.
  ///
  /// In en, this message translates to:
  /// **'Word of the Day'**
  String get exploreWordOfTheDay;

  /// Button that navigates to a random core word.
  ///
  /// In en, this message translates to:
  /// **'Surprise me'**
  String get exploreSurpriseMe;

  /// Progress label in the Browse header ring. e.g. '142 of 3,000 explored'.
  ///
  /// In en, this message translates to:
  /// **'{explored} of {total} explored'**
  String exploreProgress(int explored, int total);

  /// Tooltip for the speaker icon on the Word of the Day card.
  ///
  /// In en, this message translates to:
  /// **'Speak word'**
  String get exploreSpeakWord;

  /// Tooltip for the save icon on the Word of the Day card.
  ///
  /// In en, this message translates to:
  /// **'Save to vocabulary'**
  String get exploreSaveWord;

  /// Shown on the word detail screen when no lemma rows match the headword.
  ///
  /// In en, this message translates to:
  /// **'No entry found for \"{text}\"'**
  String wordDetailNotFound(String text);

  /// Error heading on the word detail screen when the data fetch fails.
  ///
  /// In en, this message translates to:
  /// **'Could not load \"{text}\"'**
  String wordDetailCouldNotLoad(String text);

  /// Shown when the word detail screen cannot load because the pack is missing.
  ///
  /// In en, this message translates to:
  /// **'The dictionary pack for this language is not installed.'**
  String get wordDetailPackUnavailable;

  /// Section heading for the related-words list at the bottom of the word detail screen.
  ///
  /// In en, this message translates to:
  /// **'Related words'**
  String get relatedWordsSectionTitle;

  /// Generic cancel label for confirmation dialogs.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get dialogCancel;

  /// Generic clear/confirm label for destructive dialogs.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get dialogClear;

  /// Label for the toggle that permits the platform STT engine (which may send audio to external servers).
  ///
  /// In en, this message translates to:
  /// **'Allow online speech recognition'**
  String get speechAllowOnline;

  /// Privacy notice shown beneath the online-speech toggle.
  ///
  /// In en, this message translates to:
  /// **'Audio is sent to Google\'s servers when this is on.'**
  String get speechOnlineNotice;

  /// Badge label on the mic button when listening via the offline (Vosk) engine.
  ///
  /// In en, this message translates to:
  /// **'OFFLINE'**
  String get micListeningOffline;

  /// Badge label on the mic button when listening via the platform (online) engine.
  ///
  /// In en, this message translates to:
  /// **'ONLINE'**
  String get micListeningOnline;

  /// Tooltip/hint shown on the disabled mic button when no engine is available.
  ///
  /// In en, this message translates to:
  /// **'Download an offline speech model in Settings → Speech models'**
  String get micUnavailableHint;

  /// Tooltip for the speaker button that reads the translate-screen input text.
  ///
  /// In en, this message translates to:
  /// **'Speak input text'**
  String get translateSpeakSource;

  /// Tooltip for the speaker button that reads the translate-screen output text.
  ///
  /// In en, this message translates to:
  /// **'Speak translation'**
  String get translateSpeakTarget;

  /// Tooltip for the slow-speed toggle on the Translate screen speaker buttons.
  ///
  /// In en, this message translates to:
  /// **'Slow speed'**
  String get translateSlowSpeed;

  /// Tooltip and accessibility label for the active translate slow-speed control.
  ///
  /// In en, this message translates to:
  /// **'Slow speech on'**
  String get translateSlowSpeedOn;

  /// Tooltip and accessibility label for the inactive translate slow-speed control.
  ///
  /// In en, this message translates to:
  /// **'Slow speech off'**
  String get translateSlowSpeedOff;

  /// Confirmation after saving a path or category as a study list.
  ///
  /// In en, this message translates to:
  /// **'Added {count} words to “{name}”'**
  String vocabListSaved(int count, String name);

  /// Feedback when a category or path list already existed.
  ///
  /// In en, this message translates to:
  /// **'“{name}” is already saved · {count} words'**
  String vocabListAlreadySaved(int count, String name);

  /// Label identifying the language of a word-detail source example sentence.
  ///
  /// In en, this message translates to:
  /// **'Example · {language}'**
  String exampleSentenceSource(String language);

  /// Label identifying the language of an example translation.
  ///
  /// In en, this message translates to:
  /// **'Translation · {language}'**
  String exampleSentenceTranslation(String language);

  /// Tooltip and accessibility label for an example sentence speaker.
  ///
  /// In en, this message translates to:
  /// **'Speak example in {language}'**
  String exampleSentenceSpeak(String language);

  /// Message shown when TTS has no voice for a language on the Translate screen.
  ///
  /// In en, this message translates to:
  /// **'No voice installed for {language}'**
  String translateNoVoice(String language);

  /// Tooltip for the mic button in the Translate screen input field.
  ///
  /// In en, this message translates to:
  /// **'Dictate input'**
  String get translateMicInput;

  /// Bottom-nav / rail label for the Vocabulary tab (kept short so it fits on narrow phones).
  ///
  /// In en, this message translates to:
  /// **'Vocab'**
  String get navVocab;

  /// AppBar title for the Vocabulary screen.
  ///
  /// In en, this message translates to:
  /// **'Vocabulary'**
  String get vocabTitle;

  /// Empty-state headline when the vocabulary list is empty.
  ///
  /// In en, this message translates to:
  /// **'No words saved yet.'**
  String get vocabEmpty;

  /// Empty-state hint shown below the empty headline.
  ///
  /// In en, this message translates to:
  /// **'Open any non-English word and tap “Add to vocabulary”.'**
  String get vocabEmptyHint;

  /// Tooltip/label for the add-to-vocabulary button on the word detail screen and browse list.
  ///
  /// In en, this message translates to:
  /// **'Add to vocabulary'**
  String get vocabAddButton;

  /// Label on the per-sense 'add this meaning' button inside a POS section.
  ///
  /// In en, this message translates to:
  /// **'Add this meaning'**
  String get vocabAddThisSense;

  /// Snackbar message after a word is added to vocabulary.
  ///
  /// In en, this message translates to:
  /// **'Added to vocabulary'**
  String get vocabAdded;

  /// Snackbar message after a word is removed from vocabulary (swipe-delete).
  ///
  /// In en, this message translates to:
  /// **'Removed from vocabulary'**
  String get vocabRemoved;

  /// Snackbar action label to undo the last vocabulary add or remove.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get vocabUndo;

  /// Language filter chip label meaning 'show all languages'.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get vocabFilterAll;

  /// Category dropdown option meaning 'show all categories'.
  ///
  /// In en, this message translates to:
  /// **'All categories'**
  String get vocabCategoryAll;

  /// Category dropdown option for entries where categoryName is null.
  ///
  /// In en, this message translates to:
  /// **'Uncategorized'**
  String get vocabCategoryUncategorized;

  /// Placeholder text in the vocab-screen search field.
  ///
  /// In en, this message translates to:
  /// **'Search vocabulary'**
  String get vocabSearchHint;

  /// Tooltip for the Vocabulary export/import overflow menu.
  ///
  /// In en, this message translates to:
  /// **'Vocabulary file actions'**
  String get vocabTransferActions;

  /// Menu action that shares a vocabulary JSON file.
  ///
  /// In en, this message translates to:
  /// **'Export vocabulary'**
  String get vocabExport;

  /// Menu action that picks and validates a vocabulary JSON file.
  ///
  /// In en, this message translates to:
  /// **'Import vocabulary'**
  String get vocabImport;

  /// Shown when no vocabulary entries exist in the export scope.
  ///
  /// In en, this message translates to:
  /// **'Add vocabulary before exporting.'**
  String get vocabExportEmpty;

  /// Shown when platform sharing fails.
  ///
  /// In en, this message translates to:
  /// **'Could not share the vocabulary file. Please try again.'**
  String get vocabExportFailed;

  /// Shown for malformed, oversized, or unsupported vocabulary files.
  ///
  /// In en, this message translates to:
  /// **'That file is not a valid Lexi Loom vocabulary file.'**
  String get vocabImportInvalid;

  /// Shown for unexpected vocabulary import errors.
  ///
  /// In en, this message translates to:
  /// **'Could not import the vocabulary file. Please try again.'**
  String get vocabImportFailed;

  /// Concise summary after merging a vocabulary file.
  ///
  /// In en, this message translates to:
  /// **'{imported} imported · {duplicates} already saved · {invalid} invalid · {missing} without installed pack'**
  String vocabImportSummary(
    int imported,
    int duplicates,
    int invalid,
    int missing,
  );

  /// Snackbar message after a vocab entry is swiped to delete.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get vocabDeletedSnackbar;

  /// Tooltip on the add button when the word is already in the vocabulary list.
  ///
  /// In en, this message translates to:
  /// **'Already in vocabulary'**
  String get vocabAlreadyAdded;

  /// Vocab tab stats chip: total saved entries.
  ///
  /// In en, this message translates to:
  /// **'Total: {count}'**
  String vocabStatsTotal(int count);

  /// Vocab tab stats chip: entries due for review today.
  ///
  /// In en, this message translates to:
  /// **'Due: {count}'**
  String vocabStatsDueToday(int count);

  /// Vocab tab stats chip: entries that have reached mastery.
  ///
  /// In en, this message translates to:
  /// **'Mastered: {count}'**
  String vocabStatsMastered(int count);

  /// Filter chip label showing only mastered vocabulary entries.
  ///
  /// In en, this message translates to:
  /// **'Mastered'**
  String get vocabFilterMastered;

  /// Practice button on the Vocab tab showing how many entries are due today.
  ///
  /// In en, this message translates to:
  /// **'Practice ({count} due)'**
  String vocabPracticeButton(int count);

  /// Tooltip on the reset icon shown next to the Mastered filter chip.
  ///
  /// In en, this message translates to:
  /// **'Reset mastered entries to unlearned'**
  String get vocabResetMasteredTooltip;

  /// Title of the confirmation dialog for resetting mastered entries.
  ///
  /// In en, this message translates to:
  /// **'Reset mastered entries?'**
  String get vocabResetMasteredTitle;

  /// Body text of the confirmation dialog for resetting mastered entries.
  ///
  /// In en, this message translates to:
  /// **'This will move all mastered entries back to unlearned so they appear in practice sessions again.'**
  String get vocabResetMasteredBody;

  /// Confirm button label in the reset-mastered dialog.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get vocabResetMasteredConfirm;

  /// Generic cancel button label.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// Snackbar action / button that opens the add-to-list bottom sheet.
  ///
  /// In en, this message translates to:
  /// **'Add to list'**
  String get vocabAddToList;

  /// Title row of the add-to-list bottom sheet.
  ///
  /// In en, this message translates to:
  /// **'Add to list'**
  String get vocabAddToListTitle;

  /// Done button at the bottom of the add-to-list sheet.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get vocabAddToListDone;

  /// Action chip / list tile that opens the new-list dialog.
  ///
  /// In en, this message translates to:
  /// **'New list'**
  String get vocabNewList;

  /// Placeholder text in the new-list name text field.
  ///
  /// In en, this message translates to:
  /// **'List name'**
  String get vocabListNameHint;

  /// Confirm button in the new-list dialog.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get vocabCreateList;

  /// Long-press menu option to rename a vocab list chip.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get vocabListRename;

  /// Long-press menu option to delete a vocab list.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get vocabListDelete;

  /// Title of the delete-list confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String vocabListDeleteTitle(String name);

  /// Body text explaining that deleting a list does not delete vocab entries.
  ///
  /// In en, this message translates to:
  /// **'Your saved words will not be deleted.'**
  String get vocabListDeleteBody;

  /// Section label above the list filter chips on the vocab screen.
  ///
  /// In en, this message translates to:
  /// **'My lists'**
  String get vocabMyLists;

  /// Bottom bar label showing how many entries are selected in multi-select mode.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String vocabListSelected(int count);

  /// Label above the 'Practice from' list selector in the practice start sheet.
  ///
  /// In en, this message translates to:
  /// **'Practice from'**
  String get practiceStartFrom;

  /// Option in the 'Practice from' selector meaning no list filter.
  ///
  /// In en, this message translates to:
  /// **'All my vocabulary'**
  String get practiceFromAll;

  /// Subtitle on the session summary screen when practicing from a specific list.
  ///
  /// In en, this message translates to:
  /// **'List: {name}'**
  String practiceSummaryListFilter(String name);

  /// Section header on the Learn screen for the My Lists section.
  ///
  /// In en, this message translates to:
  /// **'My Lists'**
  String get learnMyLists;

  /// Word count badge on a My Lists card.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 word} other{{count} words}}'**
  String learnListWords(int count);

  /// Due-count badge on a My Lists card.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{all done} =1{1 due} other{{count} due}}'**
  String learnListDue(int count);

  /// Title row of the practice start bottom sheet.
  ///
  /// In en, this message translates to:
  /// **'Start Practice'**
  String get practiceStartTitle;

  /// Button that launches a practice session from the start sheet.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get practiceStartButton;

  /// Tooltip/hint shown when the Multiple choice option is disabled in the start sheet because fewer than 4 vocab entries exist.
  ///
  /// In en, this message translates to:
  /// **'Multiple choice needs at least 4 saved words.'**
  String get practiceStartChoiceDisabledHint;

  /// AppBar title for the practice screen.
  ///
  /// In en, this message translates to:
  /// **'Practice'**
  String get practiceTitle;

  /// Headline when no entries are due and no new entries are queued.
  ///
  /// In en, this message translates to:
  /// **'Nothing due today'**
  String get practiceEmptySession;

  /// Hint text shown below the empty-session headline.
  ///
  /// In en, this message translates to:
  /// **'Come back tomorrow, or add more words to your vocabulary.'**
  String get practiceEmptySessionHint;

  /// One-line info banner shown at the top of the practice screen when multiple-choice mode falls back to flashcard because fewer than 4 vocab entries exist.
  ///
  /// In en, this message translates to:
  /// **'Multiple-choice needs at least 4 saved words — using flashcard mode instead.'**
  String get practiceChoiceFallbackBanner;

  /// Progress counter shown in the practice AppBar subtitle.
  ///
  /// In en, this message translates to:
  /// **'{current} / {total}'**
  String practiceProgress(int current, int total);

  /// Button label to mark a flashcard answer as correct.
  ///
  /// In en, this message translates to:
  /// **'Correct'**
  String get practiceCorrect;

  /// Button label to mark a flashcard answer as wrong.
  ///
  /// In en, this message translates to:
  /// **'Wrong'**
  String get practiceWrong;

  /// Flashcard 'Again' button — word not recalled, return to deck.
  ///
  /// In en, this message translates to:
  /// **'Again'**
  String get practiceAgain;

  /// Flashcard 'Got it' button — word recalled correctly.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get practiceGotIt;

  /// Button label to flip a flashcard and reveal the answer.
  ///
  /// In en, this message translates to:
  /// **'Reveal'**
  String get practiceReveal;

  /// Button label to advance to the next practice item after showing feedback.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get practiceNext;

  /// Button label to submit a typed answer for evaluation.
  ///
  /// In en, this message translates to:
  /// **'Check'**
  String get practiceCheck;

  /// Feedback label shown after a fully correct answer.
  ///
  /// In en, this message translates to:
  /// **'Correct!'**
  String get practiceResultCorrect;

  /// Feedback label shown after a close (one-typo) answer.
  ///
  /// In en, this message translates to:
  /// **'Almost right!'**
  String get practiceResultClose;

  /// Feedback label shown after a wrong answer.
  ///
  /// In en, this message translates to:
  /// **'Incorrect'**
  String get practiceResultWrong;

  /// Shown below the feedback label with the correct answer.
  ///
  /// In en, this message translates to:
  /// **'Expected: {word}'**
  String practiceResultExpected(String word);

  /// Placeholder text in the typing-mode text field.
  ///
  /// In en, this message translates to:
  /// **'Type your answer'**
  String get practiceTypingHint;

  /// Question prompt in multiple-choice mode (foreign-first direction).
  ///
  /// In en, this message translates to:
  /// **'What does this mean?'**
  String get practiceChoiceWhatMeans;

  /// Question prompt in multiple-choice mode (English-first direction).
  ///
  /// In en, this message translates to:
  /// **'How do you say this?'**
  String get practiceChoiceHowSay;

  /// Heading on the session summary screen.
  ///
  /// In en, this message translates to:
  /// **'Session Complete'**
  String get practiceSummaryTitle;

  /// Session summary stat row for correct answers.
  ///
  /// In en, this message translates to:
  /// **'Correct: {count}'**
  String practiceSummaryCorrect(int count);

  /// Session summary stat row for close (one-typo) answers.
  ///
  /// In en, this message translates to:
  /// **'Almost right: {count}'**
  String practiceSummaryClose(int count);

  /// Session summary stat row for wrong answers.
  ///
  /// In en, this message translates to:
  /// **'Wrong: {count}'**
  String practiceSummaryWrong(int count);

  /// Session summary stat row for entries that reached mastery.
  ///
  /// In en, this message translates to:
  /// **'Mastered this session: {count}'**
  String practiceSummaryMastered(int count);

  /// Button on the session summary screen that returns to the Vocab tab.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get practiceSummaryDone;

  /// Settings toggle for optional practice sound effects.
  ///
  /// In en, this message translates to:
  /// **'Sound effects'**
  String get settingsSoundEffects;

  /// Hint text below the sound effects toggle.
  ///
  /// In en, this message translates to:
  /// **'Play sounds on correct and wrong answers'**
  String get settingsSoundEffectsHint;

  /// Settings section header for practice/SRS settings.
  ///
  /// In en, this message translates to:
  /// **'Practice'**
  String get settingsSectionPractice;

  /// Settings label for the daily-session card cap selector.
  ///
  /// In en, this message translates to:
  /// **'Cards per session'**
  String get settingsPracticeCap;

  /// Settings label for the practice mode selector (flashcard/choice/typing).
  ///
  /// In en, this message translates to:
  /// **'Practice mode'**
  String get settingsPracticeMode;

  /// Settings label for the practice direction selector.
  ///
  /// In en, this message translates to:
  /// **'Direction'**
  String get settingsPracticeDirection;

  /// Practice mode option: show a card and self-rate correct/wrong.
  ///
  /// In en, this message translates to:
  /// **'Flashcard'**
  String get settingsPracticeModeFlashcard;

  /// Practice mode option: pick the correct answer from 4 options.
  ///
  /// In en, this message translates to:
  /// **'Multiple choice'**
  String get settingsPracticeModeChoice;

  /// Practice mode option: type the foreign word from memory.
  ///
  /// In en, this message translates to:
  /// **'Typing'**
  String get settingsPracticeModeTyping;

  /// Practice mode option: a random mode (flashcard, choice, typing or dictation) is picked for each word.
  ///
  /// In en, this message translates to:
  /// **'Mixed'**
  String get settingsPracticeModeMixed;

  /// Settings title for how the word, its translation and its definition are shown together.
  ///
  /// In en, this message translates to:
  /// **'Word and definition'**
  String get settingsWordDisplay;

  /// Help text under the word display setting.
  ///
  /// In en, this message translates to:
  /// **'Applies to the learning path, flashcards and My Vocabulary.'**
  String get settingsWordDisplayHint;

  /// Word display option: show the word/translation together with its definition.
  ///
  /// In en, this message translates to:
  /// **'Word + Definition'**
  String get settingsWordDisplayPair;

  /// Word display option: show only the word or the translation (definition only as fallback).
  ///
  /// In en, this message translates to:
  /// **'Word / Definition'**
  String get settingsWordDisplayFocused;

  /// Practice mode option: app speaks the foreign word, user types it.
  ///
  /// In en, this message translates to:
  /// **'Dictation'**
  String get settingsPracticeModeDictation;

  /// Placeholder text in the dictation mode text field.
  ///
  /// In en, this message translates to:
  /// **'Type what you hear'**
  String get practiceDictationHint;

  /// Tooltip for the replay-at-normal-speed button in dictation mode.
  ///
  /// In en, this message translates to:
  /// **'Replay'**
  String get practiceDictationReplay;

  /// Tooltip for the slow-speed replay button in dictation mode.
  ///
  /// In en, this message translates to:
  /// **'Slow'**
  String get practiceDictationSlow;

  /// Practice direction: show the foreign word, recall the English meaning.
  ///
  /// In en, this message translates to:
  /// **'Foreign → English'**
  String get settingsPracticeDirectionForeign;

  /// Practice direction: show the English meaning, recall the foreign word.
  ///
  /// In en, this message translates to:
  /// **'English → Foreign'**
  String get settingsPracticeDirectionEn;

  /// Settings toggle label for the daily practice reminder notification.
  ///
  /// In en, this message translates to:
  /// **'Daily practice reminder'**
  String get settingsReminderEnabled;

  /// Settings label for the reminder time picker tile.
  ///
  /// In en, this message translates to:
  /// **'Reminder time'**
  String get settingsReminderTime;

  /// Settings section heading for the opt-in daily study reminder.
  ///
  /// In en, this message translates to:
  /// **'Daily study reminder'**
  String get settingsSectionReminder;

  /// Low-pressure subtitle for the daily reminder toggle.
  ///
  /// In en, this message translates to:
  /// **'A gentle invitation to study, once a day.'**
  String get settingsReminderHint;

  /// Explains that reminder time can be configured while reminders remain off.
  ///
  /// In en, this message translates to:
  /// **'Choose a time now; it starts after reminders are enabled.'**
  String get settingsReminderTimeDisabledHint;

  /// Status shown when notification permission is denied.
  ///
  /// In en, this message translates to:
  /// **'Notifications are not enabled. Your reminder remains off.'**
  String get settingsReminderDenied;

  /// Status shown when scheduling or canceling a reminder fails.
  ///
  /// In en, this message translates to:
  /// **'The reminder could not be updated. Please try again.'**
  String get settingsReminderFailed;

  /// Settings control label for the daily foreground study-minute target.
  ///
  /// In en, this message translates to:
  /// **'Daily study goal'**
  String get settingsDailyGoal;

  /// Daily goal preset option.
  ///
  /// In en, this message translates to:
  /// **'{minutes} minutes'**
  String settingsDailyGoalMinutes(int minutes);

  /// Clarifies how daily foreground study time is counted.
  ///
  /// In en, this message translates to:
  /// **'Counts only active time while Lexi Loom is in the foreground.'**
  String get settingsDailyGoalHint;

  /// Daily foreground study progress label on Learn.
  ///
  /// In en, this message translates to:
  /// **'{minutes} / {goal} min'**
  String dailyStudyProgress(int minutes, int goal);

  /// Calm completion state shown when today's study goal is reached.
  ///
  /// In en, this message translates to:
  /// **'{minutes} / {goal} min · Goal met'**
  String dailyStudyGoalMet(int minutes, int goal);

  /// Settings section header for debug-only developer options.
  ///
  /// In en, this message translates to:
  /// **'Developer'**
  String get settingsDeveloper;

  /// Debug action that shifts the SRS clock forward by one day for testing intervals.
  ///
  /// In en, this message translates to:
  /// **'Advance practice clock by 1 day'**
  String get settingsAdvanceClock;

  /// Debug label showing the current SRS clock offset in days.
  ///
  /// In en, this message translates to:
  /// **'Clock offset: {days} day(s)'**
  String settingsClockOffset(int days);

  /// Section heading on the Learn screen for the structured learning path.
  ///
  /// In en, this message translates to:
  /// **'Learning Path'**
  String get learnPath;

  /// Button label to continue to the next incomplete lesson in the learning path.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get learnPathContinue;

  /// Button label shown on the Learn screen when all path lessons are complete.
  ///
  /// In en, this message translates to:
  /// **'All done!'**
  String get learnPathAllDone;

  /// Title for a path level section (e.g. Level 1).
  ///
  /// In en, this message translates to:
  /// **'Level {level}'**
  String learnPathLevel(int level);

  /// Subtitle showing how many lessons are complete in a level.
  ///
  /// In en, this message translates to:
  /// **'{done}/{total} lessons'**
  String learnPathLessonProgress(int done, int total);

  /// Label for a single lesson tile.
  ///
  /// In en, this message translates to:
  /// **'Lesson {n}'**
  String learnPathLesson(int n);

  /// Shown on the Learn tab when a pack is installed but has too few core words to build a path.
  ///
  /// In en, this message translates to:
  /// **'The language pack for this language doesn\'t have enough vocabulary data to build a learning path yet.'**
  String get learnPathNoData;

  /// Tooltip on the icon button that switches the learning path to list view.
  ///
  /// In en, this message translates to:
  /// **'Show as list'**
  String get learnPathToggleList;

  /// Tooltip on the icon button that switches the learning path back to the winding visual.
  ///
  /// In en, this message translates to:
  /// **'Show as path'**
  String get learnPathToggleWinding;

  /// Disclosure button that reveals every lesson in a capped learning-path section.
  ///
  /// In en, this message translates to:
  /// **'Show all {total} lessons'**
  String learnPathShowAll(int total);

  /// Disclosure button that collapses a learning-path section to its focused lesson preview.
  ///
  /// In en, this message translates to:
  /// **'Show fewer'**
  String get learnPathShowFewer;

  /// Category heading that connects a unit to its learning level.
  ///
  /// In en, this message translates to:
  /// **'{levelName} — {unitName}'**
  String learnPathUnitTitle(String levelName, String unitName);

  /// Compact context line under a learning-path category title.
  ///
  /// In en, this message translates to:
  /// **'{lessonCount} lessons · {wordCount} words · {preview}'**
  String learnPathUnitContext(int lessonCount, int wordCount, String preview);

  /// Button label to advance to the next word in the learn step.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get lessonNextWord;

  /// Subtle hint below a lesson vocabulary card explaining that tapping reveals its meaning.
  ///
  /// In en, this message translates to:
  /// **'Tap card to flip'**
  String get lessonCardFlipHint;

  /// Button label to add the revealed lesson word to vocabulary and mark it learned.
  ///
  /// In en, this message translates to:
  /// **'Mark as learned'**
  String get lessonMarkWordLearned;

  /// Button label shown after a lesson word was added to vocabulary.
  ///
  /// In en, this message translates to:
  /// **'Learned'**
  String get lessonWordLearned;

  /// Button label shown while a lesson word is being saved to vocabulary.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get lessonSavingWord;

  /// Error shown when adding a lesson word to vocabulary fails.
  ///
  /// In en, this message translates to:
  /// **'Could not save word: {error}'**
  String lessonMarkLearnedFailed(String error);

  /// Button label on the last learn card — starts the quiz step.
  ///
  /// In en, this message translates to:
  /// **'Start Quiz'**
  String get lessonStartQuiz;

  /// Button label to advance past quiz feedback to the next question.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get lessonNext;

  /// Title of the confirmation dialog shown when the user tries to leave mid-lesson.
  ///
  /// In en, this message translates to:
  /// **'Exit lesson?'**
  String get lessonExitTitle;

  /// Body text of the exit-lesson confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'Your progress in this lesson will not be saved.'**
  String get lessonExitBody;

  /// Confirm button in the exit-lesson dialog.
  ///
  /// In en, this message translates to:
  /// **'Exit'**
  String get lessonExitConfirm;

  /// Cancel button in the exit-lesson dialog — stays in the lesson.
  ///
  /// In en, this message translates to:
  /// **'Keep going'**
  String get lessonExitCancel;

  /// Score line on the lesson summary screen.
  ///
  /// In en, this message translates to:
  /// **'{correct} / {total} correct'**
  String lessonScore(int correct, int total);

  /// Button on the lesson summary that saves all words to the user's vocabulary.
  ///
  /// In en, this message translates to:
  /// **'Save {n} words to vocabulary'**
  String lessonSaveWords(int n);

  /// Button on the lesson summary after words have been saved.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get lessonDone;

  /// Settings tile that opens the About/Legal screen.
  ///
  /// In en, this message translates to:
  /// **'About & Legal'**
  String get settingsAbout;

  /// AppBar title for the About screen.
  ///
  /// In en, this message translates to:
  /// **'About Lexi Loom'**
  String get aboutTitle;

  /// Version line on the About screen.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String aboutVersion(String version);

  /// Section header for data-source attributions.
  ///
  /// In en, this message translates to:
  /// **'Data sources'**
  String get aboutDataSources;

  /// Attribution label for Wiktionary.
  ///
  /// In en, this message translates to:
  /// **'Dictionary data'**
  String get aboutWiktionaryLabel;

  /// Attribution detail for Wiktionary. Wikimedia relicensed to CC BY-SA 4.0 in June 2024.
  ///
  /// In en, this message translates to:
  /// **'Wiktionary (CC BY-SA 4.0) via kaikki.org'**
  String get aboutWiktionaryDetail;

  /// Attribution label for Tatoeba.
  ///
  /// In en, this message translates to:
  /// **'Example sentences'**
  String get aboutTatoebaLabel;

  /// Attribution detail for Tatoeba.
  ///
  /// In en, this message translates to:
  /// **'Tatoeba (CC BY 2.0 FR)'**
  String get aboutTatoebaDetail;

  /// Attribution label for the FrequencyWords frequency data.
  ///
  /// In en, this message translates to:
  /// **'Word frequency data'**
  String get aboutFrequencyLabel;

  /// Attribution detail for hermitdave/FrequencyWords frequency lists used to rank vocabulary.
  ///
  /// In en, this message translates to:
  /// **'hermitdave/FrequencyWords via OpenSubtitles (CC BY-SA 4.0)'**
  String get aboutFrequencyDetail;

  /// Section header for the privacy statement.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get aboutPrivacy;

  /// Full privacy statement shown on the About screen.
  ///
  /// In en, this message translates to:
  /// **'All dictionary data is stored locally on your device. No personal data is collected or transmitted to external servers. If you enable online speech recognition in Settings, audio is sent to your device\'\'s platform speech service (e.g. Google) and is subject to that service\'\'s privacy policy.'**
  String get aboutPrivacyDetail;

  /// Button that opens Flutter''s built-in license page.
  ///
  /// In en, this message translates to:
  /// **'Open source licenses'**
  String get aboutLicenses;

  /// Subtitle under the open-source-licenses tile.
  ///
  /// In en, this message translates to:
  /// **'Packages used in this app'**
  String get aboutLicensesSubtitle;

  /// Settings toggle that shows the kana chart and trainer on the Learn tab even without the Japanese pack.
  ///
  /// In en, this message translates to:
  /// **'Show Japanese learning'**
  String get settingsShowJapaneseLearning;

  /// Subtitle for the Show Japanese learning toggle.
  ///
  /// In en, this message translates to:
  /// **'Show kana chart and trainer without installing the Japanese pack'**
  String get settingsShowJapaneseLearningHint;

  /// AppBar title for the kana chart screen, also used as a tile label on the Learn screen.
  ///
  /// In en, this message translates to:
  /// **'Kana chart'**
  String get kanaChartTitle;

  /// Subtitle for the kana chart tile on the Learn screen.
  ///
  /// In en, this message translates to:
  /// **'Hiragana and katakana reference'**
  String get kanaChartSubtitle;

  /// Script selector chip label for hiragana on the kana chart screen.
  ///
  /// In en, this message translates to:
  /// **'Hiragana'**
  String get kanaChartHiragana;

  /// Script selector chip label for katakana on the kana chart screen.
  ///
  /// In en, this message translates to:
  /// **'Katakana'**
  String get kanaChartKatakana;

  /// Section header for the 46 basic kana characters.
  ///
  /// In en, this message translates to:
  /// **'Basic'**
  String get kanaTypeBasic;

  /// Section header for voiced kana characters with dakuten marks.
  ///
  /// In en, this message translates to:
  /// **'Voiced (dakuten)'**
  String get kanaTypeVoiced;

  /// Section header for semi-voiced kana characters with handakuten marks.
  ///
  /// In en, this message translates to:
  /// **'Semi-voiced (handakuten)'**
  String get kanaTypeSemivoiced;

  /// Section header for combined kana characters (youon).
  ///
  /// In en, this message translates to:
  /// **'Combined (youon)'**
  String get kanaTypeCombined;

  /// Tooltip for the TTS speaker button in the kana detail bottom sheet.
  ///
  /// In en, this message translates to:
  /// **'Speak'**
  String get kanaDetailSpeak;

  /// Label above the memory hint text in the kana detail sheet.
  ///
  /// In en, this message translates to:
  /// **'Memory hint'**
  String get kanaDetailHintLabel;

  /// Label above the confused-with chips in the kana detail sheet.
  ///
  /// In en, this message translates to:
  /// **'Often confused with'**
  String get kanaDetailConfusedLabel;

  /// Small badge shown in the kana detail sheet when the hint has not been human-reviewed.
  ///
  /// In en, this message translates to:
  /// **'Hint is generated — not yet reviewed'**
  String get kanaDetailReviewGenerated;

  /// AppBar title for the kana trainer screen, also used as a tile label on the Learn screen.
  ///
  /// In en, this message translates to:
  /// **'Kana Trainer'**
  String get kanaTrainerTitle;

  /// Subtitle for the kana trainer tile on the Learn screen.
  ///
  /// In en, this message translates to:
  /// **'Practice hiragana and katakana'**
  String get kanaTrainerSubtitle;

  /// Section label above the mode selector chips on the kana trainer setup view.
  ///
  /// In en, this message translates to:
  /// **'Mode'**
  String get kanaTrainerModeLabel;

  /// Mode chip label — the user sees a character and types the romaji.
  ///
  /// In en, this message translates to:
  /// **'Typing'**
  String get kanaTrainerTyping;

  /// Mode chip label — the user sees a romaji and picks the matching character from four options.
  ///
  /// In en, this message translates to:
  /// **'Choice'**
  String get kanaTrainerChoice;

  /// Section label above the script selector chips on the kana trainer setup view.
  ///
  /// In en, this message translates to:
  /// **'Script'**
  String get kanaTrainerScriptLabel;

  /// Script chip label meaning both hiragana and katakana are included.
  ///
  /// In en, this message translates to:
  /// **'Both'**
  String get kanaTrainerBoth;

  /// Toggle label on the kana trainer setup view to restrict practice to high-error-rate characters.
  ///
  /// In en, this message translates to:
  /// **'Weak characters only'**
  String get kanaTrainerWeakOnly;

  /// Subtitle for the weak-characters-only toggle.
  ///
  /// In en, this message translates to:
  /// **'Focus on characters you get wrong most often'**
  String get kanaTrainerWeakOnlyHint;

  /// Section label above the session-length selector chips on the kana trainer setup view.
  ///
  /// In en, this message translates to:
  /// **'Session length'**
  String get kanaTrainerSessionLengthLabel;

  /// Chip label showing a fixed session card count, e.g. '10 cards'.
  ///
  /// In en, this message translates to:
  /// **'{count} cards'**
  String kanaTrainerSessionCards(int count);

  /// Session-length chip label meaning all matching characters are included.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get kanaTrainerSessionAll;

  /// Button label that starts the kana trainer session from the setup view.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get kanaTrainerStart;

  /// Placeholder text in the kana trainer typing input field.
  ///
  /// In en, this message translates to:
  /// **'Type romaji…'**
  String get kanaTrainerTypingHint;

  /// Button label that submits a typed romaji answer for evaluation.
  ///
  /// In en, this message translates to:
  /// **'Check'**
  String get kanaTrainerCheck;

  /// Feedback label shown after a correct kana trainer answer.
  ///
  /// In en, this message translates to:
  /// **'Correct!'**
  String get kanaTrainerCorrectBanner;

  /// Feedback label shown after an incorrect kana trainer answer.
  ///
  /// In en, this message translates to:
  /// **'Wrong'**
  String get kanaTrainerWrongBanner;

  /// Feedback line showing the expected romaji after a wrong answer.
  ///
  /// In en, this message translates to:
  /// **'Correct: {romaji}'**
  String kanaTrainerExpected(String romaji);

  /// Button label that advances to the next card after feedback is shown.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get kanaTrainerNext;

  /// Progress counter shown in the kana trainer AppBar (correct so far / total in session).
  ///
  /// In en, this message translates to:
  /// **'{current} / {total}'**
  String kanaTrainerProgress(int current, int total);

  /// Prompt shown above the four choice buttons in choice mode.
  ///
  /// In en, this message translates to:
  /// **'Which character reads as {romaji}?'**
  String kanaTrainerWhichCharacter(String romaji);

  /// Heading on the kana trainer summary screen.
  ///
  /// In en, this message translates to:
  /// **'Session complete'**
  String get kanaTrainerSummaryTitle;

  /// Score line on the kana trainer summary screen.
  ///
  /// In en, this message translates to:
  /// **'{correct} / {total} correct'**
  String kanaTrainerScore(int correct, int total);

  /// Button on the kana trainer summary that returns to the setup view.
  ///
  /// In en, this message translates to:
  /// **'Practice again'**
  String get kanaTrainerPracticeAgain;

  /// Button on the kana trainer summary that pops back to the Learn screen.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get kanaTrainerDone;

  /// Shelf heading for the Level 1–6 frequency-band chips on the Explore screen.
  ///
  /// In en, this message translates to:
  /// **'Most Common'**
  String get exploreShelfMostCommon;

  /// Shelf heading for the category chips on the Explore screen.
  ///
  /// In en, this message translates to:
  /// **'By Category'**
  String get exploreShelfCategories;

  /// Shelf heading for the recently-viewed words on the Explore screen.
  ///
  /// In en, this message translates to:
  /// **'Recently Viewed'**
  String get exploreShelfRecent;

  /// Placeholder shown in the Recently Viewed shelf when history is empty.
  ///
  /// In en, this message translates to:
  /// **'No words viewed yet.'**
  String get exploreShelfRecentEmpty;

  /// Shelf heading for the saved vocabulary words on the Explore screen.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get exploreShelfSaved;

  /// Placeholder shown in the Saved shelf when vocabulary is empty.
  ///
  /// In en, this message translates to:
  /// **'No words saved yet.'**
  String get exploreShelfSavedEmpty;

  /// Button label that navigates from a shelf preview to the full list screen.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get exploreSeeAll;

  /// Label on each frequency-band chip, e.g. 'Level 1'.
  ///
  /// In en, this message translates to:
  /// **'Level {level}'**
  String exploreLevelLabel(int level);

  /// Segmented button label for the Explore sub-screen inside the Dictionary tab.
  ///
  /// In en, this message translates to:
  /// **'Explore'**
  String get navExplore;

  /// Label for the 'Guided' segment of the path-mode toggle — lessons unlock in order.
  ///
  /// In en, this message translates to:
  /// **'Guided'**
  String get learnPathModeGuided;

  /// Label for the 'Free' segment of the path-mode toggle — all lessons are open.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get learnPathModeFree;

  /// Tooltip on the overview icon button that opens the path overview screen.
  ///
  /// In en, this message translates to:
  /// **'View all levels'**
  String get learnPathViewAllLevels;

  /// Placeholder text shown in the path section when no pack is installed for the selected language.
  ///
  /// In en, this message translates to:
  /// **'Install a language pack to unlock the learning path.'**
  String get learnPathNotInstalled;

  /// Section header on the Learn tab for Translator-created lists grouped by source language.
  ///
  /// In en, this message translates to:
  /// **'Translation Lists'**
  String get learnTranslationLists;

  /// Section header on the Learn tab for lists created by the learning path (source ≠ 'user').
  ///
  /// In en, this message translates to:
  /// **'Guided Lists'**
  String get learnGuidedLists;

  /// Empty-state hint shown under the Guided Lists header when no guided lists exist yet.
  ///
  /// In en, this message translates to:
  /// **'Save a unit or category from the path to see it here.'**
  String get learnGuidedListsEmpty;

  /// Action in Learn to create a custom vocabulary card.
  ///
  /// In en, this message translates to:
  /// **'New card'**
  String get learnNewCard;

  /// Tooltip for adding a custom card directly to a source-to-target vocabulary list.
  ///
  /// In en, this message translates to:
  /// **'Add custom card'**
  String get learnAddCustomCard;

  /// Title of the custom vocabulary card sheet.
  ///
  /// In en, this message translates to:
  /// **'Create custom card'**
  String get customCardTitle;

  /// Name of the target-language child list for a custom card.
  ///
  /// In en, this message translates to:
  /// **'→ {language}'**
  String customCardTargetListName(String language);

  /// Language selector label for the known/source side of a custom card.
  ///
  /// In en, this message translates to:
  /// **'Known / source language'**
  String get customCardSourceLanguage;

  /// Language selector label for the target side of a custom card.
  ///
  /// In en, this message translates to:
  /// **'Target language'**
  String get customCardTargetLanguage;

  /// Hint explaining the required-field marker on the custom card form.
  ///
  /// In en, this message translates to:
  /// **'Fields marked * are required.'**
  String get customCardRequiredHint;

  /// Required source-side word field on a custom card.
  ///
  /// In en, this message translates to:
  /// **'Word in known language'**
  String get customCardSourceWord;

  /// Required target-side word field on a custom card.
  ///
  /// In en, this message translates to:
  /// **'Word in target language'**
  String get customCardTargetWord;

  /// Optional category field on a custom card.
  ///
  /// In en, this message translates to:
  /// **'Category (optional)'**
  String get customCardCategory;

  /// Optional definition field on a custom card.
  ///
  /// In en, this message translates to:
  /// **'Definition (optional)'**
  String get customCardDefinition;

  /// Optional part-of-speech field on a custom card.
  ///
  /// In en, this message translates to:
  /// **'Word type (optional)'**
  String get customCardWordType;

  /// Optional example sentence field on a custom card.
  ///
  /// In en, this message translates to:
  /// **'Example sentence (optional)'**
  String get customCardExampleSentence;

  /// Submit action for the custom vocabulary card form.
  ///
  /// In en, this message translates to:
  /// **'Save card'**
  String get customCardSave;

  /// Validation message for required custom card fields.
  ///
  /// In en, this message translates to:
  /// **'This field is required.'**
  String get customCardRequired;

  /// Validation message when source and target languages match.
  ///
  /// In en, this message translates to:
  /// **'Choose two different languages.'**
  String get customCardLanguagesMustDiffer;

  /// Snackbar after successfully saving a custom vocabulary card.
  ///
  /// In en, this message translates to:
  /// **'Custom card saved'**
  String get customCardSaved;

  /// User-friendly error shown when saving a custom vocabulary card fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the card. Please try again.'**
  String get customCardSaveError;

  /// Progress subtitle on a vocab-list card showing how many words have been learned.
  ///
  /// In en, this message translates to:
  /// **'{learned} / {total} learned'**
  String learnListProgress(int learned, int total);

  /// AppBar title for the learning-path overview screen.
  ///
  /// In en, this message translates to:
  /// **'Path Overview'**
  String get pathOverviewTitle;

  /// Heading for a level card on the path overview screen.
  ///
  /// In en, this message translates to:
  /// **'Level {level}: {name}'**
  String pathOverviewLevel(int level, String name);

  /// Progress line on a level card showing learned / total word count.
  ///
  /// In en, this message translates to:
  /// **'{learned} / {total} words'**
  String pathOverviewProgress(int learned, int total);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ko', 'ru', 'vi', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ko':
      return AppLocalizationsKo();
    case 'ru':
      return AppLocalizationsRu();
    case 'vi':
      return AppLocalizationsVi();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
