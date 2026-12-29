/// Settings screen for Lexi Loom.
///
/// Displays all user-configurable settings grouped into three sections:
///   - Language: interface language, dictionary language, translation languages
///   - Vocabulary: Core 3 000 vs Full dictionary mode
///   - Display: theme, font size
///
/// Every setting is applied live (no restart required). Language choices for
/// the dictionary and target-language selectors are populated from the
/// [language] table in base.db via [packManagerProvider]; they are never
/// hardcoded in this file. The UI-language selector is restricted to the
/// locales listed in [_kAvailableUiLocales] (those that have an ARB file).
///
/// Layout rules: every control uses a full-width column layout (title on one
/// row, control below) so that large font scales and narrow screens never
/// cause a trailing-widget overflow.
///
/// Architecture position: features/settings layer — routed to by core/router.dart.
library;

import 'package:flutter/foundation.dart' show kDebugMode, kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/router.dart';
import '../../data/daily_minute_goal_provider.dart';
import '../../data/pack_manager.dart';
import '../../data/pack_manager_provider.dart';
import '../../data/script_display_provider.dart';
import '../../data/word_display_provider.dart';
import 'word_display_tile.dart';
import '../../data/settings_providers.dart';
import '../../data/user_database_provider.dart';
import '../../l10n/app_localizations.dart';
import '../../services/notification_service_provider.dart';

/// Language codes for which an ARB file exists.
///
/// Extend this list when a new ARB file is added. It must NOT be derived from
/// base.db because the UI must remain usable even if packs are absent.
const List<String> _kAvailableUiLocales = ['en', 'zh', 'ko', 'vi', 'ru'];

/// Full-page settings screen backed by Riverpod providers.
///
/// Uses [ConsumerWidget] so it can read and react to live provider state.
class SettingsScreen extends ConsumerWidget {
  /// Creates the settings screen.
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;

    // Read all settings.  AsyncValue.asData?.value returns null while loading.
    final String uiLang = ref.watch(uiLanguageProvider).asData?.value ?? 'en';
    final String dictLang =
        ref.watch(dictLanguageProvider).asData?.value ?? 'en';
    final List<String> targetLangs =
        ref.watch(targetLanguagesProvider).asData?.value ?? ['de', 'es'];
    final String vocabMode =
        ref.watch(vocabModeProvider).asData?.value ?? kVocabModeCore;
    final double fontScale =
        ref.watch(fontScaleProvider).asData?.value ?? kFontScaleDefault;
    final ThemeMode themeMode =
        ref.watch(themeModeProvider).asData?.value ?? ThemeMode.system;
    final double speechRate =
        ref.watch(speechRateProvider).asData?.value ?? kSpeechRateDefault;
    final bool showSimilarity =
        ref.watch(showSimilarityProvider).asData?.value ?? true;
    final String scriptDisplay =
        ref.watch(scriptDisplayProvider).asData?.value ?? kScriptDisplayBoth;
    final bool allowOnlineSpeech =
        ref.watch(allowOnlineSpeechProvider).asData?.value ?? false;
    final bool showJapaneseLearning =
        ref.watch(showJapaneseLearningProvider).asData?.value ?? false;
    final int dailyMinuteGoal =
        ref.watch(dailyMinuteGoalProvider).asData?.value ??
        kDailyMinuteGoalDefault;

    // Practice settings.
    final int practiceCap =
        ref.watch(practiceCapProvider).asData?.value ?? kPracticeCapDefault;
    final bool soundEffects =
        ref.watch(soundEffectsProvider).asData?.value ?? false;
    final bool reminderEnabled =
        ref.watch(reminderEnabledProvider).asData?.value ?? false;
    final int reminderHour =
        ref.watch(reminderHourProvider).asData?.value ??
        kPracticeReminderHourDefault;
    final int reminderMinute =
        ref.watch(reminderMinuteProvider).asData?.value ??
        kPracticeReminderMinuteDefault;

    // Available languages come from the language table in base.db.
    final AsyncValue<PackManager> pmAsync = ref.watch(packManagerProvider);
    final List<LanguageRow> availableLangs =
        pmAsync.asData?.value.availableLanguages ?? [];

    // Codes of language packs that are currently installed (open).
    // Used to label and restrict the dict-lang picker and target-lang list.
    final Set<String> installedCodes =
        pmAsync.asData?.value.openPackCodes.toSet() ?? const {};

    // Determine whether anything is still loading.
    final bool loading =
        ref.watch(uiLanguageProvider).isLoading ||
        ref.watch(dictLanguageProvider).isLoading ||
        ref.watch(targetLanguagesProvider).isLoading ||
        pmAsync.isLoading;

    if (loading) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.settingsTitle)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        children: [
          // ── Language ────────────────────────────────────────────────────────
          _SectionHeader(label: l10n.settingsSectionLanguage),

          // UI language (only languages that have an ARB file).
          _LanguagePickerTile(
            title: l10n.settingsUiLanguage,
            selectedCode: uiLang,
            options: availableLangs
                .where((LanguageRow r) => _kAvailableUiLocales.contains(r.code))
                .toList(),
            onChanged: (String code) =>
                ref.read(uiLanguageProvider.notifier).set(code),
          ),

          // Dictionary language — only installed packs can be selected.
          _LanguagePickerTile(
            title: l10n.settingsDictionaryLanguage,
            subtitle: l10n.settingsDictionaryLanguageHint,
            selectedCode: dictLang,
            options: availableLangs,
            onChanged: (String code) =>
                ref.read(dictLanguageProvider.notifier).set(code),
            installedCodes: installedCodes,
            notInstalledLabel: l10n.settingsPackNotInstalled,
            disableNotInstalled: true,
          ),

          // Target languages — multi-select, at least one required.
          // Uninstalled packs are still selectable but labelled.
          _TargetLanguagesTile(
            title: l10n.settingsTargetLanguages,
            subtitle: l10n.settingsTargetLanguagesHint,
            atLeastOneError: l10n.settingsTargetLanguagesAtLeastOne,
            selectedCodes: targetLangs,
            options: availableLangs,
            onChanged: (List<String> codes) =>
                ref.read(targetLanguagesProvider.notifier).set(codes),
            installedCodes: installedCodes,
            packNotInstalledLabel: l10n.settingsPackNotInstalledLabel,
          ),

          const Divider(),

          // ── Vocabulary ───────────────────────────────────────────────────────
          _SectionHeader(label: l10n.settingsSectionVocabulary),

          _VocabModeTile(
            title: l10n.settingsVocabMode,
            coreLabel: l10n.settingsVocabCore,
            fullLabel: l10n.settingsVocabFull,
            current: vocabMode,
            onChanged: (String mode) =>
                ref.read(vocabModeProvider.notifier).set(mode),
          ),

          const Divider(),

          // ── Display ──────────────────────────────────────────────────────────
          _SectionHeader(label: l10n.settingsSectionDisplay),

          _ThemeModeTile(
            title: l10n.settingsTheme,
            systemLabel: l10n.settingsThemeSystem,
            lightLabel: l10n.settingsThemeLight,
            darkLabel: l10n.settingsThemeDark,
            current: themeMode,
            onChanged: (ThemeMode mode) =>
                ref.read(themeModeProvider.notifier).set(mode),
          ),

          _FontScaleTile(
            title: l10n.settingsFontSize,
            smallLabel: l10n.settingsFontSizeSmall,
            largeLabel: l10n.settingsFontSizeLarge,
            resetLabel: l10n.settingsFontSizeReset,
            value: fontScale,
            onChanged: (double v) =>
                ref.read(fontScaleProvider.notifier).set(v),
          ),

          _ScriptDisplayTile(
            title: l10n.settingsScriptDisplay,
            nativeLabel: l10n.settingsScriptNative,
            latinLabel: l10n.settingsScriptLatin,
            bothLabel: l10n.settingsScriptBoth,
            current: scriptDisplay,
            onChanged: (String mode) =>
                ref.read(scriptDisplayProvider.notifier).set(mode),
          ),

          WordDisplayTile(
            current:
                ref.watch(wordDisplayProvider).asData?.value ??
                kWordDisplayDefault,
            onChanged: (String mode) =>
                ref.read(wordDisplayProvider.notifier).set(mode),
          ),

          const Divider(),

          // ── Japanese ─────────────────────────────────────────────────────────
          // Always shown — the kana learning toggle works without a pack.
          _SectionHeader(label: l10n.settingsSectionJapanese),

          // Show kana chart and trainer without needing the Japanese pack.
          SwitchListTile(
            secondary: const Icon(Icons.translate_outlined),
            title: Text(l10n.settingsShowJapaneseLearning),
            subtitle: Text(l10n.settingsShowJapaneseLearningHint),
            value: showJapaneseLearning,
            onChanged: (bool v) =>
                ref.read(showJapaneseLearningProvider.notifier).set(v),
          ),

          const Divider(),

          // ── Text-to-speech ───────────────────────────────────────────────────
          _SectionHeader(label: l10n.settingsSectionTts),

          _SpeechRateTile(
            title: l10n.settingsSpeechRate,
            slowLabel: l10n.settingsSpeechRateSlow,
            fastLabel: l10n.settingsSpeechRateFast,
            resetLabel: l10n.settingsSpeechRateReset,
            value: speechRate,
            onChanged: (double v) =>
                ref.read(speechRateProvider.notifier).set(v),
          ),

          SwitchListTile(
            secondary: const Icon(Icons.cloud_outlined),
            title: Text(l10n.speechAllowOnline),
            subtitle: Text(l10n.speechOnlineNotice),
            value: allowOnlineSpeech,
            onChanged: (bool v) =>
                ref.read(allowOnlineSpeechProvider.notifier).set(v),
          ),

          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: Text(l10n.speechModelsTitle),
            subtitle: Text(l10n.speechModelsSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.pushNamed(kRouteSpeechModels),
          ),

          const Divider(),

          // ── Compare ──────────────────────────────────────────────────────────
          _SectionHeader(label: 'Compare'),

          SwitchListTile(
            title: const Text('Show similarity highlight'),
            subtitle: const Text(
              'Tints words that look similar to the reference '
              '(spelling only — not necessarily related)',
            ),
            value: showSimilarity,
            onChanged: (bool v) =>
                ref.read(showSimilarityProvider.notifier).set(v),
          ),

          const Divider(),

          // ── Practice ─────────────────────────────────────────────────────────
          _SectionHeader(label: l10n.settingsSectionPractice),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.settingsDailyGoal,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 8),
                DropdownButton<int>(
                  value: dailyMinuteGoal,
                  isExpanded: true,
                  items: {...kDailyMinuteGoalOptions, dailyMinuteGoal}
                      .map(
                        (int value) => DropdownMenuItem<int>(
                          value: value,
                          child: Text(l10n.settingsDailyGoalMinutes(value)),
                        ),
                      )
                      .toList(),
                  onChanged: (int? value) {
                    if (value != null) {
                      ref.read(dailyMinuteGoalProvider.notifier).set(value);
                    }
                  },
                ),
                Text(
                  l10n.settingsDailyGoalHint,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),

          // Cards per session picker.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.settingsPracticeCap,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 8),
                DropdownButton<int>(
                  value: practiceCap,
                  isExpanded: true,
                  items: kPracticeCapOptions
                      .map(
                        (v) => DropdownMenuItem<int>(
                          value: v,
                          child: Text(v.toString()),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      ref.read(practiceCapProvider.notifier).set(v);
                    }
                  },
                ),
              ],
            ),
          ),

          // Sound effects toggle — opt-in audio cue on correct/wrong answers.
          SwitchListTile(
            secondary: const Icon(Icons.volume_up_outlined),
            title: Text(l10n.settingsSoundEffects),
            subtitle: Text(l10n.settingsSoundEffectsHint),
            value: soundEffects,
            onChanged: (bool v) =>
                ref.read(soundEffectsProvider.notifier).set(v),
          ),

          const Divider(),
          _SectionHeader(label: l10n.settingsSectionReminder),

          // Daily reminder toggle.
          SwitchListTile(
            secondary: const Icon(Icons.notifications_outlined),
            title: Text(l10n.settingsReminderEnabled),
            subtitle: Text(l10n.settingsReminderHint),
            value: reminderEnabled,
            onChanged: (bool v) async {
              try {
                final notifier = ref.read(reminderEnabledProvider.notifier);
                final svc = ref.read(notificationServiceProvider);
                if (v) {
                  final bool granted = await svc.requestPermission();
                  if (!granted) {
                    if (context.mounted) {
                      _showReminderMessage(
                        context,
                        AppLocalizations.of(context)!.settingsReminderDenied,
                      );
                    }
                    return;
                  }
                  await svc.scheduleDailyReminder(
                    hour: reminderHour,
                    minute: reminderMinute,
                  );
                } else {
                  await svc.cancelReminder();
                }
                await notifier.set(v);
              } catch (error) {
                debugPrint('Could not update daily reminder: $error');
                if (context.mounted) {
                  _showReminderMessage(
                    context,
                    AppLocalizations.of(context)!.settingsReminderFailed,
                  );
                }
              }
            },
          ),

          ListTile(
            leading: const Icon(Icons.access_time),
            title: Text(l10n.settingsReminderTime),
            subtitle: reminderEnabled
                ? null
                : Text(l10n.settingsReminderTimeDisabledHint),
            trailing: Text(
              '${reminderHour.toString().padLeft(2, '0')}:'
              '${reminderMinute.toString().padLeft(2, '0')}',
            ),
            onTap: () async {
              try {
                final TimeOfDay? picked = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay(
                    hour: reminderHour,
                    minute: reminderMinute,
                  ),
                );
                if (picked == null) return;
                if (reminderEnabled) {
                  await ref
                      .read(notificationServiceProvider)
                      .scheduleDailyReminder(
                        hour: picked.hour,
                        minute: picked.minute,
                      );
                }
                await ref.read(reminderHourProvider.notifier).set(picked.hour);
                await ref
                    .read(reminderMinuteProvider.notifier)
                    .set(picked.minute);
              } catch (error) {
                debugPrint('Could not update reminder time: $error');
                if (context.mounted) {
                  _showReminderMessage(
                    context,
                    AppLocalizations.of(context)!.settingsReminderFailed,
                  );
                }
              }
            },
          ),

          const Divider(),

          // ── History ──────────────────────────────────────────────────────────
          _SectionHeader(label: l10n.settingsClearHistory),

          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: Text(l10n.settingsClearHistory),
            onTap: () async {
              final bool confirmed =
                  await showDialog<bool>(
                    context: context,
                    builder: (BuildContext ctx) => AlertDialog(
                      title: Text(l10n.settingsClearHistoryConfirm),
                      content: Text(l10n.settingsClearHistoryConfirmBody),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(false),
                          child: Text(l10n.dialogCancel),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(true),
                          child: Text(l10n.dialogClear),
                        ),
                      ],
                    ),
                  ) ??
                  false;
              if (confirmed) {
                // ignore: use_build_context_synchronously — context checked via mounted below
                await ref.read(historyRepositoryProvider).clearAll();
              }
            },
          ),

          // ── About & Legal ─────────────────────────────────────────────────
          const Divider(),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(l10n.settingsAbout),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.pushNamed(kRouteAbout),
          ),

          // ── Developer ────────────────────────────────────────────────────
          // Visible only in debug and profile builds (hidden in release).
          // Contains spike screens used for performance measurement decisions.
          if (kDebugMode || !kReleaseMode) ...[
            const Divider(),
            const _SectionHeader(label: 'Developer'),
            ListTile(
              leading: const Icon(Icons.science_outlined),
              title: const Text('Translation spike (3A)'),
              subtitle: const Text(
                'Measure ML Kit on-device translation latency',
              ),
              onTap: () => context.pushNamed(kRouteTranslationSpike),
            ),
            ListTile(
              leading: const Icon(Icons.mic_none),
              title: const Text('Speech spike (4A)'),
              subtitle: const Text('speech_to_text — accuracy measurement'),
              onTap: () => context.pushNamed(kRouteSpeechSpike),
            ),
            // Clock-advance tile: shifts the SRS due-date clock forward by 1
            // day per tap so that cards scheduled for future sessions become
            // due immediately — letting reviewers test the full practice loop
            // without waiting for real days to pass.
            Builder(
              builder: (context) {
                final int offset =
                    ref.watch(debugClockOffsetDaysProvider).asData?.value ?? 0;
                return ListTile(
                  leading: const Icon(Icons.fast_forward),
                  title: Text(l10n.settingsAdvanceClock),
                  subtitle: Text(
                    offset == 0
                        ? l10n.settingsClockOffset(0)
                        : l10n.settingsClockOffset(offset),
                  ),
                  trailing: offset > 0
                      ? TextButton(
                          onPressed: () => ref
                              .read(debugClockOffsetDaysProvider.notifier)
                              .set(0),
                          child: const Text('Reset'),
                        )
                      : null,
                  onTap: () => ref
                      .read(debugClockOffsetDaysProvider.notifier)
                      .set(offset + 1),
                );
              },
            ),
          ],

          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

/// Shows a single calm reminder status message without stacking snackbars.
void _showReminderMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
}

// ── Private helper widgets ────────────────────────────────────────────────────

/// A colored label that visually groups related settings tiles.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(
      label,
      style: Theme.of(context).textTheme.labelLarge
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}

/// A full-width column layout: title (+ optional subtitle) above a dropdown.
///
/// Using a column instead of [ListTile.trailing] prevents trailing-widget
/// overflow at large font scales on narrow screens (e.g. 360 dp wide at 1.6×).
///
/// When [installedCodes] is provided, options not in the set display
/// [notInstalledLabel] as a suffix hint. When [disableNotInstalled] is true,
/// those options are additionally greyed out and cannot be selected (used for
/// the dictionary-language picker where browsing requires an installed pack).
class _LanguagePickerTile extends StatelessWidget {
  const _LanguagePickerTile({
    required this.title,
    required this.selectedCode,
    required this.options,
    required this.onChanged,
    this.subtitle,
    this.installedCodes,
    this.notInstalledLabel,
    this.disableNotInstalled = false,
  });

  final String title;
  final String? subtitle;
  final String selectedCode;
  final List<LanguageRow> options;
  final ValueChanged<String> onChanged;

  /// When set, options absent from this set are labelled with [notInstalledLabel].
  final Set<String>? installedCodes;
  final String? notInstalledLabel;

  /// When true, options not in [installedCodes] are disabled (not selectable).
  final bool disableNotInstalled;

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) {
      return ListTile(title: Text(title), enabled: false);
    }

    // Guard: if stored code is restricted (not installed + disableNotInstalled),
    // fall back to the first installed option so the dropdown has a valid value.
    final String safeCode = _resolveCode();

    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: textTheme.bodyLarge),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle!, style: textTheme.bodySmall),
          ],
          const SizedBox(height: 4),
          DropdownButton<String>(
            value: safeCode,
            isExpanded: true,
            underline: const SizedBox.shrink(),
            items: [
              for (final LanguageRow lang in options)
                DropdownMenuItem<String>(
                  value: lang.code,
                  enabled: _isEnabled(lang.code),
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          '${lang.nameNative} (${lang.code})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (installedCodes != null &&
                          !installedCodes!.contains(lang.code)) ...[
                        const SizedBox(width: 6),
                        Text(
                          notInstalledLabel ?? '',
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
            onChanged: (String? code) {
              if (code != null) onChanged(code);
            },
          ),
        ],
      ),
    );
  }

  /// Returns true when [code] is selectable (either no restriction, or installed).
  bool _isEnabled(String code) =>
      !disableNotInstalled || (installedCodes?.contains(code) ?? true);

  /// Resolves the value shown in the dropdown button.
  ///
  /// Falls back to the first enabled option when the stored code is disabled.
  String _resolveCode() {
    if (options.any((r) => r.code == selectedCode && _isEnabled(r.code))) {
      return selectedCode;
    }
    // Stored code is disabled (uninstalled) — use first enabled option.
    return options
            .where((r) => _isEnabled(r.code))
            .map((r) => r.code)
            .firstOrNull ??
        options.first.code;
  }
}

/// A column of checkboxes for multi-selecting target languages.
///
/// Deselecting the last language is refused with a [SnackBar].
/// When [installedCodes] is provided, options absent from the set show
/// [packNotInstalledLabel] as a subtitle hint but remain selectable.
class _TargetLanguagesTile extends StatelessWidget {
  const _TargetLanguagesTile({
    required this.title,
    required this.subtitle,
    required this.atLeastOneError,
    required this.selectedCodes,
    required this.options,
    required this.onChanged,
    this.installedCodes,
    this.packNotInstalledLabel,
  });

  final String title;
  final String subtitle;
  final String atLeastOneError;
  final List<String> selectedCodes;
  final List<LanguageRow> options;
  final ValueChanged<List<String>> onChanged;

  /// When set, options absent from this set display [packNotInstalledLabel].
  final Set<String>? installedCodes;
  final String? packNotInstalledLabel;

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) {
      return ListTile(title: Text(title), enabled: false);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Text(title, style: Theme.of(context).textTheme.bodyLarge),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
          child: Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
        ),
        for (final LanguageRow lang in options)
          CheckboxListTile(
            title: Text('${lang.nameNative} (${lang.code})'),
            subtitle:
                (installedCodes != null && !installedCodes!.contains(lang.code))
                ? Text(packNotInstalledLabel ?? '')
                : null,
            value: selectedCodes.contains(lang.code),
            onChanged: (bool? checked) {
              final List<String> next = List<String>.from(selectedCodes);
              if (checked == true) {
                next.add(lang.code);
              } else {
                next.remove(lang.code);
              }
              if (next.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(atLeastOneError),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
                return;
              }
              onChanged(next);
            },
          ),
      ],
    );
  }
}

/// A full-width column: title above a [SegmentedButton] for Core/Full mode.
///
/// [SizedBox.expand] is used (rather than [CrossAxisAlignment.stretch]) to give
/// the [SegmentedButton] a tight horizontal constraint so the segments are
/// distributed across the full available width instead of their natural size.
class _VocabModeTile extends StatelessWidget {
  const _VocabModeTile({
    required this.title,
    required this.coreLabel,
    required this.fullLabel,
    required this.current,
    required this.onChanged,
  });

  final String title;
  final String coreLabel;
  final String fullLabel;
  final String current;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<String>(
            segments: [
              ButtonSegment<String>(
                value: kVocabModeCore,
                label: Text(coreLabel),
              ),
              ButtonSegment<String>(
                value: kVocabModeFull,
                label: Text(fullLabel),
              ),
            ],
            selected: {current},
            onSelectionChanged: (Set<String> sel) => onChanged(sel.first),
            showSelectedIcon: false,
          ),
        ),
      ],
    ),
  );
}

/// A full-width column: title + current-selection label, then icon-only
/// [SegmentedButton] for theme selection.
///
/// Three segments with icons only (no text labels) are used because at 1.6×
/// font scale on a 360 dp screen, three labelled segments would overflow even
/// when the button is given the full available width.  The active theme name
/// is shown as a subtitle next to the section title so the selection remains
/// readable without the per-segment labels.
///
/// [SizedBox.expand] is used (rather than [CrossAxisAlignment.stretch]) to give
/// the [SegmentedButton] a tight horizontal constraint.  With a loose Column
/// parent, [CrossAxisAlignment.stretch] adopts the segments' unconstrained
/// natural width instead of clamping to the viewport.
class _ThemeModeTile extends StatelessWidget {
  const _ThemeModeTile({
    required this.title,
    required this.systemLabel,
    required this.lightLabel,
    required this.darkLabel,
    required this.current,
    required this.onChanged,
  });

  final String title;
  final String systemLabel;
  final String lightLabel;
  final String darkLabel;
  final ThemeMode current;
  final ValueChanged<ThemeMode> onChanged;

  String _currentLabel() => switch (current) {
    ThemeMode.system => systemLabel,
    ThemeMode.light => lightLabel,
    ThemeMode.dark => darkLabel,
  };

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(title, style: textTheme.bodyLarge),
              const SizedBox(width: 8),
              Text(
                _currentLabel(),
                style: textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // SizedBox forces a tight 100%-width constraint so SegmentedButton
          // lays out within the available space instead of its natural width.
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<ThemeMode>(
              segments: [
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.system,
                  icon: Tooltip(
                    message: systemLabel,
                    child: Icon(
                      Icons.brightness_auto,
                      semanticLabel: systemLabel,
                    ),
                  ),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.light,
                  icon: Tooltip(
                    message: lightLabel,
                    child: Icon(Icons.light_mode, semanticLabel: lightLabel),
                  ),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.dark,
                  icon: Tooltip(
                    message: darkLabel,
                    child: Icon(Icons.dark_mode, semanticLabel: darkLabel),
                  ),
                ),
              ],
              selected: {current},
              onSelectionChanged: (Set<ThemeMode> sel) => onChanged(sel.first),
              showSelectedIcon: false,
            ),
          ),
        ],
      ),
    );
  }
}

/// A slider row for adjusting TTS speech rate between [kSpeechRateMin] and [kSpeechRateMax].
class _SpeechRateTile extends StatelessWidget {
  const _SpeechRateTile({
    required this.title,
    required this.slowLabel,
    required this.fastLabel,
    required this.resetLabel,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String slowLabel;
  final String fastLabel;
  final String resetLabel;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title, style: Theme.of(context).textTheme.bodyLarge),
            IconButton(
              icon: const Icon(Icons.restart_alt),
              tooltip: resetLabel,
              onPressed: () => onChanged(kSpeechRateDefault),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            Text(slowLabel, style: Theme.of(context).textTheme.bodySmall),
            Expanded(
              child: Slider(
                min: kSpeechRateMin,
                max: kSpeechRateMax,
                // 9 steps: 0.1, 0.2 … 1.0
                divisions: 9,
                value: value,
                label: value.toStringAsFixed(1),
                onChanged: onChanged,
              ),
            ),
            Text(fastLabel, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    ],
  );
}

/// A full-width column: title above a [DropdownButton] for script display mode.
///
/// The dropdown is expanded to the full tile width to avoid trailing-widget
/// overflow at large font scales.
class _ScriptDisplayTile extends StatelessWidget {
  const _ScriptDisplayTile({
    required this.title,
    required this.nativeLabel,
    required this.latinLabel,
    required this.bothLabel,
    required this.current,
    required this.onChanged,
  });

  final String title;
  final String nativeLabel;
  final String latinLabel;
  final String bothLabel;
  final String current;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: textTheme.bodyLarge),
          const SizedBox(height: 4),
          DropdownButton<String>(
            value: current,
            isExpanded: true,
            underline: const SizedBox.shrink(),
            items: [
              DropdownMenuItem(
                value: kScriptDisplayNative,
                child: Text(nativeLabel),
              ),
              DropdownMenuItem(
                value: kScriptDisplayLatin,
                child: Text(latinLabel),
              ),
              DropdownMenuItem(
                value: kScriptDisplayBoth,
                child: Text(bothLabel),
              ),
            ],
            onChanged: (String? v) {
              if (v != null) onChanged(v);
            },
          ),
        ],
      ),
    );
  }
}

/// A slider row for adjusting font scale between [kFontScaleMin] and [kFontScaleMax].
///
/// A "Reset to default" button is always visible at the top right so the user
/// can recover from an over-large scale even if other settings tiles looked odd.
class _FontScaleTile extends StatelessWidget {
  const _FontScaleTile({
    required this.title,
    required this.smallLabel,
    required this.largeLabel,
    required this.resetLabel,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String smallLabel;
  final String largeLabel;
  final String resetLabel;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title, style: Theme.of(context).textTheme.bodyLarge),
            // IconButton is 48 dp wide — safe at any font scale on a narrow screen.
            // TextButton with long label would overflow on 360 dp screens at 1.6×.
            // Always visible so the user can recover from a too-large scale.
            IconButton(
              icon: const Icon(Icons.restart_alt),
              tooltip: resetLabel,
              onPressed: () => onChanged(kFontScaleDefault),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            Text(smallLabel, style: Theme.of(context).textTheme.bodySmall),
            Expanded(
              child: Slider(
                min: kFontScaleMin,
                max: kFontScaleMax,
                // 9 steps: 0.8, 0.9 … 1.6
                divisions: 8,
                value: value,
                label: value.toStringAsFixed(1),
                onChanged: onChanged,
              ),
            ),
            Text(largeLabel, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    ],
  );
}
