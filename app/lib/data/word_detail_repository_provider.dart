/// Riverpod provider for the [WordDetailRepository] per dictionary language.
///
/// Returns null when the [PackManager] is not yet loaded. The provider is
/// a family keyed by [langCode] so each language gets its own cached instance.
///
/// Architecture position: data layer — imported by [wordDetailProvider] in
/// features/word_detail/word_detail_providers.dart.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'pack_manager_provider.dart';
import 'repositories/sqlite_word_detail_repository.dart';
import 'repositories/word_detail_repository.dart';

/// Family provider that returns a [WordDetailRepository] for [langCode], or null.
///
/// Returns null while [packManagerProvider] is still loading.
/// Once loaded, the repository is shared for the lifetime of the provider scope.
///
/// Usage:
/// ```dart
/// final repo = ref.watch(wordDetailRepositoryProvider('en'));
/// if (repo == null) throw StateError('Pack not available');
/// ```
final wordDetailRepositoryProvider =
    Provider.family<WordDetailRepository?, String>((ref, langCode) {
      // Watch the pack manager — rebuilds whenever the manager loads or reloads.
      final pm = ref.watch(packManagerProvider);
      final pmValue = pm.asData?.value;
      if (pmValue == null) return null;
      return SqliteWordDetailRepository(
        baseDb: pmValue.baseDb,
        packManager: pmValue,
      );
    });
