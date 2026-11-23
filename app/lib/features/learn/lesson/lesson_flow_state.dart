/// Sealed state classes for the lesson flow state machine.
///
/// The lesson progresses through three phases:
///   [LessonLearning] → [LessonQuizzing] → [LessonSummary]
///
/// Architecture position: features/learn/lesson layer.
library;

import 'package:flutter/foundation.dart' show immutable;

import '../../practice/session_item.dart';

/// Base class for all lesson flow states.
@immutable
sealed class LessonFlowState {
  const LessonFlowState();
}

/// The user is working through the learn-step cards.
///
/// Displays one word card at a time, ordered by freq_rank.
@immutable
final class LessonLearning extends LessonFlowState {
  /// Creates a learning state.
  const LessonLearning({
    required this.wordIndex,
    required this.totalWords,
    this.isFlipped = false,
    this.checkedWordIds = const <int>{},
    this.isSavingWord = false,
  });

  /// 0-based index of the word currently displayed.
  final int wordIndex;

  /// Total number of words in this lesson.
  final int totalWords;

  /// Whether the current learn card is showing its meaning side.
  final bool isFlipped;

  /// Lemma IDs already added to the learner's vocabulary from this lesson.
  final Set<int> checkedWordIds;

  /// Whether the current checked word is being saved to the vocabulary DB.
  final bool isSavingWord;

  /// True when this is the last learn card — tapping "Next" starts the quiz.
  bool get isLastWord => wordIndex + 1 >= totalWords;
}

/// The user is answering quiz questions.
///
/// [queue] is the ordered list of [SessionItem]s still to answer.  The first
/// element is the active question.  Wrong answers are appended to the end of
/// the queue so the word is repeated until answered correctly.
@immutable
final class LessonQuizzing extends LessonFlowState {
  /// Creates a quizzing state.
  const LessonQuizzing({
    required this.queue,
    required this.masteredCount,
    required this.totalWords,
    this.showingFeedback = false,
  });

  /// Remaining items to answer, ordered front-to-back.
  final List<SessionItem> queue;

  /// Number of distinct words answered correctly so far.
  final int masteredCount;

  /// Total distinct words in this lesson (the target for [masteredCount]).
  final int totalWords;

  /// True after the user submits an answer and before they tap Next — the
  /// quiz widget shows green/red feedback during this window.
  final bool showingFeedback;

  /// The item currently displayed, or null when the queue is empty.
  SessionItem? get currentItem => queue.isEmpty ? null : queue.first;

  /// True once every distinct word has been answered correctly at least once.
  bool get isDone => masteredCount >= totalWords;
}

/// The lesson quiz is complete; the user can save words and return.
@immutable
final class LessonSummary extends LessonFlowState {
  /// Creates a summary state.
  const LessonSummary({
    required this.correctCount,
    required this.totalWords,
    this.saved = false,
  });

  /// Number of words answered correctly on first attempt.
  final int correctCount;

  /// Total words in the lesson.
  final int totalWords;

  /// True after [LessonFlowNotifier.saveAndFinish] completes successfully.
  final bool saved;
}
