/// Riverpod providers that back the Explore screen's content shelves.
///
/// Each shelf provider fetches a small preview list (at most [kShelfPreviewLimit]
/// items) for one shelf section.  Separate "see all" actions navigate to the
/// full screen for that data type.
///
/// Architecture position: features/browse layer — watched by [ExploreScreen].
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/category_repository_provider.dart';
import '../../data/lemma_repository_provider.dart';
import '../../data/models/category_info.dart';
import '../../data/models/headword.dart';
import '../../data/repositories/history_repository.dart';
import '../../data/repositories/vocab_repository.dart';
import '../../data/user_database.dart';
import '../../data/user_database_provider.dart';

/// Maximum number of items shown in each shelf preview row.
const int kShelfPreviewLimit = 10;

// ── Level shelf ───────────────────────────────────────────────────────────────

/// Argument bundle for [levelHeadwordsProvider].
///
/// Pairs [level] (1–6) with [dictLang] so the family cache stays correct when
/// the user changes the dictionary language.
class LevelShelfArgs {
  /// Creates the argument bundle.
  const LevelShelfArgs({required this.level, required this.dictLang});

  /// 1-based frequency band: Level 1 = ranks 1–500, Level 6 = ranks 2501–3000.
  final int level;

  /// BCP-47 dictionary language code (e.g. 'de').
  final String dictLang;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LevelShelfArgs &&
          runtimeType == other.runtimeType &&
          level == other.level &&
          dictLang == other.dictLang;

  @override
  int get hashCode => Object.hash(level, dictLang);

  @override
  String toString() => 'LevelShelfArgs(level: $level, lang: $dictLang)';
}

/// Preview headwords for one frequency-band level chip on the Explore shelf.
///
/// Returns the first [kShelfPreviewLimit] headwords whose freq_rank falls
/// within the band for [LevelShelfArgs.level].  Returns an empty list while
/// the pack is loading or if the level has no headwords.
final levelHeadwordsProvider =
    FutureProvider.autoDispose.family<List<Headword>, LevelShelfArgs>((
      ref,
      args,
    ) async {
      ref.keepAlive();
      final repo = ref.watch(lemmaRepositoryProvider(args.dictLang));
      if (repo == null) return const [];
      return repo.headwordsForLevel(args.level, limit: kShelfPreviewLimit);
    });

// ── Category shelf ────────────────────────────────────────────────────────────

/// Argument bundle for [categoriesShelfProvider].
class CategoriesShelfArgs {
  /// Creates the argument bundle.
  const CategoriesShelfArgs({required this.dictLang, required this.uiLang});

  /// BCP-47 dictionary language code (e.g. 'de').
  final String dictLang;

  /// UI language code for localised category names (e.g. 'en').
  final String uiLang;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CategoriesShelfArgs &&
          runtimeType == other.runtimeType &&
          dictLang == other.dictLang &&
          uiLang == other.uiLang;

  @override
  int get hashCode => Object.hash(dictLang, uiLang);
}

/// All category entries for the Explore shelf's "By Category" section.
///
/// Returns the full category list; the shelf widget clips to [kShelfPreviewLimit].
/// Cached with [ref.keepAlive] since the category list changes only on pack
/// rebuild.
final categoriesShelfProvider =
    FutureProvider.autoDispose.family<List<CategoryInfo>, CategoriesShelfArgs>((
      ref,
      args,
    ) async {
      ref.keepAlive();
      final repo = ref.watch(categoryRepositoryProvider(args.dictLang));
      if (repo == null) return const [];
      return repo.listCategories(uiLang: args.uiLang);
    });

// ── Recently viewed shelf ─────────────────────────────────────────────────────

/// Argument bundle for [recentlyViewedShelfProvider].
class RecentlyViewedShelfArgs {
  /// Creates the argument bundle.
  const RecentlyViewedShelfArgs({required this.dictLang});

  /// BCP-47 dictionary language code used to filter the history table.
  final String dictLang;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RecentlyViewedShelfArgs &&
          runtimeType == other.runtimeType &&
          dictLang == other.dictLang;

  @override
  int get hashCode => dictLang.hashCode;
}

/// Stream of the most-recently-viewed headword texts for [dictLang].
///
/// Reacts to history changes (new words opened) so the shelf updates live
/// without manual refresh.  Clipped to [kShelfPreviewLimit] items.
final recentlyViewedShelfProvider = StreamProvider.autoDispose
    .family<List<String>, RecentlyViewedShelfArgs>((ref, args) async* {
      final repo = ref.watch(historyRepositoryProvider);
      await for (final entries in repo.watchAll()) {
        final filtered = entries
            .where((e) => e.lang == args.dictLang)
            .map((e) => e.lemmaText)
            .toSet()
            .take(kShelfPreviewLimit)
            .toList();
        yield filtered;
      }
    });

// ── Saved words shelf ─────────────────────────────────────────────────────────

/// Argument bundle for [savedShelfProvider].
class SavedShelfArgs {
  /// Creates the argument bundle.
  const SavedShelfArgs({required this.dictLang});

  /// BCP-47 dictionary language code used to filter the vocab table.
  final String dictLang;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SavedShelfArgs &&
          runtimeType == other.runtimeType &&
          dictLang == other.dictLang;

  @override
  int get hashCode => dictLang.hashCode;
}

/// Stream of the most-recently-saved headword texts for [dictLang].
///
/// Reacts to vocab changes so the shelf updates live.  Clipped to
/// [kShelfPreviewLimit] items and uses the vocab stream directly since the
/// [VocabRepository] already applies ordering (most recently added first).
final savedShelfProvider = StreamProvider.autoDispose
    .family<List<String>, SavedShelfArgs>((ref, args) async* {
      final repo = ref.watch(vocabRepositoryProvider);
      await for (final entries in repo.watchAll(language: args.dictLang)) {
        yield entries
            .map((e) => e.headwordText)
            .take(kShelfPreviewLimit)
            .toList();
      }
    });

// ── A-Z row status sets ───────────────────────────────────────────────────────

/// Stream of the set of saved headword texts for [dictLang].
///
/// Used by [HeadwordTile] to show a "saved" status dot for words the user
/// has added to their vocabulary.
final savedHeadwordTextsProvider =
    StreamProvider.family<Set<String>, String>((ref, dictLang) async* {
      final VocabRepository repo = ref.watch(vocabRepositoryProvider);
      await for (final List<VocabEntry> entries
          in repo.watchAll(language: dictLang)) {
        yield entries.map((e) => e.headwordText).toSet();
      }
    });

/// Stream of the set of mastered headword texts for [dictLang].
///
/// A word is mastered when its [VocabEntry.masteredAt] is non-null.
final masteredHeadwordTextsProvider =
    StreamProvider.family<Set<String>, String>((ref, dictLang) async* {
      final VocabRepository repo = ref.watch(vocabRepositoryProvider);
      await for (final List<VocabEntry> entries
          in repo.watchAll(language: dictLang)) {
        yield entries
            .where((e) => e.masteredAt != null)
            .map((e) => e.headwordText)
            .toSet();
      }
    });

/// Stream of the set of seen headword texts for [dictLang].
///
/// A word is "seen" when it appears in the history for the given language.
final seenHeadwordTextsProvider =
    StreamProvider.family<Set<String>, String>((ref, dictLang) async* {
      final HistoryRepository repo = ref.watch(historyRepositoryProvider);
      await for (final List<HistoryData> entries in repo.watchAll()) {
        yield entries
            .where((e) => e.lang == dictLang)
            .map((e) => e.lemmaText)
            .toSet();
      }
    });
