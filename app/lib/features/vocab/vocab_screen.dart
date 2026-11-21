/// Vocabulary tab screen.
///
/// Lists all words the user has saved, with filtering by language (filter
/// chips), by category (dropdown), and by free-text search over headword and
/// English gloss.  Each row shows the headword, English meaning, and a speaker
/// button; tapping opens the word detail screen.  Swipe-to-delete removes an
/// entry with an undo snackbar.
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
import '../../data/pack_manager_provider.dart';
import '../../data/repositories/vocab_repository.dart';
import '../../data/user_database.dart';
import '../../data/user_database_provider.dart';
import '../../l10n/app_localizations.dart';
import '../../services/srs_service.dart';
import '../practice/practice_session_args.dart';
import '../practice/practice_start_sheet.dart';
import 'vocab_entry_row.dart';

/// Full-page vocabulary list with language chips, category filter, and search.
class VocabScreen extends ConsumerStatefulWidget {
  /// Creates the vocabulary screen.
  const VocabScreen({super.key});

  @override
  ConsumerState<VocabScreen> createState() => _VocabScreenState();
}

class _VocabScreenState extends ConsumerState<VocabScreen> {
  /// Currently active language filter; null means show all languages.
  String? _filterLang;

  /// Currently active category filter; null means show all categories.
  /// [kVocabUncategorized] means "entries with no category".
  String? _filterCategory;

  /// When true, only mastered entries (masteredAt != null) are shown.
  bool _filterMastered = false;

  /// Free-text search term applied client-side after the DB filter.
  String _search = '';

  late final TextEditingController _searchCtrl;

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

    // All entries matching the current DB-level filter (language + category).
    final AsyncValue<List<VocabEntry>> entriesAsync = ref.watch(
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

    // Stats for the stats row.
    final VocabStats stats =
        ref
            .watch(
              _statsProvider((
                language: _filterLang,
                category: _filterCategory,
                dueBefore: endOfToday,
              )),
            )
            .asData
            ?.value ??
        const VocabStats(total: 0, dueToday: 0, mastered: 0);

    // Due count for the Practice FAB label.
    final int dueCount =
        ref
            .watch(
              _dueCountProvider((
                language: _filterLang,
                category: _filterCategory,
                dueBefore: endOfToday,
              )),
            )
            .asData
            ?.value ??
        0;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.vocabTitle),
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
      // Practice FAB: shown when at least one entry is due today.
      floatingActionButton: stats.total > 0
          ? FloatingActionButton.extended(
              heroTag: 'practice-fab',
              onPressed: () => _openStartSheet(context, stats.total),
              icon: const Icon(Icons.play_arrow),
              label: Text(l10n.vocabPracticeButton(dueCount)),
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
                      selected: _filterLang == null && !_filterMastered,
                      onSelected: (_) => setState(() {
                        _filterLang = null;
                        _filterMastered = false;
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
                        selected: _filterLang == lang && !_filterMastered,
                        onSelected: (_) => setState(() {
                          _filterLang = lang;
                          _filterMastered = false;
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
                            onSelected: (_) => setState(
                              () => _filterMastered = !_filterMastered,
                            ),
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

          // ── Category dropdown ───────────────────────────────────────────
          if (categories.isNotEmpty)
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
                // Apply client-side mastered filter.
                List<VocabEntry> visible = _filterMastered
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
                    return Dismissible(
                      key: ValueKey(entry.id),
                      direction: DismissDirection.endToStart,
                      background: _deleteBg(context),
                      onDismissed: (_) => _onDismissed(ctx, repo, entry),
                      child: VocabEntryRow(entry: entry),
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
      builder: (_) => AlertDialog(
        title: Text(l10n.vocabResetMasteredTitle),
        content: Text(l10n.vocabResetMasteredBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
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

  /// Shows the [PracticeStartSheet] and, if the user taps Start, pushes the
  /// practice route with the current language and category filters.
  Future<void> _openStartSheet(BuildContext ctx, int vocabTotal) async {
    final bool? start = await showModalBottomSheet<bool>(
      context: ctx,
      isScrollControlled: true,
      builder: (_) => PracticeStartSheet(vocabTotal: vocabTotal),
    );
    if (start == true && ctx.mounted) {
      ctx.pushNamed(
        kRoutePractice,
        extra: PracticeSessionArgs(
          language: _filterLang,
          category: _filterCategory,
        ),
      );
    }
  }
}

// ---------------------------------------------------------------------------
// Private provider helpers
// ---------------------------------------------------------------------------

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
