/// A tappable tile representing one lesson inside a [PathUnitTile].
///
/// Displays the lesson number, a completion checkmark or play icon, and
/// navigates to [LessonScreen] on tap via [kRouteLesson].  In guided mode a
/// locked overlay disables tapping until the previous lesson is completed.
///
/// Architecture position: features/learn/path layer — rendered by
/// [PathUnitTile].
library;

import 'package:flutter/material.dart';

import '../../../data/repositories/path_progress_repository.dart';
import '../lesson/lesson_args.dart';
import '../lesson/lesson_navigation.dart';
import 'path_lesson.dart';
import 'path_unit.dart';
import 'save_as_list_button.dart';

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
    this.locked = false,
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

  /// When true the tile shows a lock overlay and tapping is disabled.
  /// Set in guided mode for lessons whose predecessor is not yet complete.
  final bool locked;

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

    // Compose tooltip: in addition to the completion state, show the
    // lesson description so the user sees which words are in the lesson
    // without opening it.
    final String tooltip = done
        ? 'Lesson ${lesson.index + 1} — completed\n${lesson.description}'
        : locked
            ? 'Locked — finish the previous lesson first\n${lesson.description}'
            : 'Lesson ${lesson.index + 1}\n${lesson.description}';

    return Tooltip(
      message: tooltip,
      child: Card(
        margin: const EdgeInsets.all(4),
        // Use a subtly filled surface for completed lessons; dim when locked.
        color: locked
            ? theme.colorScheme.surfaceContainerLow.withAlpha(120)
            : done
                ? theme.colorScheme.secondaryContainer
                : theme.colorScheme.surfaceContainerLow,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: locked
              ? null
              : () => pushLesson(
                    context,
                    LessonArgs(
                      language: language,
                      level: level,
                      unitKey: unit.key,
                      unitName: unit.name,
                      lessonIndex: lesson.index,
                      words: lesson.words,
                    ),
                  ),
          // Long-press opens the save-as-list dialog so the user can save the
          // lesson's words as a study list without entering the lesson itself.
          onLongPress: locked
              ? null
              : () => SaveAsListButton.showSaveDialog(
                    context: context,
                    defaultName: '${unit.name} · Lesson ${lesson.index + 1}',
                    language: language,
                    words: lesson.words
                        .map(
                          (w) => (
                            headwordText: w.text,
                            englishGloss: w.englishGloss ?? '',
                            freqRank: w.freqRank as int?,
                          ),
                        )
                        .toList(),
                    source: 'path',
                  ),
          child: SizedBox(
            width: 56,
            height: 56,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  locked
                      ? Icons.lock_outline
                      : done
                          ? Icons.check_circle_outline
                          : Icons.play_circle_outline,
                  size: 20,
                  color: locked
                      ? theme.colorScheme.onSurface.withAlpha(60)
                      : done
                          ? theme.colorScheme.onSecondaryContainer
                          : theme.colorScheme.primary,
                  semanticLabel:
                      locked ? 'Locked' : (done ? 'Completed' : 'Start'),
                ),
                const SizedBox(height: 2),
                Text(
                  '${lesson.index + 1}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: locked
                        ? theme.colorScheme.onSurface.withAlpha(60)
                        : done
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
