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

import '../../core/empty_view.dart';
import '../../data/pack_manager_provider.dart';
import '../../data/repositories/vocab_repository.dart';
import '../../data/user_database.dart';
import '../../data/user_database_provider.dart';
import '../../l10n/app_localizations.dart';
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

    // Distinct categories from the current language-filtered list (for the
    // category dropdown; respects the language filter but not the category
    // filter itself so the dropdown always shows all options).
    final List<String?> categories =
        ref.watch(_categoriesProvider((language: _filterLang))).asData?.value ??
        [];

    // Languages to show as chips: installed non-English + any saved language.
    final Set<String> chipLangs = {
      ...installedNonEn,
      ...langCounts.keys.where((c) => c != 'en'),
    };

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
      body: Column(
        children: [
          // ── Language filter chips ───────────────────────────────────────
          if (chipLangs.isNotEmpty)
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
                      selected: _filterLang == null,
                      onSelected: (_) => setState(() => _filterLang = null),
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
                        selected: _filterLang == lang,
                        onSelected: (_) => setState(() => _filterLang = lang),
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
                // Apply client-side search filter.
                final List<VocabEntry> visible = _search.isEmpty
                    ? entries
                    : entries.where((e) {
                        final String q = _search.toLowerCase();
                        return e.headwordText.toLowerCase().contains(q) ||
                            e.englishGloss.toLowerCase().contains(q);
                      }).toList();

                if (visible.isEmpty) {
                  return EmptyView(
                    icon: Icons.bookmark_outline,
                    message: l10n.vocabEmpty,
                    hint: entries.isEmpty ? l10n.vocabEmptyHint : null,
                  );
                }

                return ListView.builder(
                  itemCount: visible.length,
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
    ScaffoldMessenger.of(ctx).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(ctx)!.vocabDeletedSnackbar),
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
