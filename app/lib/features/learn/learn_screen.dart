/// Learn tab screen for Lexi Loom.
///
/// Presents five sections:
///   1. **Learning Path** (conditional) — shown for non-English dictionary
///      languages.
///   2. **My Vocabulary** — taps into the saved-words screen ([kRouteVocab]).
///   3. **My Lists** (conditional) — user-created lists (source = 'user')
///      scoped to the current dictionary language.  Each card shows word count
///      and learned count.  Tapping opens [PracticeStartSheet].
///   4. **Guided Lists** (conditional) — lists created by the learning path
///      (source = 'path' or 'category') for the current dictionary language.
///   5. **Translation Lists** — target-language lists grouped by source language.
///   5. **Practice** — opens the practice-start sheet.
///   6. **Japanese** (conditional) — kana chart and trainer.
///
/// Architecture position: features/learn layer — routed to by [kRouteLearn].
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router.dart';
import '../../data/pack_manager_provider.dart';
import '../../data/settings_providers.dart';
import '../../data/user_database.dart';
import '../../data/user_database_provider.dart';
import '../../l10n/app_localizations.dart';
import '../../services/translator_language.dart';
import '../practice/practice_session_args.dart';
import '../practice/practice_start_sheet.dart';
import 'daily_study_progress.dart';
import 'learn_japanese_card.dart';
import 'custom_vocab_card_sheet.dart';
import 'path/path_section.dart';

/// Total number of saved vocab entries (all languages, no filter).
///
/// Used to decide whether multiple-choice mode is available in
/// [PracticeStartSheet] (needs at least 4 entries for distractors).
final _totalVocabProvider = StreamProvider.autoDispose<int>((ref) {
  return ref
      .watch(vocabRepositoryProvider)
      .watchAll()
      .map((entries) => entries.length);
});

/// StreamProvider for all custom vocab lists — split into user/guided in build.
final _learnListsProvider = StreamProvider.autoDispose<List<VocabList>>((ref) {
  return ref.watch(vocabListRepositoryProvider).watchLists();
});

/// Argument record for the per-list entry-count provider.
typedef _ListCountKey = ({int listId});

/// StreamProvider.family for the number of entries in a vocab list.
final _listEntryCountProvider = StreamProvider.autoDispose
    .family<int, _ListCountKey>((ref, key) {
      return ref
          .watch(vocabListRepositoryProvider)
          .watchEntriesForList(key.listId)
          .map((entries) => entries.length);
    });

/// StreamProvider.family for the number of learned entries in a vocab list.
final _listLearnedCountProvider = StreamProvider.autoDispose
    .family<int, _ListCountKey>((ref, key) {
      return ref
          .watch(vocabRepositoryProvider)
          .watchLearnedCountInList(key.listId);
    });

/// Learn tab: vocabulary management and practice entry points.
class LearnScreen extends ConsumerWidget {
  /// Creates the learn screen.
  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ThemeData theme = Theme.of(context);

    // Watch total vocab count so PracticeStartSheet can enable or disable
    // multiple-choice mode (requires ≥ 4 entries for distractors).
    final int vocabTotal = ref.watch(_totalVocabProvider).asData?.value ?? 0;

    // Determine whether the Japanese pack is installed.
    final packState = ref.watch(packManagerProvider);
    final bool jaInstalled = packState.asData?.value.packFor('ja') != null;

    // The learning path is only available for non-English dictionary languages.
    final String? dictLang = ref.watch(dictLanguageProvider).asData?.value;
    final bool showPath = dictLang != null && dictLang != 'en';
    final List<String> preferredTargets =
        ref.watch(targetLanguagesProvider).asData?.value ?? const [];
    final String defaultCardSource = dictLang ?? 'en';
    final String defaultCardTarget = _preferredTargetLanguage(
      defaultCardSource,
      preferredTargets,
    );

    // Keep ordinary and guided lists scoped to the dictionary language.
    // Translator pair lists are grouped separately by their source language.
    final List<VocabList> allLists =
        ref.watch(_learnListsProvider).asData?.value ?? [];
    final List<VocabList> userLists = allLists
        .where(
          (l) =>
              l.source == 'user' &&
              (l.language == dictLang || l.language.isEmpty),
        )
        .toList();
    final List<VocabList> guidedLists = allLists
        .where(
          (l) =>
              l.source != 'user' &&
              l.sourceLanguage == null &&
              (dictLang == null ||
                  l.language == dictLang ||
                  l.language.isEmpty),
        )
        .toList();
    final List<VocabList> translationLists = allLists
        .where((list) => list.sourceLanguage != null)
        .toList();
    final Map<String, List<VocabList>> translationListsBySource = {};
    for (final VocabList list in translationLists) {
      translationListsBySource
          .putIfAbsent(list.sourceLanguage!, () => [])
          .add(list);
    }
    final List<String> translationSourceLanguages =
        translationListsBySource.keys.toList()..sort(
          (left, right) =>
              _translatorLanguageName(left)
                  .compareTo(_translatorLanguageName(right)),
        );
    for (final List<VocabList> sourceLists in translationListsBySource.values) {
      sourceLists.sort(
        (left, right) =>
            _translatorLanguageName(left.language)
                .compareTo(_translatorLanguageName(right.language)),
      );
    }

    // Show the Japanese section when the pack is installed OR the toggle is on.
    final bool showJapanese =
        ref.watch(showJapaneseLearningProvider).asData?.value ?? false;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navLearn)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          const DailyStudyProgress(),

          // ── Learning Path ─────────────────────────────────────────────────
          if (showPath) PathSection(language: dictLang),

          const Divider(indent: 16, endIndent: 16),

          // ── My Vocabulary ─────────────────────────────────────────────────
          _SectionHeader(label: l10n.learnMyVocab, theme: theme),
          _LearnTile(
            icon: Icons.bookmark_outline,
            title: l10n.navVocab,
            subtitle: 'Browse and manage your saved words',
            onTap: () => context.pushNamed(kRouteVocab),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton.tonalIcon(
                onPressed: () => _openCustomVocabCard(
                  context,
                  defaultCardSource,
                  defaultCardTarget,
                ),
                icon: const Icon(Icons.add),
                label: Text(l10n.learnNewCard),
              ),
            ),
          ),

          // ── My Lists ──────────────────────────────────────────────────────
          if (userLists.isNotEmpty) ...[
            const Divider(indent: 16, endIndent: 16),
            _SectionHeader(label: l10n.learnMyLists, theme: theme),
            for (final VocabList list in userLists)
              _ListCard(
                list: list,
                onTap: () =>
                    _openPracticeSheetForList(context, vocabTotal, list),
              ),
          ],

          // ── Guided Lists ─────────────────────────────────────────────────
          // Always show the section header (even when empty) so users know
          // that saving a path unit creates guided lists here.
          const Divider(indent: 16, endIndent: 16),
          _SectionHeader(label: l10n.learnGuidedLists, theme: theme),
          if (guidedLists.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(
                l10n.learnGuidedListsEmpty,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
            )
          else
            for (final VocabList list in guidedLists)
              _ListCard(
                list: list,
                onTap: () =>
                    _openPracticeSheetForList(context, vocabTotal, list),
              ),

          // ── Translation lists ────────────────────────────────────────────
          if (translationLists.isNotEmpty) ...[
            const Divider(indent: 16, endIndent: 16),
            _SectionHeader(label: l10n.learnTranslationLists, theme: theme),
            for (final String sourceLanguage in translationSourceLanguages)
              ExpansionTile(
                key: ValueKey<String>('translation-source-$sourceLanguage'),
                initiallyExpanded: translationSourceLanguages.length == 1,
                leading: Icon(
                  Icons.translate_outlined,
                  color: theme.colorScheme.primary,
                ),
                title: Text(_translatorLanguageName(sourceLanguage)),
                children: [
                  for (final VocabList list
                      in translationListsBySource[sourceLanguage]!)
                    _ListCard(
                      list: list,
                      onTap: () =>
                          _openPracticeSheetForList(context, vocabTotal, list),
                      onAddCard: () => _openCustomVocabCard(
                        context,
                        list.sourceLanguage!,
                        list.language,
                      ),
                    ),
                ],
              ),
          ],

          const Divider(indent: 16, endIndent: 16),

          // ── Practice ──────────────────────────────────────────────────────
          _SectionHeader(label: l10n.learnPractice, theme: theme),
          _LearnTile(
            icon: Icons.school_outlined,
            title: 'Start Practice',
            subtitle: 'Flashcard, multiple-choice, typing, or dictation',
            onTap: () => _openPracticeSheet(context, vocabTotal),
          ),

          // ── Japanese ──────────────────────────────────────────────────────
          if (jaInstalled || showJapanese) ...[
            const Divider(indent: 16, endIndent: 16),
            JapaneseSectionCard(
              onKanaChart: () => context.pushNamed(kRouteKanaChart),
              onKanaTrainer: () => context.pushNamed(kRouteKanaTrainer),
            ),
          ],
        ],
      ),
    );
  }

  /// Opens the practice-start bottom sheet (no list pre-selected).
  Future<void> _openPracticeSheet(BuildContext context, int vocabTotal) async {
    final PracticeSessionArgs? args =
        await showModalBottomSheet<PracticeSessionArgs>(
          context: context,
          isScrollControlled: true,
          builder: (_) => PracticeStartSheet(vocabTotal: vocabTotal),
        );
    if (args != null && context.mounted) {
      context.pushNamed(kRoutePractice, extra: args);
    }
  }

  /// Opens [PracticeStartSheet] with [list] pre-selected, then navigates.
  Future<void> _openPracticeSheetForList(
    BuildContext context,
    int vocabTotal,
    VocabList list,
  ) async {
    final PracticeSessionArgs? args =
        await showModalBottomSheet<PracticeSessionArgs>(
          context: context,
          isScrollControlled: true,
          builder: (_) => PracticeStartSheet(
            vocabTotal: vocabTotal,
            preselectedListId: list.id,
            preselectedListName: list.name,
          ),
        );
    if (args != null && context.mounted) {
      context.pushNamed(kRoutePractice, extra: args);
    }
  }

  /// Opens a keyboard-safe custom-card form and reports a successful save.
  Future<void> _openCustomVocabCard(
    BuildContext context,
    String sourceLanguage,
    String targetLanguage,
  ) async {
    final bool? saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (BuildContext sheetContext) => AnimatedPadding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        child: CustomVocabCardSheet(
          initialSourceLanguage: sourceLanguage,
          initialTargetLanguage: targetLanguage,
        ),
      ),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.customCardSaved)),
      );
    }
  }
}

/// Returns the display name for a translator-supported language code.
String _translatorLanguageName(String code) {
  for (final TranslatorLanguage language in TranslatorLanguage.catalog) {
    if (language.code == code) return language.name;
  }
  return code;
}

/// Chooses a configured target that differs from [source], or a catalog fallback.
String _preferredTargetLanguage(String source, List<String> preferred) {
  for (final String code in preferred) {
    if (code != source &&
        TranslatorLanguage.catalog.any((language) => language.code == code)) {
      return code;
    }
  }
  return TranslatorLanguage.catalog
      .firstWhere((language) => language.code != source)
      .code;
}

// ── Private helper widgets ────────────────────────────────────────────────────

/// Section heading row.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label, required this.theme});

  final String label;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(
      label,
      style: theme.textTheme.labelLarge?.copyWith(
        color: theme.colorScheme.primary,
        letterSpacing: 0.5,
      ),
    ),
  );
}

/// Card for a custom vocab list in the My Lists / Guided Lists section.
///
/// Wrapped in [Card] with [surfaceContainerHighest] background, consistent
/// with [JapaneseSectionCard] and other content cards on the Learn tab.
/// Shows the list name, word count, and how many words have been learned.
/// Tapping opens the practice start sheet with this list pre-selected.
class _ListCard extends ConsumerWidget {
  const _ListCard({required this.list, required this.onTap, this.onAddCard});

  final VocabList list;
  final VoidCallback onTap;
  final VoidCallback? onAddCard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ThemeData theme = Theme.of(context);
    final int wordCount =
        ref.watch(_listEntryCountProvider((listId: list.id))).asData?.value ??
        0;
    final int learnedCount =
        ref.watch(_listLearnedCountProvider((listId: list.id))).asData?.value ??
        0;

    return Card(
      color: theme.colorScheme.surfaceContainerHighest,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: ListTile(
        leading: Icon(
          Icons.list_alt_outlined,
          color: theme.colorScheme.primary,
        ),
        title: Text(list.name),
        subtitle: Text(
          learnedCount > 0
              ? l10n.learnListProgress(learnedCount, wordCount)
              : l10n.learnListWords(wordCount),
        ),
        trailing: onAddCard == null
            ? const Icon(Icons.chevron_right)
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: AppLocalizations.of(context)!.learnAddCustomCard,
                    onPressed: onAddCard,
                    icon: const Icon(Icons.add_card_outlined),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
        onTap: onTap,
      ),
    );
  }
}

/// A single tappable row in the Learn screen, wrapped in a Card.
///
/// Card background matches [surfaceContainerHighest] for visual consistency
/// with [_ListCard] and [JapaneseSectionCard] on the same screen.
class _LearnTile extends StatelessWidget {
  const _LearnTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.surfaceContainerHighest,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: ListTile(
        leading: Icon(icon, color: theme.colorScheme.primary),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
