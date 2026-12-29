/// Path overview screen showing progress rings for all six learning levels.
///
/// Receives the BCP-47 [language] code via GoRouter's [GoRouterState.extra].
/// For each level it watches the learned-word count in that level's frequency
/// band ([VocabRepository.watchLearnedCountInBand]) and renders a progress
/// ring with a "learned / total" counter.
///
/// Architecture position: features/learn/path layer — pushed from [PathSection]
/// via [kRoutePathOverview].
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../../data/user_database_provider.dart';
import '../../../l10n/app_localizations.dart';
import 'learning_path.dart';
import 'path_level_accent.dart';
import 'path_repository_provider.dart';

// ── Providers ─────────────────────────────────────────────────────────────────

/// Argument record for [_learnedInBandProvider].
typedef _BandKey = ({String language, int rankFrom, int rankTo});

/// Streams the count of learned words in a [language] frequency band.
final _learnedInBandProvider = StreamProvider.autoDispose.family<int, _BandKey>(
  (ref, key) {
    return ref
        .watch(vocabRepositoryProvider)
        .watchLearnedCountInBand(key.language, key.rankFrom, key.rankTo);
  },
);

// ── Screen ────────────────────────────────────────────────────────────────────

/// Full-screen overview of the six path levels with per-level progress rings.
class PathOverviewScreen extends ConsumerWidget {
  /// Creates the path overview screen.
  const PathOverviewScreen({super.key, required this.language});

  /// BCP-47 language code whose path to display.
  final String language;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;

    final pathAsync = ref.watch(learningPathProvider(language));
    final LearningPath? path = pathAsync.asData?.value;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.pathOverviewTitle)),
      body: pathAsync.isLoading
          ? const Center(child: CircularProgressIndicator())
          : path == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(l10n.learnPathNoData, textAlign: TextAlign.center),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
              itemCount: path.levels.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final level = path.levels[index];
                return _LevelCard(language: language, level: level);
              },
            ),
    );
  }
}

// ── Level card ────────────────────────────────────────────────────────────────

/// Card showing a single level's progress ring and word counts.
class _LevelCard extends ConsumerWidget {
  const _LevelCard({required this.language, required this.level});

  final String language;

  /// Path level data (number, rank bounds, word count).
  final dynamic level; // PathLevel — dynamic avoids a circular import warning.

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ThemeData theme = Theme.of(context);

    final int levelNumber = level.number as int;
    final int rankFrom = level.rankFrom as int;
    final int rankTo = level.rankTo as int;
    final int totalWords = level.wordCount as int;

    final int learnedCount =
        ref
            .watch(
              _learnedInBandProvider((
                language: language,
                rankFrom: rankFrom,
                rankTo: rankTo,
              )),
            )
            .asData
            ?.value ??
        0;

    final double progress = totalWords > 0
        ? (learnedCount / totalWords).clamp(0.0, 1.0)
        : 0.0;

    final String levelName =
        kPathLevelNames[levelNumber] ?? 'Level $levelNumber';
    final Color accent = PathLevelAccent.of(levelNumber)
        .colorFor(theme.brightness);

    return Card(
      color: Color.alphaBlend(
        accent.withValues(
          alpha: theme.brightness == Brightness.dark ? 0.10 : 0.05,
        ),
        theme.colorScheme.surface,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            // Progress ring.
            SizedBox(
              width: 56,
              height: 56,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 5,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    color: accent,
                  ),
                  Text(
                    '$levelNumber',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            // Level name + word progress.
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.pathOverviewLevel(levelNumber, levelName),
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.pathOverviewProgress(learnedCount, totalWords),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
