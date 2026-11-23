/// Category detail screen for Lexi Loom.
///
/// Shows a scrollable list of all headwords linked to one category in the
/// current dictionary language. Tapping a headword navigates to [WordDetailScreen].
/// Supports Core/Full vocabulary mode via [vocabModeProvider].
///
/// The headword list is loaded via [categoryHeadwordsProvider] which keeps the
/// result cached across back-navigations so returning from the word detail
/// screen does not re-run the database query.
///
/// Architecture position: features/categories layer — routed to by
/// [kRouteCategoryDetail] in core/router.dart.
library;

import 'dart:math' show min;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/router.dart';
import '../../data/category_headwords_provider.dart';
import '../../data/models/headword.dart';
import '../../data/settings_providers.dart';
import '../../l10n/app_localizations.dart';
import '../browse/headword_tile.dart';
import '../learn/path/save_as_list_button.dart';
import '../word_detail/word_detail_args.dart';
import 'category_detail_args.dart';

/// Number of headwords shown per page before the "Show more" button appears.
const int _kPageSize = 50;

/// Screen listing all headwords for one category.
///
/// [args] carries the category identity and dictionary language from the route.
class CategoryDetailScreen extends ConsumerWidget {
  /// Creates the category detail screen.
  const CategoryDetailScreen({super.key, required this.args});

  /// Route arguments specifying which category and language to show.
  final CategoryDetailArgs args;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final bool coreOnly =
        ref.watch(vocabModeProvider).asData?.value == kVocabModeCore;

    // Also watch headwords here so the AppBar action can pass them to the
    // save-as-list dialog without a separate provider subscription.
    final headwordsAsync = ref.watch(
      categoryHeadwordsProvider(
        CategoryHeadwordsArgs(
          categoryId: args.categoryId,
          coreOnly: coreOnly,
          dictLang: args.dictLang,
        ),
      ),
    );
    final List<Headword> headwords = headwordsAsync.asData?.value ?? [];

    return Scaffold(
      appBar: AppBar(
        title: Text(args.categoryName),
        actions: [
          // Save all headwords in this category as a study list.
          // Hidden for English (English is the pivot/gloss language, not studied).
          if (headwords.isNotEmpty && args.dictLang != 'en')
            Tooltip(
              message: 'Save category as study list',
              child: IconButton(
                icon: const Icon(Icons.playlist_add_outlined),
                onPressed: () => SaveAsListButton.showSaveDialog(
                  context: context,
                  defaultName: args.categoryName,
                  language: args.dictLang,
                  words: headwords
                      .map(
                        (h) => (
                          headwordText: h.text,
                          englishGloss: '',
                          freqRank: h.freqRank,
                        ),
                      )
                      .toList(),
                  source: 'category',
                ),
              ),
            ),
        ],
      ),
      body: _CategoryHeadwordList(
        args: args,
        coreOnly: coreOnly,
        emptyLabel: l10n.categoriesEmptyCategory,
      ),
    );
  }
}

/// Paged list widget for a category's headwords, backed by [categoryHeadwordsProvider].
///
/// Extends [ConsumerStatefulWidget] to track the [_visibleCount] page state
/// locally.  The count resets whenever [args] or [coreOnly] changes so a new
/// category or mode toggle always starts at the first page.
class _CategoryHeadwordList extends ConsumerStatefulWidget {
  const _CategoryHeadwordList({
    required this.args,
    required this.coreOnly,
    required this.emptyLabel,
  });

  final CategoryDetailArgs args;
  final bool coreOnly;
  final String emptyLabel;

  @override
  ConsumerState<_CategoryHeadwordList> createState() =>
      _CategoryHeadwordListState();
}

class _CategoryHeadwordListState extends ConsumerState<_CategoryHeadwordList> {
  /// Number of headwords currently visible.  Grows by [_kPageSize] on each
  /// "Show more" tap.
  int _visibleCount = _kPageSize;

  @override
  void didUpdateWidget(_CategoryHeadwordList old) {
    super.didUpdateWidget(old);
    // Reset to first page whenever the query args change.
    if (old.args.categoryId != widget.args.categoryId ||
        old.args.dictLang != widget.args.dictLang ||
        old.coreOnly != widget.coreOnly) {
      _visibleCount = _kPageSize;
    }
  }

  @override
  Widget build(BuildContext context) {
    final providerArgs = CategoryHeadwordsArgs(
      categoryId: widget.args.categoryId,
      coreOnly: widget.coreOnly,
      dictLang: widget.args.dictLang,
    );
    final AsyncValue<List<Headword>> headwordsAsync = ref.watch(
      categoryHeadwordsProvider(providerArgs),
    );

    return switch (headwordsAsync) {
      AsyncLoading() => const Center(child: CircularProgressIndicator()),
      AsyncError(:final error) => Center(child: Text('Error: $error')),
      AsyncData(:final value) => _buildList(context, value),
    };
  }

  Widget _buildList(BuildContext context, List<Headword> headwords) {
    if (headwords.isEmpty) {
      return Center(
        child: Text(
          widget.emptyLabel,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      );
    }

    // Japanese display mode: watched only for Japanese packs.
    final String? jaMode = widget.args.dictLang == 'ja'
        ? (ref.watch(japaneseDisplayProvider).asData?.value ??
              kJapaneseDisplayKanaRomaji)
        : null;

    final int visible = min(_visibleCount, headwords.length);
    final int remaining = headwords.length - visible;
    // Add one extra item slot for the "Show more" button when list is paged.
    final int itemCount = visible + (remaining > 0 ? 1 : 0);

    return ListView.builder(
      itemCount: itemCount,
      itemBuilder: (context, index) {
        if (index >= visible) {
          // "Show N more" button — tapping extends the visible window.
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
            child: OutlinedButton(
              onPressed: () => setState(() => _visibleCount += _kPageSize),
              child: Text('Show $remaining more'),
            ),
          );
        }
        final Headword hw = headwords[index];
        return HeadwordTile(
          headword: hw,
          dictLang: widget.args.dictLang,
          japaneseDisplayMode: jaMode,
          onTap: () => context.pushNamed(
            kRouteWordDetail,
            extra: WordDetailArgs(
              text: hw.text,
              dictLang: widget.args.dictLang,
            ),
          ),
        );
      },
    );
  }
}
