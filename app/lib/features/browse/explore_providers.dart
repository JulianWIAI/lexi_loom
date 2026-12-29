/// Riverpod providers for the Explore (Dictionary hero) header.
///
/// [wordOfTheDayProvider] returns a deterministic core headword for today's
/// date.  [exploreStatsProvider] streams the user's explore progress (how many
/// distinct core headwords they have opened) for a given language.
///
/// Architecture position: features/browse layer.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/headword.dart';
import '../../data/repositories/history_repository.dart';
import '../../data/repositories/lemma_repository.dart';
import '../../data/lemma_repository_provider.dart';
import '../../data/user_database_provider.dart';

// ── ExploreStats ──────────────────────────────────────────────────────────────

/// Snapshot of the user's explore progress for one language.
///
/// [explored] is the number of distinct core headwords the user has opened.
/// [total] is the total number of core headwords in the pack.
class ExploreStats {
  /// Creates an explore stats snapshot.
  const ExploreStats({required this.explored, required this.total});

  /// Number of distinct core headwords the user has viewed.
  final int explored;

  /// Total core headword count in the current pack.
  final int total;
}

// ── wordOfTheDayProvider ──────────────────────────────────────────────────────

/// Returns the Word of the Day for [lang] — a deterministic core headword
/// keyed to today's date.
///
/// The day seed is computed as milliseconds since epoch divided by one day's
/// worth of milliseconds, so the word changes at UTC midnight and is stable
/// within a session.  Returns null when the pack is not yet loaded or has no
/// core headwords.
final wordOfTheDayProvider = FutureProvider.family<Headword?, String>((
  ref,
  lang,
) async {
  final LemmaRepository? repo = ref.watch(lemmaRepositoryProvider(lang));
  if (repo == null) return null;

  // Seed = number of complete UTC days since the Unix epoch.
  final int daySeed =
      DateTime.now().millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
  return repo.randomCoreHeadword(daySeed);
});

// ── exploreStatsProvider ──────────────────────────────────────────────────────

/// Streams [ExploreStats] for [lang], updating whenever the user's history
/// changes.
///
/// The explored count is the number of distinct core headwords the user has
/// opened for [lang].  The total is the pack's core headword count.
/// Yields [ExploreStats(explored: 0, total: 0)] while the pack is loading.
final exploreStatsProvider = StreamProvider.family<ExploreStats, String>((
  ref,
  lang,
) async* {
  final LemmaRepository? repo = ref.watch(lemmaRepositoryProvider(lang));
  if (repo == null) {
    yield const ExploreStats(explored: 0, total: 0);
    return;
  }

  // Fetch the total core count once — it does not change within a session.
  final int total = await repo.headwordCount(coreOnly: true);

  final HistoryRepository historyRepo = ref.watch(historyRepositoryProvider);

  // Re-compute the explored count on every history change so the ring updates
  // immediately after the user opens a new word.
  await for (final _ in historyRepo.watchAll()) {
    final List<String> seenTexts = await historyRepo.distinctLemmasForLang(
      lang,
    );
    final int explored = seenTexts.isEmpty
        ? 0
        : await repo.countCoreInSet(seenTexts);
    yield ExploreStats(explored: explored, total: total);
  }
});
