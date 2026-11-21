/// The "Learning Path" section widget rendered on the Learn tab.
///
/// Watches [learningPathProvider] and [completedLessonsProvider] for the given
/// language and renders:
///   - A loading indicator while the path is building.
///   - An error tile on failure.
///   - Nothing ([SizedBox.shrink]) when the pack is not installed.
///   - A section header, a "Continue / All done!" button, and one
///     [PathLevelSection] per level in the path.
///
/// Architecture position: features/learn/path layer — inserted into
/// [LearnScreen]'s ListView.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants.dart';
import '../../../data/repositories/path_progress_repository.dart';
import '../../../l10n/app_localizations.dart';
import '../lesson/lesson_args.dart';
import 'learning_path.dart';
import 'path_level_section.dart';
import 'path_repository_provider.dart';
import 'path_word.dart';

/// The Learning Path section shown on the Learn tab.
///
/// Pass [language] as the BCP-47 code of the currently selected dictionary
/// language (resolved from [dictLanguageProvider] in [LearnScreen]).
/// The caller is responsible for hiding this widget when the language is 'en'.
class PathSection extends ConsumerWidget {
  /// Creates the path section.
  const PathSection({super.key, required this.language});

  /// BCP-47 language code whose path to display (e.g. 'de').
  final String language;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ThemeData theme = Theme.of(context);

    final pathAsync = ref.watch(learningPathProvider(language));
    final completedAsync = ref.watch(completedLessonsProvider(language));
    final bool packInstalled =
        ref.watch(pathRepositoryProvider(language)) != null;

    // Show a spinner while either provider is loading.
    if (pathAsync.isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    // Show a subtle error tile if the path fails to load.
    if (pathAsync.hasError) {
      return ListTile(
        leading: Icon(Icons.error_outline, color: theme.colorScheme.error),
        title: Text(
          l10n.errorGeneric,
          style: TextStyle(color: theme.colorScheme.error),
        ),
        subtitle: Text(
          pathAsync.error.toString(),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }

    final LearningPath? path = pathAsync.asData?.value;

    // No pack installed → hide the section silently.
    if (!packInstalled) return const SizedBox.shrink();

    // Pack is installed but has too few core words to generate any lessons.
    if (path == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.info_outline,
              color: theme.colorScheme.onSurfaceVariant,
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.learnPathNoData,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final Set<LessonKey> completed =
        completedAsync.asData?.value ?? const {};

    // Find the first incomplete lesson to route the Continue button to.
    final _FirstIncomplete? next = _findFirstIncomplete(path, completed, language);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section heading using the same style as other Learn tab headings.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(
            l10n.learnPath,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.primary,
              letterSpacing: 0.5,
            ),
          ),
        ),

        // Continue / All done! button.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: FilledButton.tonal(
            // Disabled when all lessons are done (next == null).
            onPressed: next == null
                ? null
                : () => context.pushNamed(
                      kRouteLesson,
                      extra: LessonArgs(
                        language: next.language,
                        level: next.level,
                        unitKey: next.unitKey,
                        unitName: next.unitName,
                        lessonIndex: next.lessonIndex,
                        words: next.words,
                      ),
                    ),
            child: Text(next == null ? l10n.learnPathAllDone : l10n.learnPathContinue),
          ),
        ),

        // One collapsible section per level.
        ...path.levels.map(
          (level) => PathLevelSection(
            level: level,
            completedLessons: completed,
            language: language,
          ),
        ),
      ],
    );
  }

  /// Walks the path in level → unit → lesson order and returns the first lesson
  /// whose [LessonKey] is not in [completed].  Returns null when all are done.
  _FirstIncomplete? _findFirstIncomplete(
    LearningPath path,
    Set<LessonKey> completed,
    String language,
  ) {
    for (final level in path.levels) {
      for (final unit in level.units) {
        for (final lesson in unit.lessons) {
          final key = LessonKey(
            language: language,
            level: level.number,
            unitKey: unit.key,
            lessonIndex: lesson.index,
          );
          if (!completed.contains(key)) {
            return _FirstIncomplete(
              language: language,
              level: level.number,
              unitKey: unit.key,
              unitName: unit.name,
              lessonIndex: lesson.index,
              words: lesson.words,
            );
          }
        }
      }
    }
    return null;
  }
}

/// Data class holding the routing info for the first incomplete lesson.
///
/// Avoids capturing [PathLesson] / [PathUnit] / [PathLevel] objects in closures
/// that might rebuild during the navigation call.
class _FirstIncomplete {
  const _FirstIncomplete({
    required this.language,
    required this.level,
    required this.unitKey,
    required this.unitName,
    required this.lessonIndex,
    required this.words,
  });

  final String language;
  final int level;
  final String unitKey;
  final String unitName;
  final int lessonIndex;
  final List<PathWord> words;
}
