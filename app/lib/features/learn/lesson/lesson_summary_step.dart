/// Summary-step widget for the lesson flow.
///
/// Shown after the quiz is complete.  Displays the score and offers a button
/// to save all lesson words to the user's vocabulary (SRS box 1).  Once saved,
/// the button is replaced by a "Done" button that pops the route.
///
/// Architecture position: features/learn/lesson layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/app_localizations.dart';
import 'lesson_flow_notifier.dart';
import 'lesson_flow_state.dart';

/// Shows the lesson result and the save-to-vocabulary action.
class LessonSummaryStep extends ConsumerWidget {
  /// Creates the summary step.
  const LessonSummaryStep({super.key, required this.state});

  /// Current summary state.
  final LessonSummary state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ThemeData theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // ── Trophy icon ─────────────────────────────────────────────
            Icon(
              state.saved ? Icons.check_circle : Icons.emoji_events,
              size: 72,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 24),

            // ── Score ───────────────────────────────────────────────────
            Text(
              l10n.lessonScore(state.correctCount, state.totalWords),
              style: theme.textTheme.headlineMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 40),

            // ── Save / Done button ───────────────────────────────────────
            SizedBox(
              width: double.infinity,
              child: state.saved
                  ? FilledButton(
                      onPressed: () => context.pop(),
                      child: Text(l10n.lessonDone),
                    )
                  : FilledButton(
                      onPressed: () => ref
                          .read(lessonFlowProvider.notifier)
                          .saveAndFinish(),
                      child: Text(
                        l10n.lessonSaveWords(state.totalWords),
                      ),
                    ),
            ),

            if (!state.saved) ...[
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => context.pop(),
                child: Text(l10n.lessonExitConfirm),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
