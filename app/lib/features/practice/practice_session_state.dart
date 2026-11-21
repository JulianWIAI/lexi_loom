/// Immutable state class for [PracticeSessionNotifier].
///
/// Holds the ordered list of session items, the cursor position, flashcard
/// flip flag, and aggregate counts used by the summary screen.
///
/// Architecture position: features/practice layer.
library;

import '../../core/constants.dart';
import '../../data/user_database.dart';
import 'session_item.dart';

/// Full state of an in-progress practice session.
class PracticeSessionState {
  /// Creates the session state.
  const PracticeSessionState({
    required this.items,
    required this.mode,
    required this.direction,
    this.currentIndex = 0,
    this.flipped = false,
    this.allEntries = const [],
  });

  /// Ordered list of entries for this session.
  final List<SessionItem> items;

  /// Practice mode in effect for this session ([kPracticeModeFlashcard] etc.).
  ///
  /// Captured from settings at session-build time so a mid-session settings
  /// change does not break the current session.
  final String mode;

  /// Practice direction for this session ([kPracticeDirectionForeignFirst] etc.).
  final String direction;

  /// Index of the entry currently shown (0-based).
  final int currentIndex;

  /// Whether the current flashcard is showing its back face.
  ///
  /// Always false in choice and typing modes.
  final bool flipped;

  /// All vocab entries of the session language, used to generate choice
  /// distractors in multiple-choice mode.
  final List<VocabEntry> allEntries;

  // ── Derived getters ──────────────────────────────────────────────────────────

  /// True when all items have been answered (session over).
  bool get isComplete => currentIndex >= items.length;

  /// The item currently displayed, or null when [isComplete].
  SessionItem? get currentItem => isComplete ? null : items[currentIndex];

  /// Whether enough entries exist for multiple-choice mode (needs ≥4).
  bool get hasEnoughForChoice => allEntries.length >= 4;

  /// The mode actually used, falling back to flashcard when choice needs more
  /// entries than are available.
  String get effectiveMode =>
      (mode == kPracticeModeChoice && !hasEnoughForChoice)
      ? kPracticeModeFlashcard
      : mode;

  // ── Aggregate counts (used by summary screen) ─────────────────────────────

  /// Number of items answered correctly (not counting 'close').
  int get correctCount =>
      items.where((i) => i.answer == SessionAnswer.correct).length;

  /// Number of items answered with a 'close' (one-typo) result.
  int get closeCount =>
      items.where((i) => i.answer == SessionAnswer.close).length;

  /// Number of items answered incorrectly.
  int get wrongCount =>
      items.where((i) => i.answer == SessionAnswer.wrong).length;

  /// Number of items that triggered mastery during this session.
  int get masteredCount => items.where((i) => i.becameMastered).length;

  // ── Mutation helper ──────────────────────────────────────────────────────────

  /// Returns a copy with selected fields replaced.
  PracticeSessionState copyWith({
    List<SessionItem>? items,
    int? currentIndex,
    bool? flipped,
  }) => PracticeSessionState(
    items: items ?? this.items,
    mode: mode,
    direction: direction,
    currentIndex: currentIndex ?? this.currentIndex,
    flipped: flipped ?? this.flipped,
    allEntries: allEntries,
  );
}
