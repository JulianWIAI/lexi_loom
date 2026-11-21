/// Learn-step widget for the lesson flow.
///
/// Displays one word card at a time (foreign word + English gloss).  The user
/// taps "Next" to advance; the last card shows "Start Quiz" instead.
/// Progress is shown as a linear bar at the top of the card.
///
/// Architecture position: features/learn/lesson layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../path/path_word.dart';
import 'lesson_flow_notifier.dart';
import 'lesson_flow_state.dart';

/// Shows a single learn card and a Next / Start Quiz button.
class LessonLearnStep extends ConsumerWidget {
  /// Creates the learn step.
  const LessonLearnStep({super.key, required this.state});

  /// Current learning state (provides [wordIndex] and [totalWords]).
  final LessonLearning state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ThemeData theme = Theme.of(context);
    final args = ref.read(lessonArgsProvider);
    final PathWord word = args.words[state.wordIndex];

    return Column(
      children: [
        // ── Progress bar ───────────────────────────────────────────────────
        LinearProgressIndicator(
          value: (state.wordIndex + 1) / state.totalWords,
          minHeight: 4,
        ),

        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // ── Word counter ─────────────────────────────────────────
                Text(
                  '${state.wordIndex + 1} / ${state.totalWords}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 32),

                // ── Word card ────────────────────────────────────────────
                Card(
                  elevation: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          word.text,
                          style: theme.textTheme.displaySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.onSurface,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        if (word.pos.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            word.pos,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                        const Divider(),
                        const SizedBox(height: 16),
                        Text(
                          word.englishGloss ?? '',
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        if (word.categoryName != null) ...[
                          const SizedBox(height: 12),
                          Chip(
                            label: Text(
                              word.categoryName!,
                              style: theme.textTheme.labelSmall,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 32),

                // ── Next / Start Quiz button ──────────────────────────────
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () =>
                        ref.read(lessonFlowProvider.notifier).advanceLearn(),
                    child: Text(
                      state.isLastWord
                          ? l10n.lessonStartQuiz
                          : l10n.lessonNextWord,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
