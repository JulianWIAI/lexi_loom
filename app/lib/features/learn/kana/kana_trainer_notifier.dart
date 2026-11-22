/// Riverpod notifier for the kana trainer session.
///
/// Manages the full session lifecycle: setup configuration, card queue,
/// answer evaluation, stats recording, and session summary.
///
/// Wrong answers are re-added to the end of the queue so the character
/// is repeated until answered correctly at least once per session.
///
/// Architecture position: features/learn/kana layer — consumed by
/// [KanaTrainerScreen].
library;

import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/kana_entry.dart';
import '../../../data/repositories/kana_repository.dart';
import '../../../data/repositories/kana_stats_repository.dart';
import 'kana_answer_checker.dart';
import 'kana_trainer_state.dart';

/// Riverpod notifier that owns [KanaTrainerState].
///
/// Call [startSession] to transition from setup to the first card.
/// Call [checkTyping] or [selectChoice] when the user answers.
/// Call [next] to advance after the feedback is shown.
class KanaTrainerNotifier extends Notifier<KanaTrainerState> {
  final Random _rng = Random();

  @override
  KanaTrainerState build() => const KanaTrainerState();

  // ── Session start ─────────────────────────────────────────────────────────

  /// Builds the queue and transitions to [KanaTrainerPhase.session].
  ///
  /// [mode] must be 'typing' or 'choice'.
  /// [script] must be 'hiragana', 'katakana', or 'both'.
  /// When [weakOnly] is true only characters with a high error rate are
  /// included; if none qualify the full set is used as a fallback.
  /// [sessionLength] caps the initial queue size (0 = all matching characters).
  Future<void> startSession({
    required String mode,
    required String script,
    required bool weakOnly,
    required int sessionLength,
  }) async {
    final List<KanaEntry> all =
        await ref.read(kanaEntriesProvider.future);
    final KanaStatsRepository statsRepo =
        await ref.read(kanaStatsRepositoryProvider.future);

    // Filter by script.
    final List<KanaEntry> scriptFiltered = script == 'both'
        ? all
        : all.where((e) => e.script == script).toList();

    // Apply weak-only filter; fall back to full set if no weak chars yet.
    List<KanaEntry> queue;
    if (weakOnly) {
      final List<KanaEntry> weak = statsRepo.weakEntries(scriptFiltered);
      queue = weak.isNotEmpty ? weak : scriptFiltered;
    } else {
      queue = scriptFiltered;
    }

    queue = List<KanaEntry>.from(queue)..shuffle(_rng);

    // Cap the queue to sessionLength entries when a limit is set.
    // Wrong-answer re-queuing still applies within that initial set.
    if (sessionLength > 0 && queue.length > sessionLength) {
      queue = queue.sublist(0, sessionLength);
    }

    final KanaEntry first = queue.removeAt(0);
    final List<KanaEntry> choices = mode == 'choice'
        ? _buildChoices(first, scriptFiltered)
        : const [];

    state = state.copyWith(
      phase: KanaTrainerPhase.session,
      mode: mode,
      script: script,
      weakOnly: weakOnly,
      sessionLength: sessionLength,
      queue: queue,
      current: first,
      choices: choices,
      answered: false,
      lastCorrect: false,
      correctCount: 0,
      totalInSession: queue.length + 1,
    );
  }

  // ── Answer evaluation ─────────────────────────────────────────────────────

  /// Checks a typed romaji answer against the current card.
  ///
  /// Updates [KanaTrainerState.answered] and [KanaTrainerState.lastCorrect].
  /// Has no effect when [KanaTrainerState.answered] is already true.
  void checkTyping(String typed) {
    if (state.answered || state.current == null) return;
    final bool correct = KanaAnswerChecker.isCorrect(typed, state.current!);
    state = state.copyWith(answered: true, lastCorrect: correct);
  }

  /// Records that the user selected [picked] in choice mode.
  ///
  /// Has no effect when [KanaTrainerState.answered] is already true.
  void selectChoice(KanaEntry picked) {
    if (state.answered || state.current == null) return;
    final bool correct = picked.character == state.current!.character;
    state = state.copyWith(answered: true, lastCorrect: correct);
  }

  // ── Advance ───────────────────────────────────────────────────────────────

  /// Persists stats for the current card and advances to the next.
  ///
  /// If the last answer was wrong the current card is appended to the end of
  /// the queue so it is shown again later in the session.
  Future<void> next() async {
    if (!state.answered || state.current == null) return;

    final KanaEntry done = state.current!;
    final bool correct = state.lastCorrect;

    // Persist to SharedPreferences in the background; session continues
    // regardless of whether the write completes immediately.
    ref.read(kanaStatsRepositoryProvider.future).then(
      (repo) => repo.record(done.character, correct: correct),
    );

    final int newCorrect =
        state.correctCount + (correct ? 1 : 0);
    List<KanaEntry> remaining = List<KanaEntry>.from(state.queue);

    // Re-add wrong answers to the end of the queue.
    if (!correct) remaining.add(done);

    if (remaining.isEmpty) {
      // Session complete — transition to summary.
      state = state.copyWith(
        phase: KanaTrainerPhase.summary,
        correctCount: newCorrect,
        queue: const [],
      );
      return;
    }

    final KanaEntry next = remaining.removeAt(0);
    final List<KanaEntry> scriptFiltered = await ref
        .read(kanaEntriesProvider.future)
        .then(
          (all) => state.script == 'both'
              ? all
              : all.where((e) => e.script == state.script).toList(),
        );
    final List<KanaEntry> choices = state.mode == 'choice'
        ? _buildChoices(next, scriptFiltered)
        : const [];

    state = state.copyWith(
      current: next,
      queue: remaining,
      choices: choices,
      answered: false,
      lastCorrect: false,
      correctCount: newCorrect,
    );
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  /// Returns to the setup phase without discarding mode/script preferences.
  void resetToSetup() {
    state = state.copyWith(
      phase: KanaTrainerPhase.setup,
      queue: const [],
      choices: const [],
      answered: false,
      correctCount: 0,
      totalInSession: 0,
    );
  }

  // ── Private helpers ───────────────────────────────────────────────────────

  /// Builds a shuffled list of four [KanaEntry]s: one correct + three distractors.
  List<KanaEntry> _buildChoices(
    KanaEntry correct,
    List<KanaEntry> allInScript,
  ) {
    final List<KanaEntry> distractors = KanaAnswerChecker.pickDistractors(
      correct,
      allInScript,
      count: 3,
      random: _rng,
    );
    final List<KanaEntry> choices = [correct, ...distractors]..shuffle(_rng);
    return choices;
  }
}

/// Auto-dispose provider for [KanaTrainerNotifier].
///
/// Auto-disposed so the session state is released when the user leaves the
/// trainer screen, ensuring a fresh setup view on re-entry.
final kanaTrainerNotifierProvider =
    NotifierProvider.autoDispose<KanaTrainerNotifier, KanaTrainerState>(
      KanaTrainerNotifier.new,
    );
