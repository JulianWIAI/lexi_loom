/// Vocabulary tab screen.
///
/// Lists all words the user has saved, with filtering by language (filter
/// chips), by vocabulary list (filter chips), by category (dropdown), and by
/// free-text search over headword and English gloss.  Each row shows the
/// headword, English meaning, and a speaker button; tapping opens the word
/// detail screen.  Swipe-to-delete removes an entry with an undo snackbar.
///
/// Long-pressing an entry activates multi-select mode; a bottom action bar
/// appears with "Add to list" and "Cancel".  Swipe-to-delete is disabled while
/// in multi-select mode.
///
/// Language filter chips appear only for languages that have at least one
/// saved entry OR have a pack currently installed (non-English only).  The
/// count badge on each chip shows how many entries exist for that language.
///
/// Architecture position: features/vocab layer — routed to by [kRouteVocab].
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/empty_view.dart';
import '../../core/router.dart';
import '../../data/models/vocabulary_export_deck.dart';
import '../../data/headword_romanization_provider.dart';
import '../../data/lemma_repository_provider.dart';
import '../../data/pack_manager_provider.dart';
import '../../data/repositories/vocab_repository.dart';
import '../../data/user_database.dart';
import '../../data/user_database_provider.dart';
import '../../l10n/app_localizations.dart';
import '../../services/srs_service.dart';
import '../../services/vocabulary_file_service_provider.dart';
import '../../services/vocabulary_transfer_service.dart';
import '../practice/practice_session_args.dart';
import '../practice/practice_start_sheet.dart';
import 'add_to_list_sheet.dart';
import 'new_list_dialog.dart';
import 'vocab_entry_row.dart';
import 'vocab_list_display_name.dart';

/// Full-page vocabulary list with language chips, list chips, category filter,
/// search, and multi-select mode.
class VocabScreen extends ConsumerStatefulWidget {
  /// Creates the vocabulary screen.
  const VocabScreen({super.key});

  @override
  ConsumerState<VocabScreen> createState() => _VocabScreenState();
}

class _VocabScreenState extends ConsumerState<VocabScreen> {
  /// Currently active language filter; null means show all languages.
  String? _filterLang;

  /// Currently active vocabulary list filter; null means show all lists.
  int? _filterListId;

  /// Currently active category filter; null means show all categories.
  /// [kVocabUncategorized] means "entries with no category".
  String? _filterCategory;

  /// When true, only mastered entries (masteredAt != null) are shown.
  bool _filterMastered = false;

  /// Prevents overlapping picker/share operations.
  bool _transferring = false;

  /// Free-text search term applied client-side after the DB filter.
  String _search = '';

  /// Entry IDs selected in multi-select mode.  Empty = multi-select inactive.
  Set<int> _selectedIds = {};

  late final TextEditingController _searchCtrl;

  bool get _selecting => _selectedIds.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final VocabRepository repo = ref.watch(vocabRepositoryProvider);

    // End-of-today timestamp used for SRS due queries.
    final DateTime now = DateTime.now();
    final int endOfToday =
        DateTime(now.year, now.month, now.day + 1).millisecondsSinceEpoch - 1;

    // All vocab lists for the list-filter chips row.
    final List<VocabList> allLists =
        ref.watch(_allListsProvider).asData?.value ?? [];

    // All entries matching the current DB-level filter (language + category).
    // When a list filter is active, entries come from that list instead.
    final AsyncValue<List<VocabEntry>> entriesAsync = _filterListId != null
        ? ref.watch(_listEntriesProvider((listId: _filterListId!)))
        : ref.watch(
            _filteredVocabProvider((
              language: _filterLang,
              category: _filterCategory,
            )),
          );

    // Language counts for the filter chip badges.
    final Map<String, int> langCounts =
        ref.watch(_langCountsProvider).asData?.value ?? {};

    // Installed pack codes (non-English) for showing language chips even with
    // zero saved entries.
    final Set<String> installedNonEn =
        (ref.watch(packManagerProvider).asData?.value.openPackCodes ?? [])
            .where((c) => c != 'en')
            .toSet();

    // Distinct categories from the current language-filtered list.
    final List<String?> categories =
        ref.watch(_categoriesProvider((language: _filterLang))).asData?.value ??
        [];

    // Languages to show as chips: installed non-English + any saved language.
    final Set<String> chipLangs = {
      ...installedNonEn,
      ...langCounts.keys.where((c) => c != 'en'),
    };

    // List-scoped aggregates come from the already-filtered list entries.
    final List<VocabEntry> selectedListEntries =
        entriesAsync.asData?.value ?? const <VocabEntry>[];

    // Stats for the current language/category scope or selected list.
    final VocabStats stats = _filterListId == null
        ? (ref
                  .watch(
                    _statsProvider((
                      language: _filterLang,
                      category: _filterCategory,
                      dueBefore: endOfToday,
                    )),
                  )
                  .asData
                  ?.value ??
              const VocabStats(total: 0, dueToday: 0, mastered: 0))
        : _statsForListEntries(selectedListEntries, endOfToday);

    // Due count for the Practice FAB label.
    final int dueCount = _filterListId == null
        ? (ref
                  .watch(
                    _dueCountProvider((
                      language: _filterLang,
                      category: _filterCategory,
                      dueBefore: endOfToday,
                    )),
                  )
                  .asData
                  ?.value ??
              0)
        : stats.dueToday;

    // The total controls multiple-choice availability in the start sheet.
    final int totalForSheet = stats.total;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.vocabTitle),
        actions: [
          PopupMenuButton<_VocabTransferAction>(
            key: const ValueKey<String>('vocab-transfer-menu'),
            tooltip: l10n.vocabTransferActions,
            enabled: !_transferring,
            onSelected: (action) => action == _VocabTransferAction.export
                ? _exportVocabulary(context)
                : _importVocabulary(context),
            itemBuilder: (context) => [
              PopupMenuItem(
                value: _VocabTransferAction.export,
                child: ListTile(
                  leading: const Icon(Icons.ios_share_outlined),
                  title: Text(l10n.vocabExport),
                ),
              ),
              PopupMenuItem(
                value: _VocabTransferAction.import,
                child: ListTile(
                  leading: const Icon(Icons.file_download_outlined),
                  title: Text(l10n.vocabImport),
                ),
              ),
            ],
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: l10n.vocabSearchHint,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _search.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _search = '');
                        },
                      )
                    : null,
                isDense: true,
                border: const OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _search = v.trim()),
            ),
          ),
        ),
      ),
      // Practice FAB: shown when at least one entry exists and not selecting.
      floatingActionButton: (stats.total > 0 && !_selecting)
          ? FloatingActionButton.extended(
              heroTag: 'practice-fab',
              onPressed: () => _openStartSheet(context, totalForSheet),
              icon: const Icon(Icons.play_arrow),
              label: Text(l10n.vocabPracticeButton(dueCount)),
            )
          : null,
      // Multi-select bottom action bar.
      bottomNavigationBar: _selecting
          ? _SelectionBar(
              count: _selectedIds.length,
              onAddToList: () => _addSelectedToList(context),
              onCancel: () => setState(() => _selectedIds = {}),
              l10n: l10n,
            )
          : null,
      body: Column(
        children: [
          // ── Stats row ───────────────────────────────────────────────────
          if (stats.total > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(
                children: [
                  _StatChip(label: l10n.vocabStatsTotal(stats.total)),
                  const SizedBox(width: 6),
                  _StatChip(
                    label: l10n.vocabStatsDueToday(stats.dueToday),
                    highlight: stats.dueToday > 0,
                  ),
                  const SizedBox(width: 6),
                  _StatChip(label: l10n.vocabStatsMastered(stats.mastered)),
                ],
              ),
            ),

          // ── Language filter chips ───────────────────────────────────────
          if (chipLangs.isNotEmpty || stats.mastered > 0)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  // "All" chip.
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(l10n.vocabFilterAll),
                      selected:
                          _filterLang == null &&
                          !_filterMastered &&
                          _filterListId == null,
                      onSelected: (_) => setState(() {
                        _filterLang = null;
                        _filterMastered = false;
                        _filterListId = null;
                      }),
                    ),
                  ),
                  for (final String lang in chipLangs.toList()..sort())
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FilterChip(
                        label: Text(
                          langCounts[lang] != null
                              ? '${lang.toUpperCase()} (${langCounts[lang]})'
                              : lang.toUpperCase(),
                        ),
                        selected:
                            _filterLang == lang &&
                            !_filterMastered &&
                            _filterListId == null,
                        onSelected: (_) => setState(() {
                          _filterLang = lang;
                          _filterMastered = false;
                          _filterListId = null;
                        }),
                      ),
                    ),
                  // "Mastered" chip — shown only when at least one entry is mastered.
                  if (stats.mastered > 0)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FilterChip(
                            label: Text(l10n.vocabFilterMastered),
                            selected: _filterMastered,
                            onSelected: (_) => setState(() {
                              _filterMastered = !_filterMastered;
                              _filterListId = null;
                            }),
                          ),
                          if (_filterMastered)
                            IconButton(
                              icon: const Icon(Icons.restart_alt, size: 18),
                              tooltip: l10n.vocabResetMasteredTooltip,
                              onPressed: () => _resetMastered(context, repo),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),

          // ── My Lists chips ──────────────────────────────────────────────
          if (allLists.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Text(
                      '${l10n.vocabMyLists}:',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  for (final VocabList list in allLists)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: GestureDetector(
                        onLongPress: () => _showListMenu(context, list),
                        child: FilterChip(
                          label: Text(vocabListDisplayName(list)),
                          selected: _filterListId == list.id,
                          onSelected: (_) => setState(() {
                            _filterListId = _filterListId == list.id
                                ? null
                                : list.id;
                            _filterLang = null;
                            _filterCategory = null;
                            _filterMastered = false;
                          }),
                        ),
                      ),
                    ),
                  // "+ New list" action chip.
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 16),
                    label: Text(l10n.vocabNewList),
                    onPressed: () => _createNewList(context, chipLangs),
                  ),
                ],
              ),
            ),

          // ── Category dropdown ───────────────────────────────────────────
          // Hidden when a list filter is active (the list defines the scope).
          if (categories.isNotEmpty && _filterListId == null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: InputDecorator(
                decoration: const InputDecoration(
                  isDense: true,
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String?>(
                    value: _filterCategory,
                    isDense: true,
                    isExpanded: true,
                    items: [
                      DropdownMenuItem(
                        value: null,
                        child: Text(l10n.vocabCategoryAll),
                      ),
                      ...categories.map(
                        (cat) => DropdownMenuItem(
                          value: cat ?? kVocabUncategorized,
                          child: Text(cat ?? l10n.vocabCategoryUncategorized),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() => _filterCategory = v),
                  ),
                ),
              ),
            ),

          // ── Entry list ──────────────────────────────────────────────────
          Expanded(
            child: entriesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => const SizedBox.shrink(),
              data: (entries) {
                // Apply client-side mastered filter (not relevant for list view).
                List<VocabEntry> visible =
                    (_filterMastered && _filterListId == null)
                    ? entries.where((e) => e.masteredAt != null).toList()
                    : entries;

                // Apply client-side search filter.
                if (_search.isNotEmpty) {
                  final String q = _search.toLowerCase();
                  visible = visible.where((e) {
                    return e.headwordText.toLowerCase().contains(q) ||
                        e.englishGloss.toLowerCase().contains(q);
                  }).toList();
                }

                if (visible.isEmpty) {
                  return EmptyView(
                    icon: Icons.bookmark_outline,
                    message: l10n.vocabEmpty,
                    hint: entries.isEmpty ? l10n.vocabEmptyHint : null,
                  );
                }

                return ListView.builder(
                  itemCount: visible.length,
                  // Extra bottom padding so the FAB doesn't overlap the last row.
                  padding: const EdgeInsets.only(bottom: 80),
                  itemBuilder: (BuildContext ctx, int i) {
                    final VocabEntry entry = visible[i];
                    final bool isSelected = _selectedIds.contains(entry.id);

                    // In multi-select mode, disable swipe-to-delete and show
                    // a colored tint for selected rows.
                    if (_selecting) {
                      return GestureDetector(
                        onTap: () => _toggleSelection(entry.id),
                        child: ColoredBox(
                          color: isSelected
                              ? Theme.of(ctx).colorScheme.primaryContainer
                                    .withValues(alpha: 0.5)
                              : Colors.transparent,
                          child: VocabEntryRow(entry: entry),
                        ),
                      );
                    }

                    return Dismissible(
                      key: ValueKey(entry.id),
                      direction: DismissDirection.endToStart,
                      background: _deleteBg(context),
                      onDismissed: (_) => _onDismissed(ctx, repo, entry),
                      child: GestureDetector(
                        onLongPress: () => _toggleSelection(entry.id),
                        child: VocabEntryRow(entry: entry),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Toggles [entryId] in the selection set.
  void _toggleSelection(int entryId) {
    setState(() {
      final updated = Set<int>.from(_selectedIds);
      if (updated.contains(entryId)) {
        updated.remove(entryId);
      } else {
        updated.add(entryId);
      }
      _selectedIds = updated;
    });
  }

  /// Exports the selected list, or all saved vocabulary when no list is active.
  Future<void> _exportVocabulary(BuildContext context) async {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final VocabRepository repository = ref.read(vocabRepositoryProvider);
    final List<VocabEntry> entries;
    VocabularyExportDeck? deck;
    if (_filterListId == null) {
      entries = await repository.watchAll().first;
    } else {
      final VocabList? list = ref
          .read(_allListsProvider)
          .asData
          ?.value
          .where((item) => item.id == _filterListId)
          .firstOrNull;
      entries = await ref
          .read(vocabListRepositoryProvider)
          .watchEntriesForList(_filterListId!)
          .first;
      if (list != null) {
        deck = VocabularyExportDeck(
          name: list.name,
          language: list.language.isEmpty ? null : list.language,
        );
      }
    }
    if (entries.isEmpty) {
      if (context.mounted) _showTransferMessage(context, l10n.vocabExportEmpty);
      return;
    }

    setState(() => _transferring = true);
    try {
      const service = VocabularyTransferService();
      final String json = await service.encode(
        entries: entries,
        deck: deck,
        resolveReading: (entry) async {
          final String? reading = entry.language == 'ja'
              ? await ref.read(
                  headwordReadingProvider((
                    text: entry.headwordText,
                    langCode: 'ja',
                  )).future,
                )
              : null;
          final String? romanization = await ref.read(
            headwordRomanizationProvider((
              text: entry.headwordText,
              langCode: entry.language,
            )).future,
          );
          return (reading: reading, romanization: romanization);
        },
      );
      final String baseName = deck?.name ?? 'Lexi Loom vocabulary';
      // Keep the share-sheet filename portable across Android and Windows.
      final String safeName = baseName
          .replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '-')
          .replaceAll(RegExp(r'-+'), '-')
          .replaceAll(RegExp(r'^-+|-+$'), '');
      await ref
          .read(vocabularyFileServiceProvider)
          .shareJson(
            json,
            fileName: '${safeName.isEmpty ? 'vocabulary' : safeName}.json',
          );
    } catch (error) {
      debugPrint('Vocabulary export failed: $error');
      if (context.mounted) {
        _showTransferMessage(context, l10n.vocabExportFailed);
      }
    } finally {
      if (mounted) setState(() => _transferring = false);
    }
  }

  /// Picks, validates and merges one vocabulary JSON document.
  Future<void> _importVocabulary(BuildContext context) async {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    setState(() => _transferring = true);
    try {
      final String? json = await ref
          .read(vocabularyFileServiceProvider)
          .pickJson();
      if (json == null) return;
      const service = VocabularyTransferService();
      final content = service.parse(json);
      final Set<String> installedLanguages =
          ref.read(packManagerProvider).asData?.value.openPackCodes.toSet() ??
          const {};
      final summary = await service.import(
        content,
        ref.read(vocabRepositoryProvider),
        installedLanguages: installedLanguages,
      );
      if (!context.mounted) return;
      _showTransferMessage(
        context,
        l10n.vocabImportSummary(
          summary.imported,
          summary.duplicates,
          summary.invalid,
          summary.missingPackEntries,
        ),
      );
    } on FormatException catch (error) {
      debugPrint('Vocabulary import rejected: $error');
      if (context.mounted) {
        _showTransferMessage(context, l10n.vocabImportInvalid);
      }
    } catch (error) {
      debugPrint('Vocabulary import failed: $error');
      if (context.mounted) {
        _showTransferMessage(context, l10n.vocabImportFailed);
      }
    } finally {
      if (mounted) setState(() => _transferring = false);
    }
  }

  /// Shows a single transfer status message without stacking snackbars.
  void _showTransferMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  /// Opens the add-to-list sheet for all currently selected entries.
  Future<void> _addSelectedToList(BuildContext ctx) async {
    final List<int> ids = _selectedIds.toList();
    await showModalBottomSheet<void>(
      context: ctx,
      isScrollControlled: true,
      builder: (_) => AddToListSheet(entryIds: ids, language: _filterLang),
    );
    if (mounted) setState(() => _selectedIds = {});
  }

  /// Red delete background shown while swiping.
  Widget _deleteBg(BuildContext context) => Container(
    alignment: Alignment.centerRight,
    color: Theme.of(context).colorScheme.error,
    padding: const EdgeInsets.only(right: 20),
    child: Icon(
      Icons.delete_outline,
      color: Theme.of(context).colorScheme.onError,
    ),
  );

  /// Called when the user swipes a row to delete it.
  ///
  /// Removes the entry and shows an undo snackbar.
  void _onDismissed(BuildContext ctx, VocabRepository repo, VocabEntry entry) {
    repo.removeById(entry.id);
    ScaffoldMessenger.of(ctx).clearSnackBars();
    ScaffoldMessenger.of(ctx).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(ctx)!.vocabDeletedSnackbar),
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: AppLocalizations.of(ctx)!.vocabUndo,
          onPressed: () => repo.add(
            language: entry.language,
            headwordText: entry.headwordText,
            lemmaId: entry.lemmaId,
            englishGloss: entry.englishGloss,
            senseLabel: entry.senseLabel,
            categoryName: entry.categoryName,
            note: entry.note,
          ),
        ),
      ),
    );
  }

  /// Resets all mastered entries in the current filter back to box 0 (due now).
  ///
  /// Shows a confirmation dialog first so the user does not accidentally wipe
  /// their mastered progress.
  Future<void> _resetMastered(BuildContext ctx, VocabRepository repo) async {
    final AppLocalizations l10n = AppLocalizations.of(ctx)!;
    final bool? confirm = await showDialog<bool>(
      context: ctx,
      builder: (BuildContext dialogCtx) => AlertDialog(
        title: Text(l10n.vocabResetMasteredTitle),
        content: Text(l10n.vocabResetMasteredBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: Text(l10n.vocabResetMasteredConfirm),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    // Load all entries for the current filter, then reset the mastered ones.
    final List<VocabEntry> all = await repo
        .watchAll(language: _filterLang, category: _filterCategory)
        .first;
    final SrsService srs = SrsService();
    for (final VocabEntry e in all) {
      if (e.masteredAt != null) {
        await repo.updateSrs(e.id, srs.applyReset(e));
      }
    }
    if (ctx.mounted) setState(() => _filterMastered = false);
  }

  /// Shows the [PracticeStartSheet] and, if the user confirms, pushes the
  /// practice route with the current filters.
  Future<void> _openStartSheet(BuildContext ctx, int vocabTotal) async {
    String? selectedListName;
    for (final VocabList list
        in ref.read(_allListsProvider).asData?.value ?? const <VocabList>[]) {
      if (list.id == _filterListId) {
        selectedListName = vocabListDisplayName(list);
        break;
      }
    }
    final PracticeSessionArgs? args =
        await showModalBottomSheet<PracticeSessionArgs>(
          context: ctx,
          isScrollControlled: true,
          builder: (_) => PracticeStartSheet(
            vocabTotal: vocabTotal,
            preselectedListId: _filterListId,
            preselectedListName: selectedListName,
          ),
        );
    if (args != null && ctx.mounted) {
      ctx.pushNamed(
        kRoutePractice,
        extra: PracticeSessionArgs(
          language: args.listId != null ? null : _filterLang,
          category: args.listId != null ? null : _filterCategory,
          listId: args.listId,
          listName: args.listName,
        ),
      );
    }
  }

  /// Shows a bottom-sheet menu for rename / delete on a list chip.
  Future<void> _showListMenu(BuildContext ctx, VocabList list) async {
    final AppLocalizations l10n = AppLocalizations.of(ctx)!;
    await showModalBottomSheet<void>(
      context: ctx,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(l10n.vocabListRename),
              onTap: () {
                Navigator.pop(ctx);
                _renameList(ctx, list);
              },
            ),
            ListTile(
              leading: Icon(
                Icons.delete_outline,
                color: Theme.of(ctx).colorScheme.error,
              ),
              title: Text(
                l10n.vocabListDelete,
                style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _deleteList(ctx, list);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Opens a dialog to rename [list].
  Future<void> _renameList(BuildContext ctx, VocabList list) async {
    // Pass initialLanguage so the dialog can echo it back; language is NOT
    // shown or changed in rename mode (availableLanguages stays empty).
    final result = await showDialog<({String name, String language})>(
      context: ctx,
      builder: (_) =>
          NewListDialog(initialName: list.name, initialLanguage: list.language),
    );
    if (result == null || !ctx.mounted) return;
    await ref
        .read(vocabListRepositoryProvider)
        .renameList(list.id, result.name);
  }

  /// Confirms and deletes [list].
  Future<void> _deleteList(BuildContext ctx, VocabList list) async {
    final AppLocalizations l10n = AppLocalizations.of(ctx)!;
    final bool? confirmed = await showDialog<bool>(
      context: ctx,
      builder: (BuildContext dialogCtx) => AlertDialog(
        title: Text(l10n.vocabListDeleteTitle(list.name)),
        content: Text(l10n.vocabListDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: Text(
              l10n.vocabListDelete,
              style: TextStyle(color: Theme.of(dialogCtx).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !ctx.mounted) return;
    // Clear the list filter if the deleted list was active.
    if (_filterListId == list.id) setState(() => _filterListId = null);
    await ref.read(vocabListRepositoryProvider).deleteList(list.id);
  }

  /// Opens [NewListDialog] and creates a new list.
  ///
  /// [availableLangs] is the set of language codes offered in the language
  /// dropdown (derived from installed packs + saved entry languages).
  Future<void> _createNewList(
    BuildContext ctx,
    Set<String> availableLangs,
  ) async {
    final result = await showDialog<({String name, String language})>(
      context: ctx,
      builder: (_) => NewListDialog(
        initialLanguage: _filterLang,
        availableLanguages: availableLangs.toList()..sort(),
      ),
    );
    if (result == null || !ctx.mounted) return;
    await ref
        .read(vocabListRepositoryProvider)
        .createList(result.name, result.language);
  }
}

/// Actions offered by the Vocabulary AppBar overflow menu.
enum _VocabTransferAction { export, import }

/// Computes aggregate practice stats for entries in a selected list.
VocabStats _statsForListEntries(List<VocabEntry> entries, int dueBefore) =>
    VocabStats(
      total: entries.length,
      dueToday: entries
          .where(
            (entry) =>
                entry.dueAt != null &&
                entry.dueAt! <= dueBefore &&
                entry.masteredAt == null,
          )
          .length,
      mastered: entries.where((entry) => entry.masteredAt != null).length,
    );

// ---------------------------------------------------------------------------
// Private provider helpers
// ---------------------------------------------------------------------------

/// StreamProvider for all vocab lists — used by the list chips row.
final _allListsProvider = StreamProvider.autoDispose<List<VocabList>>((ref) {
  return ref.watch(vocabListRepositoryProvider).watchLists();
});

/// Argument record for the list-entries provider family key.
typedef _ListKey = ({int listId});

/// StreamProvider.family for entries in a specific vocab list.
final _listEntriesProvider = StreamProvider.autoDispose
    .family<List<VocabEntry>, _ListKey>((ref, key) {
      return ref
          .watch(vocabListRepositoryProvider)
          .watchEntriesForList(key.listId);
    });

/// Argument record for the filtered vocab provider family key.
typedef _FilterKey = ({String? language, String? category});

/// StreamProvider.family that returns vocab entries for the given filter.
final _filteredVocabProvider = StreamProvider.autoDispose
    .family<List<VocabEntry>, _FilterKey>((ref, key) {
      return ref
          .watch(vocabRepositoryProvider)
          .watchAll(language: key.language, category: key.category);
    });

/// StreamProvider for the per-language entry counts (used by filter chips).
final _langCountsProvider = StreamProvider.autoDispose<Map<String, int>>((ref) {
  return ref.watch(vocabRepositoryProvider).watchLanguageCounts();
});

/// Argument record for the categories provider family key.
typedef _CatKey = ({String? language});

/// StreamProvider.family for distinct categories in the current language filter.
final _categoriesProvider = StreamProvider.autoDispose
    .family<List<String?>, _CatKey>((ref, key) {
      return ref
          .watch(vocabRepositoryProvider)
          .watchDistinctCategories(language: key.language);
    });

/// Argument record for the stats / due-count provider family keys.
typedef _StatsKey = ({String? language, String? category, int dueBefore});

/// StreamProvider.family for aggregate vocab stats (total, dueToday, mastered).
final _statsProvider = StreamProvider.autoDispose.family<VocabStats, _StatsKey>(
  (ref, key) {
    return ref
        .watch(vocabRepositoryProvider)
        .watchStats(
          language: key.language,
          category: key.category,
          dueBefore: key.dueBefore,
        );
  },
);

/// StreamProvider.family for the count of entries due before [_StatsKey.dueBefore].
final _dueCountProvider = StreamProvider.autoDispose.family<int, _StatsKey>((
  ref,
  key,
) {
  return ref
      .watch(vocabRepositoryProvider)
      .watchDueCount(
        language: key.language,
        category: key.category,
        dueBefore: key.dueBefore,
      );
});

// ---------------------------------------------------------------------------
// Private widgets
// ---------------------------------------------------------------------------

/// Bottom action bar shown while in multi-select mode.
class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.count,
    required this.onAddToList,
    required this.onCancel,
    required this.l10n,
  });

  final int count;
  final VoidCallback onAddToList;
  final VoidCallback onCancel;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ColoredBox(
      color: theme.colorScheme.surfaceContainerHigh,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.close),
                tooltip: l10n.cancel,
                onPressed: onCancel,
              ),
              Expanded(
                child: Text(
                  l10n.vocabListSelected(count),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              TextButton.icon(
                icon: const Icon(Icons.playlist_add),
                label: Text(l10n.vocabAddToList),
                onPressed: onAddToList,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small read-only chip used in the stats row.
class _StatChip extends StatelessWidget {
  const _StatChip({required this.label, this.highlight = false});

  /// Text displayed inside the chip.
  final String label;

  /// When true the chip is tinted with the error color (used for due count > 0).
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final Color bg = highlight
        ? colors.errorContainer
        : colors.surfaceContainerHighest;
    final Color fg = highlight ? colors.onErrorContainer : colors.onSurface;
    return Chip(
      label: Text(label, style: TextStyle(color: fg, fontSize: 12)),
      backgroundColor: bg,
      padding: EdgeInsets.zero,
      labelPadding: const EdgeInsets.symmetric(horizontal: 8),
      visualDensity: VisualDensity.compact,
      side: BorderSide.none,
    );
  }
}
