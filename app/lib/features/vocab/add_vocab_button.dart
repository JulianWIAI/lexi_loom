/// "Add to vocabulary" button for the word detail screen.
///
/// Shows a bookmark icon that reflects whether the headword is already in the
/// user's vocabulary (for ANY sense).  Tapping adds the word with the supplied
/// [englishGloss] and shows a snackbar with an "Undo" action.  When the word
/// is already added, the icon shows "added" state; tapping opens the snackbar
/// with an "Undo" that removes the most recently added entry for this word.
///
/// Only shown for non-English dictionary languages — English headwords cannot
/// be added to the vocabulary (see CLAUDE.md §10b).
///
/// Architecture position: features/vocab layer — used by [WordDetailScreen]
/// and [PosSectionWidget].
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/vocab_repository.dart';
import '../../data/user_database.dart';
import '../../data/user_database_provider.dart';
import '../../l10n/app_localizations.dart';
import 'add_to_list_sheet.dart';

/// Bookmark-style icon button that adds [headwordText] in [language] to the
/// vocabulary list with [englishGloss] as the sense label.
///
/// [language] must not be 'en'; the caller is responsible for not rendering
/// this widget for English words.
class AddVocabButton extends ConsumerWidget {
  /// Creates the add-to-vocabulary button.
  const AddVocabButton({
    super.key,
    required this.language,
    required this.headwordText,
    required this.englishGloss,
    this.senseDefinition,
    this.lemmaId,
    this.senseLabel,
    this.categoryName,
  });

  /// BCP-47 code of the word's language (e.g. 'de').  Must not be 'en'.
  final String language;

  /// Display form of the word to save (e.g. 'Hand').
  final String headwordText;

  /// English headword(s) stored as the vocabulary entry's stable key.
  ///
  /// Up to 3 English headwords joined with ' / ' (e.g. 'hand / arm'), derived
  /// from [SenseGroup.englishGlossLabel].  Falls back to the sense label text
  /// when no English pack is installed.
  final String englishGloss;

  /// Long-form sense definition (e.g. 'body part at the end of the arm').
  ///
  /// Stored separately from [englishGloss] so the headword serves as a stable
  /// unique key while the definition is still displayable.  Null when not
  /// available.
  final String? senseDefinition;

  /// Optional lemma ID for fast lookup; may become stale after a pack rebuild.
  final int? lemmaId;

  /// Human-readable sense label; kept for future UI use.
  final String? senseLabel;

  /// Category display name for the entry (e.g. 'Finance').
  final String? categoryName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final VocabRepository repo = ref.watch(vocabRepositoryProvider);

    // Watch whether ANY sense of this word is already in the vocabulary so the
    // icon state reflects the full word, not just one gloss.
    final bool isAdded =
        ref
            .watch(
              _anyAddedProvider((
                language: language,
                headwordText: headwordText,
              )),
            )
            .asData
            ?.value ??
        false;

    return IconButton(
      tooltip: isAdded ? l10n.vocabAlreadyAdded : l10n.vocabAddButton,
      icon: Icon(isAdded ? Icons.bookmark_added : Icons.bookmark_add_outlined),
      onPressed: () => _handleTap(context, ref, repo, l10n, isAdded),
    );
  }

  Future<void> _handleTap(
    BuildContext context,
    WidgetRef ref,
    VocabRepository repo,
    AppLocalizations l10n,
    bool isAdded,
  ) async {
    if (isAdded) {
      // Find the most recent matching entry and offer to undo/remove it.
      final List<VocabEntry> entries = await repo.findByWord(
        language,
        headwordText,
      );
      if (entries.isEmpty) return;
      // Remove the entry matching this exact gloss; fall back to the first.
      final VocabEntry target = entries.firstWhere(
        (e) => e.englishGloss == englishGloss,
        orElse: () => entries.first,
      );
      await repo.removeById(target.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.vocabRemoved),
            duration: const Duration(seconds: 4),
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: l10n.vocabUndo,
              onPressed: () => repo.add(
                language: language,
                headwordText: headwordText,
                lemmaId: lemmaId,
                englishGloss: englishGloss,
                senseDefinition: senseDefinition,
                senseLabel: senseLabel,
                categoryName: categoryName,
              ),
            ),
          ),
        );
      }
    } else {
      await repo.add(
        language: language,
        headwordText: headwordText,
        lemmaId: lemmaId,
        englishGloss: englishGloss,
        senseDefinition: senseDefinition,
        senseLabel: senseLabel,
        categoryName: categoryName,
      );
      if (!context.mounted) return;

      // Find the entry we just inserted so we can pass its id to AddToListSheet.
      final List<VocabEntry> added = await repo.findByWord(
        language,
        headwordText,
      );
      final VocabEntry? saved = added
          .where((e) => e.englishGloss == englishGloss)
          .firstOrNull;

      if (!context.mounted) return;

      // Show the add-to-list sheet as an optional second step.  The undo snackbar
      // is shown AFTER the sheet is dismissed so both are reachable.
      if (saved != null) {
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) =>
              AddToListSheet(entryIds: [saved.id], language: language),
        );
      }

      if (!context.mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.vocabAdded),
          duration: const Duration(seconds: 4),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: l10n.vocabUndo,
            onPressed: () =>
                repo.removeByKey(language, headwordText, englishGloss),
          ),
        ),
      );
    }
  }
}

// ---------------------------------------------------------------------------
// Private provider helpers
// ---------------------------------------------------------------------------

/// Argument record used as the family key for [_anyAddedProvider].
typedef _WordKey = ({String language, String headwordText});

/// StreamProvider.family that maps to [VocabRepository.watchAnyAdded].
///
/// Declared at file scope so Riverpod can cache the subscription correctly.
/// Using a family avoids creating a new provider instance per widget build.
final _anyAddedProvider = StreamProvider.autoDispose.family<bool, _WordKey>((
  ref,
  key,
) {
  final VocabRepository repo = ref.watch(vocabRepositoryProvider);
  return repo.watchAnyAdded(key.language, key.headwordText);
});
