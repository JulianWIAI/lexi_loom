/// Spaced-repetition (SRS) state machine for the vocabulary trainer.
///
/// Implements a five-box Leitner system with injected clock so the logic is
/// fully deterministic in tests.  All methods are pure: they read a
/// [VocabEntry]'s current SRS fields and return a [SrsUpdate] describing
/// the new state; the caller (repository) persists the change.
///
/// Box intervals (days): box 1 → 1, box 2 → 2, box 3 → 4, box 4 → 7,
/// box 5 → 14.  Box 0 means "new, never reviewed".
///
/// Mastery rule: five consecutive correct answers (streak ≥ 5) sets
/// [SrsUpdate.masteredAtMs]; the entry is then excluded from the daily
/// queue and can only be reset manually from the Vocabulary tab.
///
/// Architecture position: services layer — consumed by
/// [PracticeSessionNotifier] in features/practice.
library;

import '../core/constants.dart';
import '../data/user_database.dart';

// ---------------------------------------------------------------------------
// SrsUpdate value object
// ---------------------------------------------------------------------------

/// Describes the new SRS state after one review answer.
///
/// Fields that are [null] with [clearField] = false are not changed by the
/// repository; fields that are [null] with [clearField] = true are explicitly
/// set to NULL in the database.
class SrsUpdate {
  /// Creates an SRS update.
  const SrsUpdate({
    required this.box,
    required this.streak,
    required this.dueAtMs,
    required this.lastReviewedAtMs,
    this.masteredAtMs,
    this.clearMasteredAt = false,
  });

  /// New box value (0 = new, 1–5 = Leitner boxes).
  final int box;

  /// New consecutive-correct-answer count.
  final int streak;

  /// Next review time as milliseconds since epoch; null clears the field.
  final int? dueAtMs;

  /// Last-reviewed time as milliseconds since epoch; null clears the field.
  final int? lastReviewedAtMs;

  /// Non-null: sets masteredAt to this timestamp.
  /// Null + [clearMasteredAt] = true: explicitly clears masteredAt.
  /// Null + [clearMasteredAt] = false: masteredAt is not changed.
  final int? masteredAtMs;

  /// When true, masteredAt is set to NULL even though [masteredAtMs] is null.
  final bool clearMasteredAt;
}

// ---------------------------------------------------------------------------
// SrsService
// ---------------------------------------------------------------------------

/// Pure Dart SRS state machine with an injected clock.
///
/// Inject a custom [clock] in tests to control "now" without sleeping.
///
/// Usage:
/// ```dart
/// final srs = SrsService();
/// final update = srs.applyCorrect(entry);
/// await vocabRepo.updateSrs(entry.id, update);
/// ```
class SrsService {
  /// Creates an [SrsService] with the given [clock].
  ///
  /// [clock] defaults to [DateTime.now]; inject a fixed value in tests.
  const SrsService({DateTime Function()? clock})
    : _clock = clock ?? _defaultClock;

  final DateTime Function() _clock;

  static DateTime _defaultClock() => DateTime.now();

  // ── Public API ─────────────────────────────────────────────────────────────

  /// Returns an [SrsUpdate] for a correct answer.
  ///
  /// Box advances by 1 (capped at 5), streak increments by 1.
  /// dueAt is set to now + interval for the new box.
  /// masteredAt is set when streak reaches [kSrsMasteredStreak].
  SrsUpdate applyCorrect(VocabEntry entry) {
    final int newBox = (entry.box + 1).clamp(1, 5);
    final int newStreak = entry.streak + 1;
    final DateTime now = _clock();
    final int intervalDays = kSrsIntervalDays[newBox - 1];
    final int dueAtMs = now
        .add(Duration(days: intervalDays))
        .millisecondsSinceEpoch;
    final bool nowMastered =
        newStreak >= kSrsMasteredStreak && entry.masteredAt == null;

    return SrsUpdate(
      box: newBox,
      streak: newStreak,
      dueAtMs: dueAtMs,
      lastReviewedAtMs: now.millisecondsSinceEpoch,
      masteredAtMs: nowMastered ? now.millisecondsSinceEpoch : null,
      clearMasteredAt: false,
    );
  }

  /// Returns an [SrsUpdate] for a wrong answer.
  ///
  /// Box resets to 1, streak resets to 0, dueAt = midnight tonight
  /// (start of tomorrow).  masteredAt is not touched — a mastered entry
  /// cannot appear in a session so this branch is unreachable for them, but
  /// the data is kept consistent by leaving it unchanged.
  SrsUpdate applyWrong(VocabEntry entry) {
    final DateTime now = _clock();
    // "Tomorrow" = start of the next calendar day in local time.
    final DateTime tomorrow = DateTime(now.year, now.month, now.day + 1);
    return SrsUpdate(
      box: 1,
      streak: 0,
      dueAtMs: tomorrow.millisecondsSinceEpoch,
      lastReviewedAtMs: now.millisecondsSinceEpoch,
      clearMasteredAt: false,
    );
  }

  /// Returns an [SrsUpdate] that resets a mastered entry to "new".
  ///
  /// Clears all SRS fields: box = 0, streak = 0, dueAt = null,
  /// lastReviewedAt = null, masteredAt = null.  The entry re-enters the
  /// daily queue as a new word on the next session.
  SrsUpdate applyReset(VocabEntry entry) {
    return const SrsUpdate(
      box: 0,
      streak: 0,
      dueAtMs: null,
      lastReviewedAtMs: null,
      clearMasteredAt: true,
    );
  }
}
