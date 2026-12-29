/// Riverpod providers for the learning path feature.
///
/// Three providers are exposed:
///   - [pathRepositoryProvider]: creates a [SqlitePathRepository] from the
///     active [PackManager], following the same pattern as
///     [categoryRepositoryProvider].
///   - [learningPathProvider]: calls [PathRepository.buildPath] and caches the
///     result until the language changes.
///   - [completedLessonsProvider]: streams [LessonKey]s from
///     [PathProgressRepository] so the Learn tab rebuilds live.
///
/// Architecture position: features/learn/path layer — consumed by
/// [PathSection], [PathLevelSection] and [PathLessonTile].
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/pack_manager_provider.dart';
import '../../../data/repositories/path_progress_repository.dart';
import '../../../data/user_database_provider.dart';
import 'learning_path.dart';
import 'path_repository.dart';
import 'sqlite_path_repository.dart';

/// Provides a [SqlitePathRepository] for [language], or null when the pack is
/// not installed or the [PackManager] is still loading.
///
/// Follows the exact same Provider.family pattern as [categoryRepositoryProvider]
/// so the construction logic is consistent across repositories.
final pathRepositoryProvider = Provider.family<PathRepository?, String>((
  ref,
  language,
) {
  final pm = ref.watch(packManagerProvider);
  final manager = pm.asData?.value;
  if (manager == null) return null;

  final packDb = manager.packFor(language);
  if (packDb == null) return null;
  final String? enPath = language == 'en' ? null : manager.packPathFor('en');

  return SqlitePathRepository(
    baseDb: manager.baseDb,
    packDb: packDb,
    baseDbPath: manager.baseDbPath,
    packDbPath: manager.packPathFor(language),
    englishDb: language == 'en' ? null : manager.packFor('en'),
    englishDbPath: enPath,
  );
});

/// Builds and caches the [LearningPath] for [language].
///
/// [autoDispose] ensures the path is regenerated when the user switches
/// dictionary language (the provider is recreated with the new language key).
/// Returns null when no pack is installed or the pack has too few core words.
final learningPathProvider = FutureProvider.autoDispose
    .family<LearningPath?, String>((ref, language) async {
      // Depend on the repository so changes to the installed packs trigger a rebuild.
      final repo = ref.watch(pathRepositoryProvider(language));
      if (repo == null) return null;
      return repo.buildPath(language);
    });

/// Streams the set of completed [LessonKey]s for [language].
///
/// [autoDispose] unsubscribes the Drift stream when no widget is watching,
/// preventing unnecessary database listeners in the background.
final completedLessonsProvider = StreamProvider.autoDispose
    .family<Set<LessonKey>, String>((ref, language) {
      final progressRepo = ref.watch(pathProgressRepositoryProvider);
      return progressRepo.watchCompletedLessons(language);
    });
