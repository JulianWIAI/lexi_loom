/// Main practice screen for the vocabulary trainer.
///
/// Reads [practiceSessionProvider] and routes to the correct mode widget
/// ([FlashcardWidget], [MultipleChoiceWidget], or [TypingWidget]) based on
/// [PracticeSessionState.effectiveMode].  When [PracticeSessionState.isComplete]
/// is true the body switches to [SessionSummaryScreen].
///
/// **Routing**: the [PracticeScreen] is wrapped in a [ProviderScope] that
/// overrides its filter args and session notifier in [router.dart], giving
/// each route push an independent session.
///
/// Architecture position: features/practice layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../l10n/app_localizations.dart';
import 'dictation_widget.dart';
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
        data: (state) {
          // No entries were due or queued — show a friendly empty state
          // instead of the summary screen (which would say "0 cards reviewed").
          if (state.items.isEmpty) {
            return _EmptySessionView();
          }
          return state.isComplete
              ? SessionSummaryScreen(
                  state: state,
                  onDone: () =>
                      ref.read(practiceSessionProvider.notifier).restart(),
                )
              : _SessionBody(state: state);
        },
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
  Size get preferredSize => const Size.fromHeight(24);

  @override
  Widget build(BuildContext context) {
    final double progress = state.items.isEmpty
        ? 0
        : state.currentIndex / state.items.length;
    final int displayedIndex = state.items.isEmpty
        ? 0
        : (state.currentIndex + 1).clamp(1, state.items.length);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Text('$displayedIndex / ${state.items.length}'),
          const SizedBox(width: 12),
          Expanded(
            child: LinearProgressIndicator(value: progress, minHeight: 4),
          ),
        ],
      ),
    );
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
    final mode = item.mode ?? state.effectiveMode;

    // Show a one-time info banner when multiple-choice was requested but falls
    // back to flashcard because there are fewer than 4 saved vocab entries.
    final bool showFallbackBanner =
        state.mode == kPracticeModeChoice && !state.hasEnoughForChoice;

    Widget body;

    if (mode == kPracticeModeDictation) {
      body = DictationWidget(
        key: ValueKey('dictation-${item.entry.id}'),
        item: item,
        onSubmit: notifier.submitDictation,
        onNext: notifier.next,
      );
    } else if (mode == kPracticeModeTyping) {
      body = TypingWidget(
        key: ValueKey('typing-${item.entry.id}'),
        item: item,
        direction: state.direction,
        onSubmit: notifier.submitTyping,
        onNext: notifier.next,
      );
    } else if (mode == kPracticeModeChoice && item.choiceOptions.isNotEmpty) {
      body = MultipleChoiceWidget(
        key: ValueKey('choice-${item.entry.id}'),
        item: item,
        direction: state.direction,
        onSelect: notifier.selectChoice,
        onNext: notifier.next,
      );
    } else {
      // Flashcard mode (default and fallback when choice has insufficient entries).
      body = FlashcardWidget(
        key: ValueKey('flashcard-${item.entry.id}'),
        entry: item.entry,
        direction: state.direction,
        flipped: state.flipped,
        onFlip: notifier.flipCard,
        onCorrect: () => notifier.answerFlashcard(true),
        onWrong: () => notifier.answerFlashcard(false),
        // Remaining cards including the current one — drives the deck-shadow count.
        deckCount: state.items.length - state.currentIndex,
      );
    }

    if (!showFallbackBanner) return body;

    return Column(
      children: [
        _ChoiceFallbackBanner(),
        Expanded(child: body),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Empty-session view
// ---------------------------------------------------------------------------

/// Shown when no entries are due and no new entries were queued.
///
/// Displayed instead of the session-complete summary (which would show
/// "0 cards reviewed") to give the user a friendlier, context-appropriate message.
class _EmptySessionView extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_outline, size: 72, color: colors.primary),
            const SizedBox(height: 16),
            Text(
              l10n.practiceEmptySession,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.practiceEmptySessionHint,
              style: Theme.of(context).textTheme.bodyLarge
                  ?.copyWith(color: colors.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Choice-fallback banner
// ---------------------------------------------------------------------------

/// Thin info banner shown once per session when multiple-choice mode falls
/// back to flashcard because fewer than 4 vocab entries are saved.
class _ChoiceFallbackBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Icon(
              Icons.info_outline,
              size: 18,
              color: colors.onSecondaryContainer,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l10n.practiceChoiceFallbackBanner,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: colors.onSecondaryContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
