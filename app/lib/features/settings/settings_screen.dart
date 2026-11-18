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
/// Architecture position: features/settings layer — routed to by core/router.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../data/pack_manager.dart';
import '../../data/pack_manager_provider.dart';
import '../../data/settings_providers.dart';
import '../../l10n/app_localizations.dart';

/// Language codes for which an ARB file exists.
///
/// Extend this list when a new ARB file is added. It must NOT be derived from
/// base.db because the UI must remain usable even if packs are absent.
const List<String> _kAvailableUiLocales = ['en'];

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

    // Available languages come from the language table in base.db.
    final List<LanguageRow> availableLangs =
        ref.watch(packManagerProvider).asData?.value.availableLanguages ?? [];

    // Determine whether anything is still loading.
    final bool loading =
        ref.watch(uiLanguageProvider).isLoading ||
        ref.watch(dictLanguageProvider).isLoading ||
        ref.watch(targetLanguagesProvider).isLoading ||
        ref.watch(packManagerProvider).isLoading;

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

          // Dictionary language — from base.db language table.
          _LanguagePickerTile(
            title: l10n.settingsDictionaryLanguage,
            subtitle: l10n.settingsDictionaryLanguageHint,
            selectedCode: dictLang,
            options: availableLangs,
            onChanged: (String code) =>
                ref.read(dictLanguageProvider.notifier).set(code),
          ),

          // Target languages — multi-select, at least one required.
          _TargetLanguagesTile(
            title: l10n.settingsTargetLanguages,
            subtitle: l10n.settingsTargetLanguagesHint,
            atLeastOneError: l10n.settingsTargetLanguagesAtLeastOne,
            selectedCodes: targetLangs,
            options: availableLangs,
            onChanged: (List<String> codes) =>
                ref.read(targetLanguagesProvider.notifier).set(codes),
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
            value: fontScale,
            onChanged: (double v) =>
                ref.read(fontScaleProvider.notifier).set(v),
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }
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

/// A [ListTile] with a trailing dropdown for single-language selection.
class _LanguagePickerTile extends StatelessWidget {
  const _LanguagePickerTile({
    required this.title,
    required this.selectedCode,
    required this.options,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final String selectedCode;
  final List<LanguageRow> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) {
      return ListTile(title: Text(title), enabled: false);
    }

    // Guard against a stored code that is no longer in the available list.
    final String safeCode =
        options.any((LanguageRow r) => r.code == selectedCode)
        ? selectedCode
        : options.first.code;

    return ListTile(
      title: Text(title),
      subtitle: subtitle != null ? Text(subtitle!) : null,
      trailing: DropdownButton<String>(
        value: safeCode,
        underline: const SizedBox.shrink(),
        items: [
          for (final LanguageRow lang in options)
            DropdownMenuItem<String>(
              value: lang.code,
              child: Text('${lang.nameNative} (${lang.code})'),
            ),
        ],
        onChanged: (String? code) {
          if (code != null) onChanged(code);
        },
      ),
    );
  }
}

/// A column of checkboxes for multi-selecting target languages.
///
/// Deselecting the last language is refused with a [SnackBar].
class _TargetLanguagesTile extends StatelessWidget {
  const _TargetLanguagesTile({
    required this.title,
    required this.subtitle,
    required this.atLeastOneError,
    required this.selectedCodes,
    required this.options,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final String atLeastOneError;
  final List<String> selectedCodes;
  final List<LanguageRow> options;
  final ValueChanged<List<String>> onChanged;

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
            value: selectedCodes.contains(lang.code),
            onChanged: (bool? checked) {
              final List<String> next = List<String>.from(selectedCodes);
              if (checked == true) {
                next.add(lang.code);
              } else {
                next.remove(lang.code);
              }
              if (next.isEmpty) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(atLeastOneError)));
                return;
              }
              onChanged(next);
            },
          ),
      ],
    );
  }
}

/// A segmented button for switching between Core 3 000 and Full vocabulary.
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
  Widget build(BuildContext context) => ListTile(
    title: Text(title),
    trailing: SegmentedButton<String>(
      segments: [
        ButtonSegment<String>(value: kVocabModeCore, label: Text(coreLabel)),
        ButtonSegment<String>(value: kVocabModeFull, label: Text(fullLabel)),
      ],
      selected: {current},
      onSelectionChanged: (Set<String> sel) => onChanged(sel.first),
      showSelectedIcon: false,
    ),
  );
}

/// A segmented button for switching between System, Light and Dark themes.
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

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(title),
    trailing: SegmentedButton<ThemeMode>(
      segments: [
        ButtonSegment<ThemeMode>(
          value: ThemeMode.system,
          label: Text(systemLabel),
          icon: const Icon(Icons.brightness_auto),
        ),
        ButtonSegment<ThemeMode>(
          value: ThemeMode.light,
          label: Text(lightLabel),
          icon: const Icon(Icons.light_mode),
        ),
        ButtonSegment<ThemeMode>(
          value: ThemeMode.dark,
          label: Text(darkLabel),
          icon: const Icon(Icons.dark_mode),
        ),
      ],
      selected: {current},
      onSelectionChanged: (Set<ThemeMode> sel) => onChanged(sel.first),
      showSelectedIcon: false,
    ),
  );
}

/// A slider row for adjusting font scale between [kFontScaleMin] and [kFontScaleMax].
class _FontScaleTile extends StatelessWidget {
  const _FontScaleTile({
    required this.title,
    required this.smallLabel,
    required this.largeLabel,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String smallLabel;
  final String largeLabel;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Text(title, style: Theme.of(context).textTheme.bodyLarge),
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
