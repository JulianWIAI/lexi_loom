/// A section within a [PathLevelSection] showing one learning path unit.
///
/// Renders a framed category heading followed by a focused, expandable
/// [Wrap] of [PathLessonTile] widgets.
///
/// Architecture position: features/learn/path layer — rendered by
/// [PathLevelSection].
library;

import 'package:flutter/material.dart';

import '../../../data/repositories/path_progress_repository.dart';
import '../../../core/constants.dart';
import '../../../l10n/app_localizations.dart';
import '../../../ui/theme/category_colors.dart';
import 'path_lesson.dart';
import 'path_lesson_tile.dart';
import 'path_unit.dart';
import 'path_word.dart';
import 'save_as_list_button.dart';

/// Displays one [PathUnit] as a labelled group of [PathLessonTile]s.
class PathUnitTile extends StatefulWidget {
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

  @override
  State<PathUnitTile> createState() => _PathUnitTileState();
}

/// Mutable disclosure state for a [PathUnitTile].
class _PathUnitTileState extends State<PathUnitTile> {
  bool _expanded = false;

  /// Maximum lesson tiles shown before disclosure.
  static const int _previewLessonCount = 6;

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
    if (widget.pathMode != 'guided') return false;
    if (indexInUnit == 0) return false;
    final PathLesson prev = widget.unit.lessons[indexInUnit - 1];
    final LessonKey prevKey = LessonKey(
      language: widget.language,
      level: widget.level,
      unitKey: widget.unit.key,
      lessonIndex: prev.index,
    );
    return !widget.completedLessons.contains(prevKey);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final CategoryAccent categoryAccent = widget.unit.categoryKey == null
        ? CategoryAccent.fallback
        : CategoryAccent.of(widget.unit.categoryKey!);
    final Color accent = categoryAccent.colorFor(theme.brightness);
    final int visibleCount = _expanded
        ? widget.unit.lessons.length
        : widget.unit.lessons.length.clamp(0, _previewLessonCount);
    final String levelName =
        kPathLevelNames[widget.level] ?? l10n.learnPathLevel(widget.level);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          accent.withValues(
            alpha: theme.brightness == Brightness.dark ? 0.10 : 0.05,
          ),
          theme.colorScheme.surface,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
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
                      l10n.learnPathUnitTitle(levelName, widget.unit.name),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (widget.unit.lessons.isNotEmpty)
                      Text(
                        l10n.learnPathUnitContext(
                          widget.unit.lessons.length,
                          widget.unit.wordCount,
                          _unitPreview(widget.unit),
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant.withValues(
                            alpha: 0.7,
                          ),
                        ),
                        maxLines: 2,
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
                  defaultName: widget.unit.name,
                  language: widget.language,
                  words: widget.unit.lessons
                      .expand((l) => l.words)
                      .map(
                        (w) => (
                          headwordText: w.text,
                          englishGloss: w.vocabGloss,
                          freqRank: w.freqRank as int?,
                        ),
                      )
                      .toList(),
                  definitions: {
                    for (final w in widget.unit.lessons.expand((l) => l.words))
                      if (w.definition != null) w.text: w.definition!,
                  },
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
              for (int i = 0; i < visibleCount; i++)
                PathLessonTile(
                  lesson: widget.unit.lessons[i],
                  unit: widget.unit,
                  level: widget.level,
                  language: widget.language,
                  completedLessons: widget.completedLessons,
                  locked: _isLocked(i),
                ),
            ],
          ),
          if (widget.unit.lessons.length > _previewLessonCount)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: ValueKey<String>(
                  'path-unit-disclosure-${widget.unit.key}',
                ),
                onPressed: () => setState(() => _expanded = !_expanded),
                icon: Icon(
                  _expanded ? Icons.unfold_less : Icons.unfold_more,
                  size: 18,
                ),
                label: Text(
                  _expanded
                      ? l10n.learnPathShowFewer
                      : l10n.learnPathShowAll(widget.unit.lessons.length),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
