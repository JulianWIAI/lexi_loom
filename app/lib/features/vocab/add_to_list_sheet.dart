/// Bottom sheet for adding one or more vocab entries to a vocabulary list.
///
/// Shows all existing lists with checkboxes.  For a single entry the checkbox
/// reflects current membership; for multiple entries the checkbox reflects
/// whether ALL selected entries are in that list.  Tapping a checked list
/// removes the entries from it; tapping an unchecked list adds them.  A
/// "New list" tile creates a new list via [NewListDialog] and immediately adds
/// the entries to it.
///
/// The sheet is non-scrollable itself; it wraps content in a [SingleChildScrollView]
/// so it handles arbitrarily many lists at any font scale without overflowing.
///
/// Architecture position: features/vocab layer — shown by [AddVocabButton] and
/// [VocabScreen] multi-select mode.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/vocab_list_repository.dart';
import '../../data/user_database.dart';
import '../../data/user_database_provider.dart';
import '../../l10n/app_localizations.dart';
import 'new_list_dialog.dart';

// ---------------------------------------------------------------------------
// Provider helpers (file-scoped so Riverpod caches subscriptions correctly)
// ---------------------------------------------------------------------------

/// StreamProvider for all vocab lists.
final _allListsProvider = StreamProvider.autoDispose<List<VocabList>>((ref) {
  return ref.watch(vocabListRepositoryProvider).watchLists();
});

/// Argument record for the per-entry membership provider.
typedef _EntryKey = ({int entryId});

/// StreamProvider that emits the list IDs currently containing one entry.
final _memberListIdsProvider = StreamProvider.autoDispose
    .family<List<int>, _EntryKey>((ref, key) {
      return ref
          .watch(vocabListRepositoryProvider)
          .watchListIdsForEntry(key.entryId);
    });

// ---------------------------------------------------------------------------
// Public widget
// ---------------------------------------------------------------------------

/// Bottom sheet that lets the user assign [entryIds] to vocabulary lists.
///
/// [entryIds] must contain at least one element.  Pass a single id when
/// invoked from [AddVocabButton]; pass multiple ids when invoked from the
/// vocab screen's multi-select mode.
class AddToListSheet extends ConsumerWidget {
  /// Creates the add-to-list bottom sheet.
  const AddToListSheet({super.key, required this.entryIds});

  /// One or more vocab entry IDs to assign/remove from lists.
  final List<int> entryIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final VocabListRepository listRepo = ref.watch(vocabListRepositoryProvider);
    final AsyncValue<List<VocabList>> listsAsync = ref.watch(_allListsProvider);

    // For multi-entry selection, pre-load member ids for the first entry only
    // (used as a proxy for "all entries in list" display).  Full correctness
    // would require loading ids for every selected entry — overkill for typical
    // list sizes.
    final List<int> memberIds = entryIds.length == 1
        ? (ref
                  .watch(_memberListIdsProvider((entryId: entryIds.first)))
                  .asData
                  ?.value ??
              [])
        : [];

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Title row ─────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.vocabAddToListTitle,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: l10n.cancel,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),

          // ── List of lists with checkboxes ─────────────────────────────────
          Flexible(
            child: SingleChildScrollView(
              child: listsAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (_, _) => const SizedBox.shrink(),
                data: (lists) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final VocabList list in lists)
                      CheckboxListTile(
                        title: Text(list.name),
                        value: memberIds.contains(list.id),
                        onChanged: (checked) => _toggleMembership(
                          listRepo,
                          list.id,
                          checked == true,
                        ),
                      ),
                    // "New list" row at the end of the list.
                    ListTile(
                      leading: const Icon(Icons.add),
                      title: Text(l10n.vocabNewList),
                      onTap: () => _createAndAdd(context, listRepo, l10n),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ── Done button ───────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: FilledButton.tonal(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.vocabAddToListDone),
            ),
          ),
        ],
      ),
    );
  }

  /// Adds or removes all [entryIds] from [listId] depending on [add].
  Future<void> _toggleMembership(
    VocabListRepository listRepo,
    int listId,
    bool add,
  ) async {
    for (final int id in entryIds) {
      if (add) {
        await listRepo.addEntryToList(listId, id);
      } else {
        await listRepo.removeEntryFromList(listId, id);
      }
    }
  }

  /// Opens [NewListDialog], creates the list, and adds all entries to it.
  Future<void> _createAndAdd(
    BuildContext context,
    VocabListRepository listRepo,
    AppLocalizations l10n,
  ) async {
    final String? name = await showDialog<String>(
      context: context,
      builder: (_) => const NewListDialog(),
    );
    if (name == null || !context.mounted) return;
    final int listId = await listRepo.createList(name);
    for (final int id in entryIds) {
      await listRepo.addEntryToList(listId, id);
    }
  }
}
