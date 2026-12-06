/// Quiz-step widget for the lesson flow.
///
/// Renders [MultipleChoiceWidget] when the current [SessionItem] has choice
/// options, or [TypingWidget] when it does not.  Both widgets are keyed on
/// the entry id so Flutter replaces rather than patches them when the item
/// changes.
///
/// The quiz direction is always [kPracticeDirectionEnFirst]: the user sees
/// the English gloss and must produce the foreign word.
///
/// Architecture position: features/learn/lesson layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../practice/multiple_choice_widget.dart';
import '../../practice/session_item.dart';
import '../../practice/typing_widget.dart';
import '../../../services/typing_comparator.dart';
import 'lesson_flow_notifier.dart';
import 'lesson_flow_state.dart';

/// Shows the active quiz question and progress.
class LessonQuizStep extends ConsumerWidget {
  /// Creates the quiz step.
  const LessonQuizStep({super.key, required this.state});

  /// Current quizzing state.
  final LessonQuizzing state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final notifier = ref.read(lessonFlowProvider.notifier);

    final SessionItem? item = state.currentItem;
    if (item == null) return const SizedBox.shrink();

    final bool useChoice = item.choiceOptions.isNotEmpty;

    return Column(
      children: [
        // ── Progress bar: mastered / total ────────────────────────────────
        LinearProgressIndicator(
          value: state.masteredCount / state.totalWords,
          minHeight: 4,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${state.masteredCount} / ${state.totalWords}',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                useChoice ? 'Multiple choice' : 'Typing',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),

        // ── Question widget ───────────────────────────────────────────────
        Expanded(
          child: useChoice
              ? MultipleChoiceWidget(
                  key: ValueKey('mc-${item.entry.id}'),
                  item: item,
                  direction: kPracticeDirectionEnFirst,
                  onSelect: (selectedId) {
                    final bool correct = selectedId == item.entry.id;
                    notifier.recordQuizAnswer(
                      correct ? SessionAnswer.correct : SessionAnswer.wrong,
                    );
                  },
                  onNext: notifier.nextQuizItem,
                )
              : TypingWidget(
                  key: ValueKey('typing-${item.entry.id}'),
                  item: item,
                  direction: kPracticeDirectionEnFirst,
                  // Direction is EnFirst: user types the foreign headword.
                  // TypingComparator returns TypingResult; map to SessionAnswer.
                  onSubmit: (typed) {
                    final result = TypingComparator.compare(
                      typed,
                      item.entry.headwordText,
                    );
                    notifier.recordQuizAnswer(switch (result) {
                      TypingResult.correct => SessionAnswer.correct,
                      TypingResult.close => SessionAnswer.close,
                      TypingResult.wrong => SessionAnswer.wrong,
                    });
                  },
                  onNext: notifier.nextQuizItem,
                ),
        ),
      ],
    );
  }
}
