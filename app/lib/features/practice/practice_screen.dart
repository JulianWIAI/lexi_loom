/// Main practice screen for the vocabulary trainer.
///
/// Reads [practiceSessionProvider] and routes to the correct mode widget
/// ([FlashcardWidget], [MultipleChoiceWidget], or [TypingWidget]) based on
/// [PracticeSessionState.effectiveMode].  When [PracticeSessionState.isComplete]
/// is true the body switches to [SessionSummaryScreen].
///
/// **Routing**: the [PracticeScreen] must be wrapped in a [ProviderScope] that
/// overrides [practiceSessionArgsProvider] with the session's filter args —
/// this is done by the route builder in [router.dart].
///
/// Architecture position: features/practice layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import 'flashcard_widget.dart';
import 'multiple_choice_widget.dart';
import 'practice_session_notifier.dart';
import 'practice_session_state.dart';
import 'session_summary_screen.dart';
import 'typing_widget.dart';

/// Full-screen practice session.
class PracticeScreen extends ConsumerWidget {
  /// Creates the practice screen.
  const PracticeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionAsync = ref.watch(practiceSessionProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Practice'),
        leading: BackButton(onPressed: () => context.pop()),
        bottom: sessionAsync.asData?.value != null
            ? _ProgressBar(state: sessionAsync.asData!.value)
            : null,
      ),
      body: sessionAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load session: $e')),
        data: (state) => state.isComplete
            ? SessionSummaryScreen(state: state, onDone: () => context.pop())
            : _SessionBody(state: state),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Progress bar (PreferredSizeWidget for AppBar.bottom)
// ---------------------------------------------------------------------------

class _ProgressBar extends StatelessWidget implements PreferredSizeWidget {
  const _ProgressBar({required this.state});

  final PracticeSessionState state;

  @override
  Size get preferredSize => const Size.fromHeight(4);

  @override
  Widget build(BuildContext context) {
    final double progress = state.items.isEmpty
        ? 0
        : state.currentIndex / state.items.length;
    return LinearProgressIndicator(value: progress, minHeight: 4);
  }
}

// ---------------------------------------------------------------------------
// Session body — routes to the right mode widget
// ---------------------------------------------------------------------------

class _SessionBody extends ConsumerWidget {
  const _SessionBody({required this.state});

  final PracticeSessionState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(practiceSessionProvider.notifier);
    final item = state.currentItem!;
    final mode = state.effectiveMode;

    if (mode == kPracticeModeTyping) {
      return TypingWidget(
        key: ValueKey('typing-${item.entry.id}'),
        item: item,
        onSubmit: notifier.submitTyping,
        onNext: notifier.next,
      );
    }

    if (mode == kPracticeModeChoice && item.choiceOptions.isNotEmpty) {
      return MultipleChoiceWidget(
        key: ValueKey('choice-${item.entry.id}'),
        item: item,
        direction: state.direction,
        onSelect: notifier.selectChoice,
        onNext: notifier.next,
      );
    }

    // Flashcard mode (default and fallback when choice has insufficient entries).
    return FlashcardWidget(
      key: ValueKey('flashcard-${item.entry.id}'),
      entry: item.entry,
      direction: state.direction,
      flipped: state.flipped,
      onFlip: notifier.flipCard,
      onCorrect: () => notifier.answerFlashcard(true),
      onWrong: () => notifier.answerFlashcard(false),
    );
  }
}
