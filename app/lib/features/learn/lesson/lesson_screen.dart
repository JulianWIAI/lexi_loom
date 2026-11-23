/// Full-screen lesson flow for the structured learning path.
///
/// Wraps the three lesson steps — learn, quiz, summary — in a single Scaffold.
/// The [LessonFlowNotifier] drives which step is shown.  A [PopScope] intercepts
/// the back gesture during the quiz step and shows a confirmation dialog before
/// discarding unsaved progress.
///
/// **Routing**: the route builder in [router.dart] wraps this screen in a
/// [ProviderScope] that overrides [lessonArgsProvider] with the [LessonArgs]
/// passed via [GoRouterState.extra].
///
/// Architecture position: features/learn/lesson layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/app_localizations.dart';
import 'lesson_args.dart';
import 'lesson_flow_notifier.dart';
import 'lesson_flow_state.dart';
import 'lesson_learn_step.dart';
import 'lesson_quiz_step.dart';
import 'lesson_summary_step.dart';
import '../path/path_lesson.dart';

/// Full-screen container for the lesson flow.
class LessonScreen extends ConsumerWidget {
  /// Creates the lesson screen.
  const LessonScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final LessonFlowState flowState = ref.watch(lessonFlowProvider);
    final LessonArgs args = ref.read(lessonArgsProvider);

    // Allow free pop only in the learn step or after the lesson is saved.
    final bool canPopFreely = switch (flowState) {
      LessonLearning() => true,
      LessonSummary(saved: true) => true,
      _ => false,
    };

    return PopScope(
      canPop: canPopFreely,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final bool confirmed = await _confirmExit(context, l10n);
        if (confirmed && context.mounted) context.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          // During the learn step show the unit name + a compact word-list
          // description so the user knows which words are in this lesson before
          // starting the quiz.
          title: switch (flowState) {
            LessonLearning() => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${args.unitName} · Lesson ${args.lessonIndex + 1}'),
                Text(
                  PathLesson.descriptionFor(args.unitName, args.words),
                  style: Theme.of(context).textTheme.bodySmall,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ],
            ),
            LessonQuizzing() => const Text('Quiz'),
            LessonSummary() => const Text('Summary'),
          },
        ),
        body: switch (flowState) {
          LessonLearning s => LessonLearnStep(state: s),
          LessonQuizzing s => LessonQuizStep(state: s),
          LessonSummary s => LessonSummaryStep(state: s),
        },
      ),
    );
  }

  /// Shows an AlertDialog asking the user to confirm leaving mid-lesson.
  ///
  /// Returns true when the user taps the Exit action.
  Future<bool> _confirmExit(BuildContext context, AppLocalizations l10n) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.lessonExitTitle),
        content: Text(l10n.lessonExitBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.lessonExitCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.lessonExitConfirm),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }
}
