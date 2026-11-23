/// The "Learning Path" section widget rendered on the Learn tab.
///
/// Watches [learningPathProvider] and [completedLessonsProvider] for the given
/// language and renders:
///   - A loading indicator while the path is building.
///   - An error tile on failure.
///   - A friendly card when the pack is not installed.
///   - An info tile when the pack has too few core words.
///   - A Guided/Free mode toggle that persists per language via
///     [pathModeProvider].
///   - A section header with a winding/list toggle and an overview button.
///   - A "Continue / All done!" button.
///   - Either [PathWindingView] (default) or [PathLevelSection] list view.
///
/// Architecture position: features/learn/path layer — inserted into
/// [LearnScreen]'s ListView.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants.dart';
import '../../../data/repositories/path_progress_repository.dart';
import '../../../data/settings_providers.dart';
import '../../../l10n/app_localizations.dart';
import '../lesson/lesson_args.dart';
import '../lesson/lesson_navigation.dart';
import 'learning_path.dart';
import 'path_level.dart';
import 'path_level_section.dart';
import 'path_repository_provider.dart';
import 'path_winding_view.dart';
import 'path_word.dart';

/// The Learning Path section shown on the Learn tab.
///
/// Pass [language] as the BCP-47 code of the currently selected dictionary
/// language (resolved from [dictLanguageProvider] in [LearnScreen]).
/// The caller is responsible for hiding this widget when the language is 'en'.
class PathSection extends ConsumerStatefulWidget {
  /// Creates the path section.
  const PathSection({super.key, required this.language});

  /// BCP-47 language code whose path to display (e.g. 'de').
  final String language;

  @override
  ConsumerState<PathSection> createState() => _PathSectionState();
}

class _PathSectionState extends ConsumerState<PathSection> {
  /// Whether the user has switched to the plain list view.
  ///
  /// Defaults to false (winding view).  Toggled by the icon button in the
  /// section header.
  bool _listMode = false;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ThemeData theme = Theme.of(context);

    final pathAsync = ref.watch(learningPathProvider(widget.language));
    final completedAsync =
        ref.watch(completedLessonsProvider(widget.language));
    final bool packInstalled =
        ref.watch(pathRepositoryProvider(widget.language)) != null;

    // Current path mode — 'guided' (locked) or 'free' (all open).  Defaults
    // to 'guided' while the preference is loading.
    final String pathMode =
        ref.watch(pathModeProvider(widget.language)).asData?.value ?? 'guided';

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

    // No pack installed → show a friendly install prompt.
    if (!packInstalled) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.download_outlined,
              color: theme.colorScheme.onSurfaceVariant,
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.learnPathNotInstalled,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      );
    }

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
    final _FirstIncomplete? next =
        _findFirstIncomplete(path, completed, widget.language);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Section heading row with overview + winding/list toggle ──────────
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.learnPath,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.primary,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              // Overview: pushes the path-overview screen.
              IconButton(
                icon: const Icon(Icons.map_outlined, size: 20),
                tooltip: l10n.learnPathViewAllLevels,
                onPressed: () => context.pushNamed(
                  kRoutePathOverview,
                  extra: widget.language,
                ),
              ),
              // Toggle between winding visual and plain list.
              IconButton(
                icon: Icon(
                  _listMode ? Icons.timeline_outlined : Icons.list_outlined,
                  size: 20,
                ),
                tooltip: _listMode
                    ? l10n.learnPathToggleWinding
                    : l10n.learnPathToggleList,
                onPressed: () => setState(() => _listMode = !_listMode),
              ),
            ],
          ),
        ),

        // ── Guided / Free mode toggle ─────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: SegmentedButton<String>(
            style: ButtonStyle(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            segments: [
              ButtonSegment(
                value: 'guided',
                label: Text(l10n.learnPathModeGuided),
                icon: const Icon(Icons.lock_outline, size: 16),
              ),
              ButtonSegment(
                value: 'free',
                label: Text(l10n.learnPathModeFree),
                icon: const Icon(Icons.lock_open_outlined, size: 16),
              ),
            ],
            selected: {pathMode},
            onSelectionChanged: (s) =>
                setPathMode(ref, widget.language, s.first),
          ),
        ),

        // ── Continue / All done! button ──────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: FilledButton.tonal(
            // Disabled when all lessons are done.
            onPressed: next == null
                ? null
                : () => pushLesson(
                      context,
                      LessonArgs(
                        language: next.language,
                        level: next.level,
                        unitKey: next.unitKey,
                        unitName: next.unitName,
                        lessonIndex: next.lessonIndex,
                        words: next.words,
                      ),
                    ),
            child: Text(
              next == null ? l10n.learnPathAllDone : l10n.learnPathContinue,
            ),
          ),
        ),

        // ── Path body: winding visual (default) or expandable list ───────────
        if (_listMode)
          // Plain list of collapsible level sections (original view).
          ...path.levels.map(
            (level) => PathLevelSection(
              level: level,
              completedLessons: completed,
              language: widget.language,
              pathMode: pathMode,
            ),
          )
        else
          // Winding visual: nodes alternating left/right, connected by lines.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: PathWindingView(
              path: path,
              completedLessons: completed,
              language: widget.language,
              pathMode: pathMode,
            ),
          ),
      ],
    );
  }

  /// Walks the path in level → unit → lesson order and returns the first
  /// lesson whose [LessonKey] is not in [completed].
  /// Returns null when all lessons are done.
  _FirstIncomplete? _findFirstIncomplete(
    LearningPath path,
    Set<LessonKey> completed,
    String language,
  ) {
    for (final PathLevel level in path.levels) {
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
