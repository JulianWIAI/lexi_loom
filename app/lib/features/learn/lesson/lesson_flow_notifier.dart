/// Riverpod notifier that owns the lesson flow state machine.
///
/// The lesson progresses: learn step → quiz step → summary step.
///
/// **Provider scoping**: [lessonArgsProvider] must be overridden in the
/// [ProviderScope] that wraps [LessonScreen] in the router, exactly as
/// [practiceSessionArgsProvider] is scoped for the practice flow.
///
/// **Learn step**: [advanceLearn] moves through word cards one at a time.
/// After the last card, the quiz queue is built and state transitions to
/// [LessonQuizzing].
///
/// **Quiz step**: [recordQuizAnswer] records the user's answer and shows
/// feedback; [nextQuizItem] pops the queue.  Wrong answers are appended so
/// the word repeats until correct.  When every distinct word is mastered,
/// state transitions to [LessonSummary].
///
/// **Summary step**: [saveAndFinish] writes each word to the vocab DB at
/// SRS box 1 and calls [PathProgressRepository.markLessonComplete].
///
/// Architecture position: features/learn/lesson layer.
library;

import 'dart:math' show Random;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/path_progress_repository.dart';
import '../../../data/user_database.dart';
import '../../../data/user_database_provider.dart';
import '../../practice/session_item.dart';
import '../path/path_word.dart';
import 'lesson_args.dart';
import 'lesson_flow_state.dart';

// ---------------------------------------------------------------------------
// Args provider (overridden per screen in the router)
// ---------------------------------------------------------------------------

/// Holds the [LessonArgs] for the currently active lesson screen.
///
/// **Must** be overridden in the [ProviderScope] that wraps [LessonScreen];
/// the error thrown by the default value ensures incorrect use is caught early.
final lessonArgsProvider = Provider<LessonArgs>(
  (_) => throw UnimplementedError(
    'lessonArgsProvider is not overridden in this ProviderScope. '
    'Open the lesson screen via pushLesson() (lesson_navigation.dart) or '
    'context.pushNamed(kRouteLesson, extra: LessonArgs(...)). '
    'The router.dart route builder wraps LessonScreen in a ProviderScope '
    'that overrides both lessonArgsProvider and lessonFlowProvider.',
  ),
);

// ---------------------------------------------------------------------------
// Lesson flow provider
// ---------------------------------------------------------------------------

/// Provider for the [LessonFlowNotifier].
///
/// Not auto-disposed — the lesson state must survive widget rebuilds.
/// The owning [ProviderScope] in the router disposes it when the route is
/// popped.
final lessonFlowProvider =
    NotifierProvider<LessonFlowNotifier, LessonFlowState>(
      LessonFlowNotifier.new,
    );

// ---------------------------------------------------------------------------
// Notifier
// ---------------------------------------------------------------------------

/// Manages the full lesson lifecycle: learn → quiz → summary → save.
class LessonFlowNotifier extends Notifier<LessonFlowState> {
  final Random _rng = Random();

  @override
  LessonFlowState build() {
    final args = ref.read(lessonArgsProvider);
    return LessonLearning(wordIndex: 0, totalWords: args.words.length);
  }

  // ── Learn step ──────────────────────────────────────────────────────────────

  /// Advances to the next learn card.
  ///
  /// Transitions to [LessonQuizzing] after the last card.
  void advanceLearn() {
    final args = ref.read(lessonArgsProvider);
    final s = state as LessonLearning;
    if (s.isSavingWord) return;
    final int next = s.wordIndex + 1;
    if (next < args.words.length) {
      state = LessonLearning(
        wordIndex: next,
        totalWords: s.totalWords,
        checkedWordIds: s.checkedWordIds,
      );
    } else {
      state = _buildInitialQuiz(args);
    }
  }

  /// Toggles the current learn card between its headword and meaning sides.
  void flipLearnCard() {
    final LessonFlowState current = state;
    if (current is! LessonLearning || current.isSavingWord) return;
    state = LessonLearning(
      wordIndex: current.wordIndex,
      totalWords: current.totalWords,
      isFlipped: !current.isFlipped,
      checkedWordIds: current.checkedWordIds,
    );
  }

  /// Adds the flipped lesson word to the vocabulary and marks it learned.
  ///
  /// No-op unless the current card is flipped and has not already been saved.
  /// Database errors are rethrown after clearing the saving state so the UI
  /// can show an actionable error.
  Future<void> markCurrentWordLearned() async {
    final LessonFlowState current = state;
    if (current is! LessonLearning ||
        !current.isFlipped ||
        current.isSavingWord) {
      return;
    }

    final args = ref.read(lessonArgsProvider);
    final PathWord word = args.words[current.wordIndex];
    if (current.checkedWordIds.contains(word.lemmaId)) return;
    final vocabRepo = ref.read(vocabRepositoryProvider);

    state = LessonLearning(
      wordIndex: current.wordIndex,
      totalWords: current.totalWords,
      isFlipped: true,
      checkedWordIds: current.checkedWordIds,
      isSavingWord: true,
    );

    try {
      await vocabRepo.add(
        language: args.language,
        headwordText: word.text,
        lemmaId: word.lemmaId,
        englishGloss: word.vocabGloss,
        senseDefinition: word.definition,
        categoryName: word.categoryName,
      );
      await vocabRepo.markLearned(
        language: args.language,
        headwordText: word.text,
        englishGloss: word.vocabGloss,
        freqRank: word.freqRank,
      );

      final LessonFlowState latest = state;
      if (latest is LessonLearning && latest.wordIndex == current.wordIndex) {
        state = LessonLearning(
          wordIndex: latest.wordIndex,
          totalWords: latest.totalWords,
          isFlipped: latest.isFlipped,
          checkedWordIds: Set<int>.unmodifiable({
            ...latest.checkedWordIds,
            word.lemmaId,
          }),
        );
      }
    } catch (error, stackTrace) {
      final LessonFlowState latest = state;
      if (latest is LessonLearning && latest.wordIndex == current.wordIndex) {
        state = LessonLearning(
          wordIndex: latest.wordIndex,
          totalWords: latest.totalWords,
          isFlipped: latest.isFlipped,
          checkedWordIds: latest.checkedWordIds,
        );
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  // ── Quiz step ───────────────────────────────────────────────────────────────

  /// Records the user's answer to the current quiz item and shows feedback.
  ///
  /// No-op when already showing feedback (prevents double-submit).
  void recordQuizAnswer(SessionAnswer answer) {
    final s = state as LessonQuizzing;
    if (s.showingFeedback || s.queue.isEmpty) return;

    // Update the first item in the queue with the recorded answer.
    final updated = s.queue.first.withAnswer(answer);
    state = LessonQuizzing(
      queue: [updated, ...s.queue.skip(1)],
      masteredCount: s.masteredCount,
      totalWords: s.totalWords,
      showingFeedback: true,
    );
  }

  /// Advances past the feedback screen to the next quiz item.
  ///
  /// Correct/close answers increment [LessonQuizzing.masteredCount] and
  /// remove the item from the queue.  Wrong answers append a fresh copy of
  /// the item to the end of the queue so it repeats.
  void nextQuizItem() {
    final s = state as LessonQuizzing;
    if (!s.showingFeedback || s.queue.isEmpty) return;

    final args = ref.read(lessonArgsProvider);
    final SessionItem answered = s.queue.first;
    final List<SessionItem> tail = s.queue.skip(1).toList();

    final bool correct =
        answered.answer == SessionAnswer.correct ||
        answered.answer == SessionAnswer.close;

    int mastered = s.masteredCount;
    List<SessionItem> newQueue;

    if (correct) {
      mastered += 1;
      newQueue = tail;
    } else {
      // Append a retry item with the alternate mode (MC ↔ typing).
      final bool wasChoice = answered.choiceOptions.isNotEmpty;
      final allEntries = args.words
          .map((w) => _toVocabEntry(w, args.language))
          .toList();
      newQueue = [
        ...tail,
        _makeItem(
          answered.entry,
          useChoice: !wasChoice && allEntries.length >= 4,
          allEntries: allEntries,
        ),
      ];
    }

    if (mastered >= s.totalWords) {
      state = LessonSummary(correctCount: mastered, totalWords: s.totalWords);
      return;
    }

    state = LessonQuizzing(
      queue: newQueue,
      masteredCount: mastered,
      totalWords: s.totalWords,
      showingFeedback: false,
    );
  }

  // ── Summary step ────────────────────────────────────────────────────────────

  /// Saves all lesson words to the vocabulary DB and marks the lesson complete.
  ///
  /// Words are added at SRS box 1 (new).  If a word was already in the
  /// vocabulary, [VocabRepository.add] is a no-op for that entry.
  /// [PathProgressRepository.markLessonComplete] upserts the progress row.
  Future<void> saveAndFinish() async {
    final s = state as LessonSummary;
    if (s.saved) return;

    final args = ref.read(lessonArgsProvider);
    final vocabRepo = ref.read(vocabRepositoryProvider);
    final progressRepo = ref.read(pathProgressRepositoryProvider);

    // Add each word to the vocabulary and mark it as learned.
    for (final word in args.words) {
      await vocabRepo.add(
        language: args.language,
        headwordText: word.text,
        lemmaId: word.lemmaId,
        englishGloss: word.vocabGloss,
        senseDefinition: word.definition,
        categoryName: word.categoryName,
      );
      // Write the learned timestamp so progress rings and list counters update.
      await vocabRepo.markLearned(
        language: args.language,
        headwordText: word.text,
        englishGloss: word.vocabGloss,
        freqRank: word.freqRank,
      );
    }

    // Record lesson completion.
    await progressRepo.markLessonComplete(
      lesson: LessonKey(
        language: args.language,
        level: args.level,
        unitKey: args.unitKey,
        lessonIndex: args.lessonIndex,
      ),
      score: s.correctCount,
    );

    state = LessonSummary(
      correctCount: s.correctCount,
      totalWords: s.totalWords,
      saved: true,
    );
  }

  // ── Private helpers ──────────────────────────────────────────────────────────

  /// Builds the initial quiz state from [args].
  ///
  /// Words are shuffled so the quiz order differs from the learn order.
  /// Mode alternates: even-index items use multiple-choice (when ≥4 words
  /// are available for distractors), odd-index items use typing.
  LessonQuizzing _buildInitialQuiz(LessonArgs args) {
    final allEntries = args.words
        .map((w) => _toVocabEntry(w, args.language))
        .toList();
    final shuffled = List.of(allEntries)..shuffle(_rng);

    final items = List.generate(shuffled.length, (i) {
      return _makeItem(
        shuffled[i],
        useChoice: allEntries.length >= 4 && i.isEven,
        allEntries: allEntries,
      );
    });

    return LessonQuizzing(
      queue: items,
      masteredCount: 0,
      totalWords: args.words.length,
    );
  }

  /// Builds a [SessionItem] for [entry].
  ///
  /// [useChoice] = true populates [SessionItem.choiceOptions] with the correct
  /// entry plus three distractors from [allEntries].  False → typing mode
  /// (empty choiceOptions).
  SessionItem _makeItem(
    VocabEntry entry, {
    required bool useChoice,
    required List<VocabEntry> allEntries,
  }) {
    if (!useChoice) return SessionItem(entry: entry);

    // Pick 3 distractors at random from words other than the correct one.
    final pool = allEntries.where((e) => e.id != entry.id).toList()
      ..shuffle(_rng);
    final distractors = pool.take(3).toList();
    final options = [entry, ...distractors]..shuffle(_rng);
    return SessionItem(entry: entry, choiceOptions: options);
  }
}

// ---------------------------------------------------------------------------
// Converter (top-level so it can be referenced from tests)
// ---------------------------------------------------------------------------

/// Creates a [VocabEntry] from a [PathWord] for saving after a lesson.
///
/// Uses [PathWord.lemmaId] as the entry [id] — unique within a lesson.
/// [box] is 1 so the word enters the SRS at the first review interval
/// (1 day) rather than box 0 (immediate re-review).  The lesson quiz
/// already verified the user knows the word, so box 0 would be redundant.
VocabEntry pathWordToVocabEntry(PathWord w, String language) => VocabEntry(
  id: w.lemmaId,
  language: language,
  headwordText: w.text,
  lemmaId: w.lemmaId,
  englishGloss: w.vocabGloss,
  senseDefinition: w.definition,
  categoryName: w.categoryName,
  addedAt: DateTime.now(),
  box: 1,
  streak: 0,
);

// Private alias used inside the notifier class.
VocabEntry _toVocabEntry(PathWord w, String language) =>
    pathWordToVocabEntry(w, language);
