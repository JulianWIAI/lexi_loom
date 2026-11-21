/// A tappable tile representing one lesson inside a [PathUnitTile].
///
/// Displays the lesson number, a completion checkmark or play icon, and
/// navigates to [LessonScreen] on tap via [kRouteLesson].
///
/// Architecture position: features/learn/path layer — rendered by
/// [PathUnitTile].
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants.dart';
import '../../../data/repositories/path_progress_repository.dart';
import '../lesson/lesson_args.dart';
import 'path_lesson.dart';
import 'path_unit.dart';

/// A small tappable [Card] representing one lesson in the learning path.
class PathLessonTile extends StatelessWidget {
  /// Creates a lesson tile.
  const PathLessonTile({
    super.key,
    required this.lesson,
    required this.unit,
    required this.level,
    required this.language,
    required this.completedLessons,
  });

  /// The lesson this tile represents.
  final PathLesson lesson;

  /// The unit this lesson belongs to.
  final PathUnit unit;

  /// 1-based level number.
  final int level;

  /// BCP-47 language code.
  final String language;

  /// Set of completed lessons used to determine the tile's icon state.
  final Set<LessonKey> completedLessons;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    // Build the unique key for this lesson to check completion state.
    final LessonKey key = LessonKey(
      language: language,
      level: level,
      unitKey: unit.key,
      lessonIndex: lesson.index,
    );
    final bool done = completedLessons.contains(key);

    return Tooltip(
      message: done ? 'Lesson ${lesson.index + 1} — completed' : 'Lesson ${lesson.index + 1}',
      child: Card(
        margin: const EdgeInsets.all(4),
        // Use a subtly filled surface for completed lessons.
        color: done
            ? theme.colorScheme.secondaryContainer
            : theme.colorScheme.surfaceContainerLow,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => context.pushNamed(
            kRouteLesson,
            extra: LessonArgs(
              language: language,
              level: level,
              unitKey: unit.key,
              unitName: unit.name,
              lessonIndex: lesson.index,
              words: lesson.words,
            ),
          ),
          child: SizedBox(
            width: 56,
            height: 56,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  done ? Icons.check_circle_outline : Icons.play_circle_outline,
                  size: 20,
                  color: done
                      ? theme.colorScheme.onSecondaryContainer
                      : theme.colorScheme.primary,
                  semanticLabel: done ? 'Completed' : 'Start',
                ),
                const SizedBox(height: 2),
                Text(
                  '${lesson.index + 1}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: done
                        ? theme.colorScheme.onSecondaryContainer
                        : theme.colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
