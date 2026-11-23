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
import 'path_lesson.dart';
import 'path_lesson_tile.dart';
import 'path_unit.dart';
import 'path_word.dart';
import 'save_as_list_button.dart';

/// Displays one [PathUnit] as a labelled group of [PathLessonTile]s.
class PathUnitTile extends StatelessWidget {
  /// Creates a unit tile.
  const PathUnitTile({
    super.key,
    required this.unit,
    required this.level,
    required this.language,
    required this.completedLessons,
    this.pathMode = 'guided',
  });

  /// The unit to display.
  final PathUnit unit;

  /// 1-based level number this unit belongs to.
  final int level;

  /// BCP-47 language code.
  final String language;

  /// Set of completed lessons forwarded to each [PathLessonTile].
  final Set<LessonKey> completedLessons;

  /// 'guided' locks sequential lessons; 'free' opens everything.
  final String pathMode;

  /// Builds the one-line preview shown below the unit name.
  ///
  /// Shows word count then the first three word texts from the unit's first
  /// lesson (sorted by freq_rank, so the most common words appear first).
  /// Falls back to "Words 1–N" for the special Basics and Everyday units
  /// that do not have meaningful category names.
  String _unitPreview(PathUnit unit) {
    final int total = unit.wordCount;
    if (unit.lessons.isEmpty) return '$total words';
    final List<PathWord> sample = unit.lessons.first.words.take(3).toList();
    if (sample.isEmpty) return '$total words';
    final String preview = sample.map((w) => w.text).join(', ');
    return '$total words · $preview';
  }

  /// Returns whether [indexInUnit] should be locked in guided mode.
  ///
  /// A lesson is locked when the previous same-unit lesson is not yet done.
  /// Cross-unit locking (first lesson of unit N depends on last lesson of
  /// unit N-1) is handled by the winding view, which has the global index.
  bool _isLocked(int indexInUnit) {
    if (pathMode != 'guided') return false;
    if (indexInUnit == 0) return false;
    final PathLesson prev = unit.lessons[indexInUnit - 1];
    final LessonKey prevKey = LessonKey(
      language: language,
      level: level,
      unitKey: unit.key,
      lessonIndex: prev.index,
    );
    return !completedLessons.contains(prevKey);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Unit name with word-count preview and save-as-list icon button.
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      unit.name,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        letterSpacing: 0.4,
                      ),
                    ),
                    if (unit.lessons.isNotEmpty)
                      Text(
                        _unitPreview(unit),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant.withValues(
                            alpha: 0.7,
                          ),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              // Saves all words in this unit (across all lessons) as a list.
              IconButton(
                icon: const Icon(Icons.playlist_add_outlined),
                iconSize: 18,
                tooltip: 'Save unit as study list',
                visualDensity: VisualDensity.compact,
                onPressed: () => SaveAsListButton.showSaveDialog(
                  context: context,
                  defaultName: unit.name,
                  language: language,
                  words: unit.lessons
                      .expand((l) => l.words)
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
              ),
            ],
          ),
          const SizedBox(height: 4),
          // Wrap lets lesson tiles flow onto multiple rows on narrow screens.
          Wrap(
            spacing: 0,
            runSpacing: 0,
            children: [
              for (int i = 0; i < unit.lessons.length; i++)
                PathLessonTile(
                  lesson: unit.lessons[i],
                  unit: unit,
                  level: level,
                  language: language,
                  completedLessons: completedLessons,
                  locked: _isLocked(i),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
