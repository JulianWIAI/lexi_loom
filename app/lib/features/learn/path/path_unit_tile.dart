/// A section within a [PathLevelSection] showing one learning path unit.
///
/// Renders the unit name as a heading followed by a [Wrap] of [PathLessonTile]
/// widgets — one tile per lesson in the unit.
///
/// Architecture position: features/learn/path layer — rendered by
/// [PathLevelSection].
library;

import 'package:flutter/material.dart';

import '../../../data/repositories/path_progress_repository.dart';
import 'path_lesson_tile.dart';
import 'path_unit.dart';

/// Displays one [PathUnit] as a labelled group of [PathLessonTile]s.
class PathUnitTile extends StatelessWidget {
  /// Creates a unit tile.
  const PathUnitTile({
    super.key,
    required this.unit,
    required this.level,
    required this.language,
    required this.completedLessons,
  });

  /// The unit to display.
  final PathUnit unit;

  /// 1-based level number this unit belongs to.
  final int level;

  /// BCP-47 language code.
  final String language;

  /// Set of completed lessons forwarded to each [PathLessonTile].
  final Set<LessonKey> completedLessons;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Unit name shown as a subtle section heading.
          Text(
            unit.name,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 4),
          // Wrap lets lesson tiles flow onto multiple rows on narrow screens.
          Wrap(
            spacing: 0,
            runSpacing: 0,
            children: unit.lessons
                .map(
                  (lesson) => PathLessonTile(
                    lesson: lesson,
                    unit: unit,
                    level: level,
                    language: language,
                    completedLessons: completedLessons,
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}
