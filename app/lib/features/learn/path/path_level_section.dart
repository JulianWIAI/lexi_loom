/// An expandable section showing one level of the structured learning path.
///
/// Uses collapsed [ExpansionTile]s by default so opening the list view stays
/// compact.  The title shows the level number and the subtitle shows progress.
///
/// Architecture position: features/learn/path layer — rendered by [PathSection].
library;

import 'package:flutter/material.dart';

import '../../../core/constants.dart';
import '../../../data/repositories/path_progress_repository.dart';
import '../../../l10n/app_localizations.dart';
import 'path_level.dart';
import 'path_level_accent.dart';
import 'path_unit_tile.dart';

/// Expandable tile representing one [PathLevel] in the learning path.
class PathLevelSection extends StatefulWidget {
  /// Creates a level section.
  const PathLevelSection({
    super.key,
    required this.level,
    required this.completedLessons,
    required this.language,
    this.pathMode = 'guided',
  });

  /// The level to display.
  final PathLevel level;

  /// Set of completed lessons used for progress display and tile icons.
  final Set<LessonKey> completedLessons;

  /// BCP-47 language code forwarded to [PathUnitTile].
  final String language;

  /// 'guided' locks sequential lessons; 'free' opens everything.
  final String pathMode;

  @override
  State<PathLevelSection> createState() => _PathLevelSectionState();
}

class _PathLevelSectionState extends State<PathLevelSection> {
  /// Level sections start collapsed to avoid expanding a long lesson list.
  late bool _initiallyExpanded;

  @override
  void initState() {
    super.initState();
    _initiallyExpanded = false;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ThemeData theme = Theme.of(context);

    // Count completed lessons within this level only.
    final int totalLessons = widget.level.units.fold(
      0,
      (sum, u) => sum + u.lessons.length,
    );
    final int completedCount = widget.completedLessons.where((k) {
      // A lesson key belongs to this level when its level number and language match.
      return k.language == widget.language && k.level == widget.level.number;
    }).length;
    final Color accent = PathLevelAccent.of(widget.level.number)
        .colorFor(theme.brightness);
    final String levelName =
        kPathLevelNames[widget.level.number] ??
        l10n.learnPathLevel(widget.level.number);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      color: Color.alphaBlend(
        accent.withValues(
          alpha: theme.brightness == Brightness.dark ? 0.10 : 0.05,
        ),
        theme.colorScheme.surface,
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: _initiallyExpanded,
        // Clamp progress badge to totalLessons in case the path was regenerated
        // with fewer lessons than the stored progress count.
        leading: CircleAvatar(
          radius: 15,
          backgroundColor: accent.withValues(alpha: 0.18),
          foregroundColor: accent,
          child: Text('${widget.level.number}'),
        ),
        title: Text(
          l10n.learnPathUnitTitle(
            l10n.learnPathLevel(widget.level.number),
            levelName,
          ),
          style: theme.textTheme.titleSmall,
        ),
        subtitle: Text(
          l10n.learnPathLessonProgress(
            completedCount.clamp(0, totalLessons),
            totalLessons,
          ),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        children: widget.level.units
            .map(
              (unit) => PathUnitTile(
                unit: unit,
                level: widget.level.number,
                language: widget.language,
                completedLessons: widget.completedLessons,
                pathMode: widget.pathMode,
              ),
            )
            .toList(),
      ),
    );
  }
}
