/// State classes for the kana trainer session.
///
/// [KanaTrainerPhase] is the top-level phase enum; [KanaTrainerState] holds
/// the full session state read by [KanaTrainerNotifier] and rendered by
/// [KanaTrainerScreen].
///
/// Architecture position: features/learn/kana layer — owned by
/// [KanaTrainerNotifier] and consumed by [KanaTrainerScreen].
library;

import 'package:flutter/foundation.dart';

import '../../../data/models/kana_entry.dart';

/// The three phases of a kana trainer session.
enum KanaTrainerPhase {
  /// Setup: user chooses mode, script, and weak-only flag.
  setup,

  /// Active session: one character is shown at a time.
  session,

  /// All cards have been shown; session summary is displayed.
  summary,
}

/// Full state of the kana trainer session.
@immutable
class KanaTrainerState {
  /// Creates the initial setup state.
  const KanaTrainerState({
    this.phase = KanaTrainerPhase.setup,
    this.mode = 'typing',
    this.script = 'hiragana',
    this.weakOnly = false,
    this.sessionLength = 20,
    this.queue = const [],
    this.current,
    this.choices = const [],
    this.answered = false,
    this.lastCorrect = false,
    this.correctCount = 0,
    this.totalInSession = 0,
  });

  /// Current phase: setup, session, or summary.
  final KanaTrainerPhase phase;

  /// Practice mode: 'typing' or 'choice'.
  final String mode;

  /// Script filter: 'hiragana', 'katakana', or 'both'.
  final String script;

  /// Whether only weak characters (high error rate) are practised.
  final bool weakOnly;

  /// Maximum initial queue size per session.
  ///
  /// 0 means "all matching characters" (no cap).  Valid values: 0, 10, 20, 50.
  final int sessionLength;

  /// Remaining entries to show in this session.
  final List<KanaEntry> queue;

  /// The entry currently on screen.  Null during setup and summary.
  final KanaEntry? current;

  /// The four choices for choice mode (empty in typing mode).
  final List<KanaEntry> choices;

  /// Whether the user has answered the current card.
  final bool answered;

  /// Whether the last answer was correct (only valid when [answered] is true).
  final bool lastCorrect;

  /// Number of correct answers in this session so far.
  final int correctCount;

  /// Total number of cards presented in this session.
  final int totalInSession;

  /// Returns a copy with the given fields overridden.
  KanaTrainerState copyWith({
    KanaTrainerPhase? phase,
    String? mode,
    String? script,
    bool? weakOnly,
    int? sessionLength,
    List<KanaEntry>? queue,
    KanaEntry? current,
    List<KanaEntry>? choices,
    bool? answered,
    bool? lastCorrect,
    int? correctCount,
    int? totalInSession,
  }) => KanaTrainerState(
    phase: phase ?? this.phase,
    mode: mode ?? this.mode,
    script: script ?? this.script,
    weakOnly: weakOnly ?? this.weakOnly,
    sessionLength: sessionLength ?? this.sessionLength,
    queue: queue ?? this.queue,
    current: current ?? this.current,
    choices: choices ?? this.choices,
    answered: answered ?? this.answered,
    lastCorrect: lastCorrect ?? this.lastCorrect,
    correctCount: correctCount ?? this.correctCount,
    totalInSession: totalInSession ?? this.totalInSession,
  );
}
