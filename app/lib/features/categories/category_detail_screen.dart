/// Category detail screen for Lexi Loom.
///
/// Shows a scrollable list of all headwords linked to one category in the
/// current dictionary language. Tapping a headword navigates to [WordDetailScreen].
/// Supports Core/Full vocabulary mode via [vocabModeProvider].
///
/// Architecture position: features/categories layer — routed to by
/// [kRouteCategoryDetail] in core/router.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/router.dart';
import '../../data/category_repository_provider.dart';
import '../../data/models/headword.dart';
import '../../data/settings_providers.dart';
import '../../l10n/app_localizations.dart';
import '../browse/headword_tile.dart';
import '../word_detail/word_detail_args.dart';
import 'category_detail_args.dart';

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
    final repo = ref.watch(categoryRepositoryProvider(args.dictLang));

    if (repo == null) {
      return Scaffold(
        appBar: AppBar(title: Text(args.categoryName)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(args.categoryName)),
      body: _CategoryHeadwordList(
        args: args,
        coreOnly: coreOnly,
        emptyLabel: l10n.categoriesEmptyCategory,
      ),
    );
  }
}

/// Async loader + list for a category's headwords.
///
/// Uses [FutureBuilder] to load all headwords for the category once; the list
/// is small enough (typically < 300 headwords even in Full mode) to avoid
/// paging complexity.
class _CategoryHeadwordList extends ConsumerWidget {
  const _CategoryHeadwordList({
    required this.args,
    required this.coreOnly,
    required this.emptyLabel,
  });

  final CategoryDetailArgs args;
  final bool coreOnly;
  final String emptyLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(categoryRepositoryProvider(args.dictLang));
    if (repo == null) return const Center(child: CircularProgressIndicator());

    return FutureBuilder<List<Headword>>(
      // Rebuilds whenever coreOnly changes by using a unique key.
      key: ValueKey('${args.categoryId}/$coreOnly'),
      future: repo.listHeadwordsForCategory(
        categoryId: args.categoryId,
        coreOnly: coreOnly,
      ),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }

        final List<Headword> headwords = snapshot.data ?? const [];
        if (headwords.isEmpty) {
          return Center(
            child: Text(
              emptyLabel,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          );
        }

        return ListView.builder(
          itemCount: headwords.length,
          itemBuilder: (context, index) {
            final Headword hw = headwords[index];
            return HeadwordTile(
              headword: hw,
              onTap: () => context.pushNamed(
                kRouteWordDetail,
                extra: WordDetailArgs(text: hw.text, dictLang: args.dictLang),
              ),
            );
          },
        );
      },
    );
  }
}
