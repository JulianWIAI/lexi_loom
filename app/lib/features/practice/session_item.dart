/// Per-entry state for one practice session item.
///
/// [SessionItem] wraps a [VocabEntry] with the answer the user gave and
/// whether that answer triggered mastery.  Pre-computed choice options are
/// stored here so the [MultipleChoiceWidget] never needs to shuffle at build time.
///
/// Architecture position: features/practice layer.
library;

import '../../data/user_database.dart';

/// The outcome of answering a session item.
enum SessionAnswer {
  /// Entry has not been answered yet in this session.
  unanswered,

  /// User typed or chose the exact (or normalised-equal) answer.
  correct,

  /// User typed an answer one edit away from correct (typing mode only).
  close,

  /// User answered incorrectly.
  wrong,
}

/// One entry in a practice session together with its session-scoped state.
class SessionItem {
  /// Creates a session item.
  const SessionItem({
    required this.entry,
    this.answer = SessionAnswer.unanswered,
    this.becameMastered = false,
    this.choiceOptions = const [],
    this.mode,
  });

  /// Concrete practice mode assigned to this item in a Mixed session, or null
  /// when the session mode applies to every item.
  final String? mode;

  /// The vocabulary entry being practised.
  final VocabEntry entry;

  /// The answer the user gave, or [SessionAnswer.unanswered] if not yet seen.
  final SessionAnswer answer;

  /// True when answering this item correctly triggered the mastery threshold.
  final bool becameMastered;

  /// Pre-shuffled choice options for multiple-choice mode (1 correct + 3
  /// distractors).  Empty when the session is not in choice mode or when
  /// there are fewer than 4 entries in the user's vocabulary.
  final List<VocabEntry> choiceOptions;

  /// True when the user has submitted an answer (regardless of correctness).
  bool get isAnswered => answer != SessionAnswer.unanswered;

  /// Returns a copy with [answer] and optionally [becameMastered] updated.
  SessionItem withAnswer(
    SessionAnswer a, {
    bool mastered = false,
    VocabEntry? entry,
  }) => SessionItem(
    entry: entry ?? this.entry,
    answer: a,
    becameMastered: mastered,
    choiceOptions: choiceOptions,
    mode: mode,
  );

  /// Returns a copy with the per-item practice [mode] set.
  SessionItem withMode(String mode) => SessionItem(
    entry: entry,
    answer: answer,
    becameMastered: becameMastered,
    choiceOptions: choiceOptions,
    mode: mode,
  );
}
