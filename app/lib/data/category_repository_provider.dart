/// Riverpod provider for the [CategoryRepository] per dictionary language.
///
/// Returns null when either the base.db or the pack for the requested language
/// is not yet open. Callers must handle the null case gracefully.
///
/// Architecture position: data layer — imported by category feature widgets.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'pack_manager_provider.dart';
import 'repositories/category_repository.dart';
import 'repositories/sqlite_category_repository.dart';

/// Family provider that returns a [CategoryRepository] for [dictLang], or null.
///
/// Both the base database and the language pack must be open; if either is
/// absent (pack not installed, manager still loading) the provider returns null.
///
/// Usage:
/// ```dart
/// final repo = ref.watch(categoryRepositoryProvider(dictLang));
/// if (repo == null) return; // pack not loaded yet
/// ```
final categoryRepositoryProvider = Provider.family<CategoryRepository?, String>(
  (ref, dictLang) {
    final pm = ref.watch(packManagerProvider);
    final manager = pm.asData?.value;
    if (manager == null) return null;
    final packDb = manager.packFor(dictLang);
    if (packDb == null) return null;
    return SqliteCategoryRepository(
      baseDb: manager.baseDb,
      packDb: packDb,
      baseDbPath: manager.baseDbPath,
      packDbPath: manager.packPathFor(dictLang),
    );
  },
);
