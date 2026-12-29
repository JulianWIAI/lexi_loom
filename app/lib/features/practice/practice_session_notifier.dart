/// Riverpod notifier that owns the practice session lifecycle.
///
/// **Provider scoping**: [practiceSessionArgsProvider] is intended to be
/// overridden in the [ProviderScope] that wraps [PracticeScreen] in the router.
/// This gives each screen push an isolated, fresh session without needing a
/// family provider:
/// ```dart
/// ProviderScope(
///   overrides: [practiceSessionArgsProvider.overrideWithValue(args)],
///   child: const PracticeScreen(),
/// )
/// ```
///
/// Session-build steps (in [PracticeSessionNotifier.build]):
///   1. Read mode, direction and cap from [SettingsService].
///   2. Apply debug clock offset (debug builds only).
///   3. Call [VocabRepository.findSessionEntries] to get the ordered entry list.
///   4. Load all entries of the session language for choice distractors.
///   5. Pre-compute shuffled choice options per item.
///
/// Answer flows:
///   - Flashcard: [flipCard] → [answerFlashcard] (auto-advances).
///   - Choice: [selectChoice] records the result, UI shows feedback, [next] advances.
///   - Typing: [submitTyping] evaluates input, UI shows feedback, [next] advances.
///
/// Architecture position: features/practice layer.
library;

import 'dart:math' show Random;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/kana_to_romaji.dart';
import '../../data/lemma_repository_provider.dart';
import '../../data/repositories/vocab_repository.dart';
import '../../data/settings_providers.dart';
import '../../data/user_database.dart';
import '../../data/user_database_provider.dart';
import '../../services/settings_service.dart';
import '../../services/srs_service.dart';
import '../../services/typing_comparator.dart';
import 'mixed_mode_planner.dart';
import 'practice_session_args.dart';
import 'practice_session_state.dart';
import 'session_item.dart';

// ---------------------------------------------------------------------------
// Args provider (overridden in the route builder)
// ---------------------------------------------------------------------------

/// Holds the [PracticeSessionArgs] for the currently active practice screen.
///
/// **Must** be overridden in the [ProviderScope] that wraps [PracticeScreen];
/// the default value is used as a safe fallback (all-entries, no filter).
final practiceSessionArgsProvider = Provider<PracticeSessionArgs>(
  (_) => const PracticeSessionArgs(),
);

// ---------------------------------------------------------------------------
// Notifier
// ---------------------------------------------------------------------------

/// Manages one complete practice session from load to summary.
class PracticeSessionNotifier extends AsyncNotifier<PracticeSessionState> {
  @override
  Future<PracticeSessionState> build() async {
    final args = ref.watch(practiceSessionArgsProvider);
    final VocabRepository repo = ref.read(vocabRepositoryProvider);
    final settingsSvc = await ref.watch(settingsServiceProvider.future);

    final String mode = settingsSvc.getPracticeMode();
    final String direction = settingsSvc.getPracticeDirection();
    final int cap = settingsSvc.getPracticeCap();

    // In debug builds the user may advance the SRS clock to test intervals.
    final int debugDays = kDebugMode
        ? settingsSvc.getDebugClockOffsetDays()
        : 0;
    final DateTime now = DateTime.now().add(Duration(days: debugDays));
    final int endOfTodayMs =
        DateTime(now.year, now.month, now.day + 1).millisecondsSinceEpoch - 1;

    // When a list filter is active it overrides language/category — the list is
    // the authoritative scope and may contain words from multiple languages.
    final entries = await repo.findSessionEntries(
      language: args.listId != null ? null : args.language,
      category: args.listId != null ? null : args.category,
      listId: args.listId,
      cap: cap,
      dueBefore: endOfTodayMs,
    );

    // Load all entries of the same language to populate choice distractors.
    final allEntries = await repo.watchAll(language: args.language).first;

    final items = _buildItems(entries, allEntries, mode, direction);

    return PracticeSessionState(
      items: List.unmodifiable(items),
      mode: mode,
      direction: direction,
      batchSize: cap,
      allEntries: List.unmodifiable(allEntries),
    );
  }

  // ── Flashcard flow ──────────────────────────────────────────────────────────

  /// Reveals the back face of the current flashcard.
  ///
  /// No-op when already flipped or when not in flashcard mode.
  void flipCard() {
    final s = state.asData?.value;
    if (s == null || s.isComplete || s.flipped) return;
    state = AsyncData(s.copyWith(flipped: true));
  }

  /// Records a flashcard answer and auto-advances to the next item.
  ///
  /// [correct] = true maps to a correct SRS update; false maps to wrong.
  Future<void> answerFlashcard(bool correct) => _recordAnswer(
    correct ? SessionAnswer.correct : SessionAnswer.wrong,
    srsCorrect: correct,
    advance: true,
  );

  // ── Multiple-choice flow ────────────────────────────────────────────────────

  /// Records the choice the user selected and shows feedback.
  ///
  /// [selectedEntryId] is compared with the current entry's id to determine
  /// correctness.  Does not advance — the UI waits for [next].
  Future<void> selectChoice(int selectedEntryId) {
    final s = state.asData?.value;
    if (s == null || s.isComplete || s.currentItem!.isAnswered) {
      return Future.value();
    }
    final bool correct = selectedEntryId == s.currentItem!.entry.id;
    return _recordAnswer(
      correct ? SessionAnswer.correct : SessionAnswer.wrong,
      srsCorrect: correct,
      advance: false,
    );
  }

  // ── Typing flow ─────────────────────────────────────────────────────────────

  /// Evaluates [typed] against the expected word and records the answer.
  ///
  /// Direction-aware:
  ///   - [kPracticeDirectionForeignFirst]: user sees the foreign word and types
  ///     English.  Any ' / '-separated headword in [VocabEntry.englishGloss]
  ///     is accepted via [TypingComparator.compareAny].
  ///   - [kPracticeDirectionEnFirst]: user sees the English headwords and types
  ///     the foreign word.  Exact (normalised) match via [TypingComparator.compare].
  ///
  /// Close answers (one edit away) count as correct for SRS advancement.
  /// Does not advance — the UI waits for [next].
  Future<void> submitTyping(String typed) async {
    final s = state.asData?.value;
    if (s == null || s.isComplete || s.currentItem!.isAnswered) return;

    final VocabEntry entry = s.currentItem!.entry;
    final TypingResult result;

    if (s.direction == kPracticeDirectionForeignFirst) {
      // User sees the foreign word and must type any English headword.
      // Split on ' / ' to get individual accepted alternatives.
      // Fall back to headwordText for migrated entries where englishGloss is ''.
      final List<String> accepted = entry.englishGloss.isEmpty
          ? [entry.headwordText]
          : entry.englishGloss.split(' / ');
      result = TypingComparator.compareAny(typed, accepted);
    } else if (entry.language == 'ja') {
      // For Japanese (en-first) the user types the foreign word, which may be
      // in kanji, kana or romaji.  Accept all three representations so the user
      // is not penalised for a valid kana/romaji answer to a kanji headword.
      final String? reading = await ref.read(
        headwordReadingProvider((text: entry.headwordText, langCode: 'ja'))
            .future,
      );
      final List<String> accepted = [entry.headwordText];
      if (reading != null) {
        accepted
          ..add(reading)
          ..add(kanaToRomaji(reading));
      }
      result = TypingComparator.compareAny(typed, accepted);
    } else {
      // User sees English headwords and must type the foreign headword.
      result = TypingComparator.compare(typed, entry.headwordText);
    }

    final SessionAnswer answer = switch (result) {
      TypingResult.correct => SessionAnswer.correct,
      TypingResult.close => SessionAnswer.close,
      TypingResult.wrong => SessionAnswer.wrong,
    };
    // 'close' (one typo) is treated as correct for SRS purposes.
    final bool srsCorrect = result != TypingResult.wrong;

    return _recordAnswer(answer, srsCorrect: srsCorrect, advance: false);
  }

  // ── Dictation flow ─────────────────────────────────────────────────────────

  /// Evaluates [typed] against the foreign headword for dictation mode.
  ///
  /// Dictation always expects [VocabEntry.headwordText] regardless of session
  /// direction, because the user listened to the foreign word and must write
  /// it back.  One-typo answers count as correct for SRS advancement.
  /// Does not advance — the UI waits for [next].
  Future<void> submitDictation(String typed) async {
    final s = state.asData?.value;
    if (s == null || s.isComplete || s.currentItem!.isAnswered) return;
    final VocabEntry entry = s.currentItem!.entry;
    final TypingResult result;

    if (entry.language == 'ja') {
      // Dictation for Japanese: user heard kanji TTS and must write it back.
      // Accept kanji, kana, or romaji — the user may not be able to input kanji.
      final String? reading = await ref.read(
        headwordReadingProvider((text: entry.headwordText, langCode: 'ja'))
            .future,
      );
      final List<String> accepted = [entry.headwordText];
      if (reading != null) {
        accepted
          ..add(reading)
          ..add(kanaToRomaji(reading));
      }
      result = TypingComparator.compareAny(typed, accepted);
    } else {
      result = TypingComparator.compare(typed, entry.headwordText);
    }

    final SessionAnswer answer = switch (result) {
      TypingResult.correct => SessionAnswer.correct,
      TypingResult.close => SessionAnswer.close,
      TypingResult.wrong => SessionAnswer.wrong,
    };
    final bool srsCorrect = result != TypingResult.wrong;
    return _recordAnswer(answer, srsCorrect: srsCorrect, advance: false);
  }

  // ── Shared advancement ──────────────────────────────────────────────────────

  /// Advances to the next item after displaying feedback.
  ///
  /// Used by choice and typing modes after showing the result.
  void next() {
    final s = state.asData?.value;
    if (s == null || s.isComplete) return;
    state = AsyncData(
      s.copyWith(currentIndex: s.currentIndex + 1, flipped: false),
    );
  }

  /// Loads the next SRS batch, or starts a new cycle after the pool is exhausted.
  ///
  /// SRS-updated entries are no longer due in the current cycle. When no
  /// eligible entries remain, the reviewed cycle is replayed in batches.
  Future<void> restart() async {
    final PracticeSessionState? s = state.asData?.value;
    if (s == null || !s.isComplete || s.items.isEmpty) return;

    state = const AsyncLoading<PracticeSessionState>();
    try {
      final PracticeSessionArgs args = ref.read(practiceSessionArgsProvider);
      final VocabRepository repo = ref.read(vocabRepositoryProvider);
      final settingsSvc = await ref.read(settingsServiceProvider.future);
      final List<VocabEntry> cycleEntries = List<VocabEntry>.of(s.cycleEntries);
      List<VocabEntry> nextEntries;
      bool replayingCycle = s.replayingCycle;
      int replayOffset = s.replayOffset;

      if (replayingCycle) {
        final int start = replayOffset >= cycleEntries.length
            ? 0
            : replayOffset;
        nextEntries = cycleEntries.skip(start).take(s.batchSize).toList();
        replayOffset = start + nextEntries.length;
      } else {
        final int debugDays = kDebugMode
            ? settingsSvc.getDebugClockOffsetDays()
            : 0;
        final DateTime now = DateTime.now().add(Duration(days: debugDays));
        final int endOfTodayMs =
            DateTime(now.year, now.month, now.day + 1).millisecondsSinceEpoch -
            1;
        nextEntries = await repo.findSessionEntries(
          language: args.listId != null ? null : args.language,
          category: args.listId != null ? null : args.category,
          listId: args.listId,
          cap: s.batchSize,
          dueBefore: endOfTodayMs,
        );

        if (nextEntries.isEmpty) {
          if (cycleEntries.isEmpty) {
            cycleEntries.addAll(s.items.map((item) => item.entry));
          }
          nextEntries = cycleEntries.take(s.batchSize).toList();
          replayOffset = nextEntries.length;
          replayingCycle = true;
        }
      }

      final List<SessionItem> nextItems = _buildItems(
        nextEntries,
        s.allEntries,
        s.mode,
        s.direction,
        previousMode: s.items.isEmpty ? null : s.items.last.mode,
      );
      state = AsyncData(
        s.copyWith(
          items: List.unmodifiable(nextItems),
          currentIndex: 0,
          flipped: false,
          cycleEntries: List.unmodifiable(cycleEntries),
          replayOffset: replayOffset,
          replayingCycle: replayingCycle,
        ),
      );
    } catch (error, stackTrace) {
      state = AsyncError<PracticeSessionState>(error, stackTrace);
    }
  }

  // ── Private helpers ─────────────────────────────────────────────────────────

  /// Wraps [entries] in [SessionItem]s for [mode].
  ///
  /// Choice options are computed for choice and mixed sessions.  In a mixed
  /// session every item also gets a randomly planned concrete mode.
  List<SessionItem> _buildItems(
    List<VocabEntry> entries,
    List<VocabEntry> allEntries,
    String mode,
    String direction, {
    String? previousMode,
  }) {
    final bool needsOptions =
        mode == kPracticeModeChoice || mode == kPracticeModeMixed;
    final List<SessionItem> items = entries
        .map(
          (e) => SessionItem(
            entry: e,
            choiceOptions: needsOptions
                ? _pickChoiceOptions(e, allEntries)
                : const [],
          ),
        )
        .toList();
    if (mode != kPracticeModeMixed) return items;
    return MixedModePlanner().plan(
      items,
      direction,
      previousMode: previousMode,
    );
  }

  /// Applies an SRS update and updates the items list.
  ///
  /// [advance] = true increments [currentIndex] immediately (flashcard).
  /// [advance] = false leaves the index on the current item so the UI can
  /// show feedback before the user calls [next].
  Future<void> _recordAnswer(
    SessionAnswer answer, {
    required bool srsCorrect,
    required bool advance,
  }) async {
    final s = state.asData?.value;
    if (s == null || s.isComplete) return;

    final SessionItem item = s.currentItem!;
    final settingsSvc = await ref.read(settingsServiceProvider.future);
    final SrsService srs = _buildSrsService(settingsSvc);
    final VocabRepository repo = ref.read(vocabRepositoryProvider);
    final List<VocabEntry> savedEntries = await repo.findByWord(
      item.entry.language,
      item.entry.headwordText,
    );
    final VocabEntry currentEntry = savedEntries.firstWhere(
      (VocabEntry entry) => entry.id == item.entry.id,
      orElse: () => item.entry,
    );

    final SrsUpdate update = srsCorrect
        ? srs.applyCorrect(currentEntry)
        : srs.applyWrong(currentEntry);
    await repo.updateSrs(currentEntry.id, update);

    final bool mastered = update.masteredAtMs != null;
    final updatedItems = List<SessionItem>.from(s.items);
    updatedItems[s.currentIndex] = item.withAnswer(
      answer,
      mastered: mastered,
      entry: currentEntry,
    );
    final List<VocabEntry> cycleEntries = List<VocabEntry>.of(s.cycleEntries);
    if (!cycleEntries.any((entry) => entry.id == currentEntry.id)) {
      cycleEntries.add(currentEntry);
    }

    state = AsyncData(
      s.copyWith(
        items: List.unmodifiable(updatedItems),
        currentIndex: advance ? s.currentIndex + 1 : s.currentIndex,
        flipped: false,
        cycleEntries: List.unmodifiable(cycleEntries),
      ),
    );
  }

  /// Builds an [SrsService] whose clock respects the debug clock offset.
  SrsService _buildSrsService(SettingsService settingsSvc) {
    final int debugDays = kDebugMode
        ? settingsSvc.getDebugClockOffsetDays()
        : 0;
    return SrsService(
      clock: () => DateTime.now().add(Duration(days: debugDays)),
    );
  }

  /// Returns 1 correct + 3 distractor [VocabEntry] objects in a shuffled list.
  ///
  /// Uses the entry's id as a random seed for determinism within a session.
  /// Returns an empty list when fewer than 4 total entries are available.
  static List<VocabEntry> _pickChoiceOptions(
    VocabEntry entry,
    List<VocabEntry> allEntries,
  ) {
    final pool = allEntries.where((e) => e.id != entry.id).toList();
    if (pool.length < 3) return const [];

    // Shuffle the distractor pool deterministically so the same entry always
    // yields the same wrong options during a session.
    pool.shuffle(Random(entry.id));
    final options = [entry, ...pool.take(3)]..shuffle(Random(entry.id + 1));
    return List.unmodifiable(options);
  }
}

// ---------------------------------------------------------------------------
// Provider
// ---------------------------------------------------------------------------

/// Provider for [PracticeSessionNotifier].
///
/// Scope this provider per screen push by wrapping [PracticeScreen] in a
/// [ProviderScope] that overrides [practiceSessionArgsProvider]:
/// ```dart
/// ProviderScope(
///   overrides: [practiceSessionArgsProvider.overrideWithValue(args)],
///   child: const PracticeScreen(),
/// )
/// ```
final practiceSessionProvider =
    AsyncNotifierProvider<PracticeSessionNotifier, PracticeSessionState>(
      PracticeSessionNotifier.new,
    );
