/// Abstract interface for category repository operations.
///
/// Defines the contract for querying category metadata and category headwords.
/// The concrete implementation [SqliteCategoryRepository] queries the base.db
/// (for category and concept_category tables) and a language pack db (for
/// lemma rows). Tests inject in-memory fixture databases.
///
/// Architecture position: data/repositories layer — consumed by
/// [categoryRepositoryProvider] and category feature widgets.
library;

import '../models/category_info.dart';
import '../models/headword.dart';

/// Repository contract for category listing and category headword queries.
abstract class CategoryRepository {
  /// Returns all categories with names in [uiLang], sorted by [sort_order].
  ///
  /// Falls back to English when no row exists for [uiLang] in [category_name],
  /// then to the [category.key] if neither localisation is present.
  Future<List<CategoryInfo>> listCategories({required String uiLang});

  /// Returns all headwords linked to [categoryId] in the dictionary language.
  ///
  /// [coreOnly] restricts results to Core 3 000 lemmas when true.
  /// Results are sorted by [text_sort] (A-Z for Latin scripts).
  Future<List<Headword>> listHeadwordsForCategory({
    required int categoryId,
    required bool coreOnly,
  });
}
