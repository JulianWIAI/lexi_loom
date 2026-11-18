/// Riverpod provider for the [LemmaRepository] per language.
///
/// Returns null when the pack for the requested language is not yet open
/// (e.g. while [packManagerProvider] is still loading, or the pack is not
/// installed). Callers should handle the null case gracefully.
///
/// Architecture position: data layer — imported by [BrowseScreen] and any
/// other widget that needs to query headwords.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'pack_manager_provider.dart';
import 'repositories/lemma_repository.dart';
import 'repositories/sqlite_lemma_repository.dart';

/// Family provider that returns a [LemmaRepository] for [langCode], or null.
///
/// Usage:
/// ```dart
/// final repo = ref.watch(lemmaRepositoryProvider('en'));
/// if (repo == null) return; // pack not loaded yet
/// ```
final lemmaRepositoryProvider = Provider.family<LemmaRepository?, String>((
  ref,
  langCode,
) {
  // Watch the pack manager — rebuilds whenever the manager loads or reloads.
  final pm = ref.watch(packManagerProvider);
  final db = pm.asData?.value.packFor(langCode);
  if (db == null) return null;
  return SqliteLemmaRepository(db);
});
