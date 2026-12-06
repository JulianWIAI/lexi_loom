/// Route arguments for the category detail screen.
///
/// Passed via go_router's [state.extra] when navigating to [kRouteCategoryDetail].
///
/// Architecture position: features/categories layer — shared by router and
/// category detail screen.
library;

import 'package:flutter/foundation.dart';

/// Carries the category identity and context needed by [CategoryDetailScreen].
@immutable
class CategoryDetailArgs {
  /// Creates category detail arguments.
  ///
  /// [categoryId] is the base.db primary key.
  /// [categoryName] is the localised display name shown in the AppBar.
  /// [dictLang] is the BCP-47 code of the current dictionary language.
  const CategoryDetailArgs({
    required this.categoryId,
    required this.categoryName,
    required this.dictLang,
  });

  /// Primary key from the base.db [category] table.
  final int categoryId;

  /// Localised display name shown in the AppBar title.
  final String categoryName;

  /// BCP-47 code of the dictionary language for this detail view.
  final String dictLang;
}
