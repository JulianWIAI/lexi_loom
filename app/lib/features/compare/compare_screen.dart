/// Compare screen for Lexi Loom.
///
/// Shows up to [kCompareMaxWords] words in a side-by-side grid: columns are the
/// chosen words, rows are the dictionary language plus selected target languages.
/// A "looks similar" tint + icon highlights cells whose translation text is
/// visually similar to the reference word (the headword in its dict language).
///
/// A search field at the top lets the user add more words without returning to
/// Browse. The screen reads the compare tray from [compareTrayProvider] and
/// delegates similarity scoring to [WordSimilarity].
///
/// Grid layout
/// -----------
///   col 0 (pinned): language labels
///   col 1-N (scrollable): one column per [CompareEntry]
///
/// Each cell is [_kCellHeight] dp tall; the header row is [_kHeaderHeight] dp.
/// Fixed heights avoid the O(n²) cost of [IntrinsicHeight] for a small grid
/// (at most 7 rows × 4 columns = 28 cells).
///
/// Architecture position: features/compare layer — routed to by [kRouteCompare].
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart' show kCompareMaxWords;
import '../../data/lemma_repository_provider.dart';
import '../../data/models/headword.dart';
import '../../data/models/word_detail.dart';
import '../../data/settings_providers.dart';
import '../../features/word_detail/word_detail_args.dart';
import '../../features/word_detail/word_detail_providers.dart';
import '../../services/word_similarity.dart';
import 'compare_entry.dart';
import 'compare_tray_notifier.dart';

// ── Layout constants ──────────────────────────────────────────────────────────

/// Height of the word-header row (column headings).
const double _kHeaderHeight = 72.0;

/// Height of each language data row.
const double _kCellHeight = 72.0;

/// Width of the pinned language-label column.
const double _kLangColWidth = 56.0;

/// Width of each word column.
const double _kWordColWidth = 140.0;

/// Debounce delay before firing the search query (milliseconds).
const int _kDebounceMsec = 150;

/// Maximum search results shown in the add-word dropdown.
const int _kSearchLimit = 10;

// ── Screen ────────────────────────────────────────────────────────────────────

/// Compare screen: side-by-side word grid with optional similarity highlights.
class CompareScreen extends ConsumerStatefulWidget {
  /// Creates the compare screen.
  const CompareScreen({super.key});

  @override
  ConsumerState<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends ConsumerState<CompareScreen> {
  final TextEditingController _addController = TextEditingController();
  final LayerLink _layerLink = LayerLink();
  OverlayEntry? _overlay;
  Timer? _debounce;

  @override
  void dispose() {
    _addController.dispose();
    _debounce?.cancel();
    _removeOverlay();
    super.dispose();
  }

  // ── Search overlay ────────────────────────────────────────────────────────

  void _removeOverlay() {
    _overlay?.remove();
    _overlay = null;
  }

  /// Fires a debounced search and shows matching headwords in a dropdown.
  void _onSearchChanged(String query) {
    _debounce?.cancel();
    if (query.trim().isEmpty) {
      _removeOverlay();
      return;
    }
    _debounce = Timer(const Duration(milliseconds: _kDebounceMsec), () async {
      final String dictLang =
          ref.read(dictLanguageProvider).asData?.value ?? 'en';
      final repo = ref.read(lemmaRepositoryProvider(dictLang));
      if (repo == null) return;
      final List<Headword> results = await repo.searchHeadwords(
        query: query.trim(),
        limit: _kSearchLimit,
        coreOnly: false,
      );
      if (!mounted) return;
      _showDropdown(results, dictLang);
    });
  }

  void _showDropdown(List<Headword> results, String dictLang) {
    _removeOverlay();
    if (results.isEmpty) return;

    _overlay = OverlayEntry(
      builder: (BuildContext ctx) => Positioned(
        width: 300,
        child: CompositedTransformFollower(
          link: _layerLink,
          showWhenUnlinked: false,
          offset: const Offset(0, 48),
          child: Material(
            elevation: 4,
            borderRadius: BorderRadius.circular(8),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: results.length,
              itemBuilder: (BuildContext _, int i) {
                final Headword hw = results[i];
                return ListTile(
                  dense: true,
                  title: Text(hw.text),
                  onTap: () {
                    _addController.clear();
                    _removeOverlay();
                    final bool added = ref
                        .read(compareTrayProvider.notifier)
                        .add(
                          CompareEntry(text: hw.text, dictLang: dictLang),
                        );
                    if (!added && mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ref.read(compareTrayProvider).isFull
                                ? 'Tray full — remove a word first'
                                : '"${hw.text}" is already in the tray',
                          ),
                        ),
                      );
                    }
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
    Overlay.of(context).insert(_overlay!);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final CompareTrayState tray = ref.watch(compareTrayProvider);
    final List<String> targetLangs =
        ref.watch(targetLanguagesProvider).asData?.value ?? [];
    final String dictLang =
        ref.watch(dictLanguageProvider).asData?.value ?? 'en';
    final bool showSimilarity =
        ref.watch(showSimilarityProvider).asData?.value ?? true;

    // All language rows: dict lang first, then targets.
    final List<String> allLangs = [
      dictLang,
      ...targetLangs.where((l) => l != dictLang),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Compare'),
        actions: [
          if (tray.entries.isNotEmpty)
            TextButton.icon(
              onPressed: () =>
                  ref.read(compareTrayProvider.notifier).clear(),
              icon: const Icon(Icons.clear_all),
              label: const Text('Clear all'),
            ),
        ],
      ),
      body: Column(
        children: [
          // ── Add-word search field ──────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: CompositedTransformTarget(
              link: _layerLink,
              child: TextField(
                controller: _addController,
                decoration: InputDecoration(
                  hintText: tray.isFull
                      ? 'Tray full ($kCompareMaxWords words max)'
                      : 'Add a word…',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _addController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close),
                          tooltip: 'Clear',
                          onPressed: () {
                            _addController.clear();
                            _removeOverlay();
                          },
                        )
                      : null,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
                enabled: !tray.isFull,
                onChanged: _onSearchChanged,
              ),
            ),
          ),

          // ── Grid ──────────────────────────────────────────────────────────
          Expanded(
            child: tray.entries.isEmpty
                ? Center(
                    child: Text(
                      'Add two or more words to compare them.',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  )
                : _CompareGrid(
                    entries: tray.entries,
                    allLangs: allLangs,
                    dictLang: dictLang,
                    showSimilarity: showSimilarity,
                  ),
          ),
        ],
      ),
    );
  }
}

// ── Grid ──────────────────────────────────────────────────────────────────────

/// Side-by-side grid: rows = languages, columns = compare entries.
class _CompareGrid extends ConsumerWidget {
  const _CompareGrid({
    required this.entries,
    required this.allLangs,
    required this.dictLang,
    required this.showSimilarity,
  });

  final List<CompareEntry> entries;
  final List<String> allLangs;
  final String dictLang;
  final bool showSimilarity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme colors = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Pinned language column ─────────────────────────────────────────
          SizedBox(
            width: _kLangColWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Empty top-left cell aligns with word headers.
                SizedBox(height: _kHeaderHeight),
                for (final String lang in allLangs)
                  _LangCell(lang: lang, height: _kCellHeight),
              ],
            ),
          ),

          // Thin divider between lang col and word columns.
          VerticalDivider(
            thickness: 1,
            width: 1,
            color: colors.outlineVariant,
          ),

          // ── Scrollable word columns ───────────────────────────────────────
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final CompareEntry entry in entries)
                    _WordColumn(
                      entry: entry,
                      allLangs: allLangs,
                      dictLang: dictLang,
                      showSimilarity: showSimilarity,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Language cell (pinned column) ─────────────────────────────────────────────

/// One cell in the pinned language column.
class _LangCell extends StatelessWidget {
  const _LangCell({required this.lang, required this.height});

  final String lang;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: _kLangColWidth,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Text(
          lang.toUpperCase(),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
      ),
    );
  }
}

// ── Word column ───────────────────────────────────────────────────────────────

/// One vertical column for a single compare entry.
///
/// Shows a header (word text + remove button) and one cell per language.
class _WordColumn extends ConsumerWidget {
  const _WordColumn({
    required this.entry,
    required this.allLangs,
    required this.dictLang,
    required this.showSimilarity,
  });

  final CompareEntry entry;
  final List<String> allLangs;
  final String dictLang;
  final bool showSimilarity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Fetch the full word detail (isolate-backed; shows loading per-cell).
    final AsyncValue<WordDetail> detailAsync = ref.watch(
      wordDetailProvider(
        WordDetailArgs(text: entry.text, dictLang: entry.dictLang),
      ),
    );

    return SizedBox(
      width: _kWordColWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Column header (word + remove button) ──────────────────────────
          _WordHeader(entry: entry),

          // ── One cell per language row ──────────────────────────────────────
          for (final String lang in allLangs)
            _TranslationCell(
              entry: entry,
              lang: lang,
              detailAsync: detailAsync,
              showSimilarity: showSimilarity,
            ),
        ],
      ),
    );
  }
}

// ── Column header ─────────────────────────────────────────────────────────────

class _WordHeader extends ConsumerWidget {
  const _WordHeader({required this.entry});

  final CompareEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Container(
      height: _kHeaderHeight,
      width: _kWordColWidth,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        border: Border(
          bottom: BorderSide(color: colors.outlineVariant),
          right: BorderSide(color: colors.outlineVariant),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  entry.text,
                  style: Theme.of(context).textTheme.titleSmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              // Remove button.
              InkWell(
                onTap: () =>
                    ref.read(compareTrayProvider.notifier).remove(entry),
                borderRadius: BorderRadius.circular(12),
                child: Tooltip(
                  message: 'Remove from compare',
                  child: Icon(
                    Icons.close,
                    size: 16,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          Text(
            entry.dictLang.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}

// ── Translation cell ──────────────────────────────────────────────────────────

/// One cell in the grid: shows the translation (or headword) for [lang].
class _TranslationCell extends StatelessWidget {
  const _TranslationCell({
    required this.entry,
    required this.lang,
    required this.detailAsync,
    required this.showSimilarity,
  });

  final CompareEntry entry;
  final String lang;
  final AsyncValue<WordDetail> detailAsync;
  final bool showSimilarity;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;

    return switch (detailAsync) {
      AsyncLoading() => _cellFrame(
          context,
          colors,
          child: const Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
      AsyncError() => _cellFrame(
          context,
          colors,
          child: Icon(
            Icons.error_outline,
            size: 20,
            color: colors.error,
          ),
        ),
      AsyncData(:final value) => _buildDataCell(context, colors, value),
    };
  }

  Widget _buildDataCell(
    BuildContext context,
    ColorScheme colors,
    WordDetail detail,
  ) {
    // For the dict lang row, show the headword itself.
    if (lang == entry.dictLang) {
      return _cellFrame(
        context,
        colors,
        child: _CellContent(
          primaryText: detail.text,
          secondaryText:
              detail.posSections.isNotEmpty ? detail.posSections.first.pos : '',
          similarity: SimilarityResult.none, // reference word — no highlight
          colors: colors,
        ),
      );
    }

    // For target lang rows, pick the first translation from the first
    // non-no-translation sense group of the first POS section.
    String? translationText;
    String? article;
    for (final section in detail.posSections) {
      for (final group in section.senseGroups) {
        if (group.isNoTranslation) continue;
        final translations = group.translationsByLang[lang];
        if (translations != null && translations.isNotEmpty) {
          translationText = translations.first.lemmaText;
          article = translations.first.article;
          break;
        }
      }
      if (translationText != null) break;
    }

    if (translationText == null) {
      return _cellFrame(
        context,
        colors,
        child: Text(
          '—',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
        ),
      );
    }

    // Compute similarity between the reference word and this translation.
    final SimilarityResult similarity = showSimilarity
        ? WordSimilarity.compute(entry.text, translationText)
        : SimilarityResult.none;

    return _cellFrame(
      context,
      colors,
      similarity: similarity,
      child: _CellContent(
        primaryText: translationText,
        secondaryText: article,
        similarity: similarity,
        colors: colors,
      ),
    );
  }

  Widget _cellFrame(
    BuildContext context,
    ColorScheme colors, {
    SimilarityResult? similarity,
    required Widget child,
  }) {
    // Tint the cell background when similar (accessibility: tint + icon, never color alone).
    Color? bgColor;
    if (similarity != null && similarity.isSimilar) {
      bgColor = similarity.level == SimilarityLevel.high
          ? colors.primaryContainer.withValues(alpha: 0.35)
          : colors.tertiaryContainer.withValues(alpha: 0.25);
    }

    return Container(
      height: _kCellHeight,
      width: _kWordColWidth,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(
          bottom: BorderSide(color: colors.outlineVariant),
          right: BorderSide(color: colors.outlineVariant),
        ),
      ),
      child: child,
    );
  }
}

// ── Cell content ──────────────────────────────────────────────────────────────

/// Content inside one translation cell: text + optional article + similarity icon.
class _CellContent extends StatelessWidget {
  const _CellContent({
    required this.primaryText,
    required this.secondaryText,
    required this.similarity,
    required this.colors,
  });

  final String primaryText;
  final String? secondaryText;
  final SimilarityResult similarity;
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                primaryText,
                style: textTheme.bodyMedium,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            // Similarity icon: shown alongside tint (never color alone).
            if (similarity.isSimilar)
              Tooltip(
                message: 'Looks similar to the reference word '
                    '(spelling only — not necessarily related)',
                child: Semantics(
                  label: 'Looks similar',
                  child: Icon(
                    Icons.link,
                    size: 14,
                    color: similarity.level == SimilarityLevel.high
                        ? colors.primary
                        : colors.tertiary,
                  ),
                ),
              ),
          ],
        ),
        if (secondaryText != null && secondaryText!.isNotEmpty)
          Text(
            secondaryText!,
            style: textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
            overflow: TextOverflow.ellipsis,
          ),
      ],
    );
  }
}
