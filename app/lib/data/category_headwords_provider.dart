/// Riverpod provider for the headword list of one category.
///
/// Wraps [CategoryRepository.listHeadwordsForCategory] in a cached
/// [FutureProvider] so the result survives navigation — tapping a word,
/// reading its detail, and pressing Back does not re-run the 150 ms query.
/// [ref.keepAlive] keeps the value in memory for the lifetime of the app
/// (at most ~30 categories × small list = negligible memory cost).
///
/// Architecture position: data layer — watched by [CategoryDetailScreen].
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'category_repository_provider.dart';
import 'models/headword.dart';

/// Immutable argument bundle for [categoryHeadwordsProvider].
///
/// Riverpod family caching requires the arg type to implement [==] and
/// [hashCode], so identical (categoryId, coreOnly, dictLang) tuples reuse
/// the same cached provider instance.
@immutable
class CategoryHeadwordsArgs {
  /// Creates the argument bundle.
  const CategoryHeadwordsArgs({
    required this.categoryId,
    required this.coreOnly,
    required this.dictLang,
  });

  /// Primary key of the category in base.db.
  final int categoryId;

  /// Whether to restrict results to the core 3 000 headwords.
  final bool coreOnly;

  /// BCP-47 code of the dictionary language (e.g. 'de').
  final String dictLang;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CategoryHeadwordsArgs &&
          runtimeType == other.runtimeType &&
          categoryId == other.categoryId &&
          coreOnly == other.coreOnly &&
          dictLang == other.dictLang;

  @override
  int get hashCode => Object.hash(categoryId, coreOnly, dictLang);

  @override
  String toString() =>
      'CategoryHeadwordsArgs(cat: $categoryId, core: $coreOnly, lang: $dictLang)';
}

/// Cached future provider for the headword list of one category.
///
/// Usage:
/// ```dart
/// final hw = ref.watch(categoryHeadwordsProvider(CategoryHeadwordsArgs(
///   categoryId: args.categoryId,
///   coreOnly: coreOnly,
///   dictLang: args.dictLang,
/// )));
/// ```
///
/// Returns an empty list if the [CategoryRepository] is not yet ready
/// (pack still loading).  The provider is marked autoDispose so Riverpod
/// can free it if memory pressure requires, but [ref.keepAlive] prevents
/// disposal while the app is alive so navigation Back does not re-query.
final categoryHeadwordsProvider = FutureProvider.autoDispose
    .family<List<Headword>, CategoryHeadwordsArgs>((ref, args) async {
      // Persist the result even when no widgets are watching (e.g. user navigated
      // to word detail and back).  Category lists are short; memory cost is trivial.
      ref.keepAlive();

      final repo = ref.watch(categoryRepositoryProvider(args.dictLang));
      if (repo == null) {
        // Pack not yet open — return empty; screen shows loading indicator.
        if (!kReleaseMode) {
          debugPrint(
            '[LexiLoom] categoryHeadwordsProvider: repo null for ${args.dictLang}',
          );
        }
        return const [];
      }

      return repo.listHeadwordsForCategory(
        categoryId: args.categoryId,
        coreOnly: args.coreOnly,
      );
    });
