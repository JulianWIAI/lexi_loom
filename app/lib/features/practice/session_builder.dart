/// Pure Dart helper that selects entries for one practice session.
///
/// [SessionBuilder] receives the full list of vocab entries and applies
/// the Leitner queue rules: due entries first, then new entries, capped at
/// the requested limit.  The clock is injected so the logic is deterministic
/// in tests without sleeping or mocking [DateTime.now].
///
/// Architecture position: features/practice layer.  Consumed by
/// [PracticeSessionNotifier] in the same folder.
library;

import '../../data/user_database.dart';

/// Builds the ordered list of entries for one practice session.
///
/// Entry selection rules (applied after excluding mastered entries):
///   1. **Due**: box > 0, dueAt ≤ end-of-today.  Sorted oldest-due-first.
///   2. **New**: box = 0.  Sorted newest-added-first (most recently saved).
///
/// The combined list is capped at [SessionBuilder.build]'s `cap` argument.
class SessionBuilder {
  /// Creates a [SessionBuilder].
  ///
  /// [clock] defaults to [DateTime.now].  Pass a fixed lambda in tests:
  /// ```dart
  /// final builder = SessionBuilder(clock: () => DateTime(2026, 6, 15));
  /// ```
  const SessionBuilder({DateTime Function()? clock})
    : _clock = clock ?? _defaultClock;

  final DateTime Function() _clock;

  static DateTime _defaultClock() => DateTime.now();

  /// Returns the session entry list from [entries].
  ///
  /// [cap]: maximum number of entries to return (must be ≥ 1).
  List<VocabEntry> build(List<VocabEntry> entries, {required int cap}) {
    final DateTime now = _clock();
    // "End of today" = the last millisecond before tomorrow midnight (local).
    final int endOfTodayMs =
        DateTime(now.year, now.month, now.day + 1).millisecondsSinceEpoch - 1;

    // Mastered entries never appear in a session.
    final nonMastered = entries.where((e) => e.masteredAt == null);

    // Due entries: previously seen, review scheduled on or before today.
    final due =
        nonMastered
            .where((e) => e.dueAt != null && e.dueAt! <= endOfTodayMs)
            .toList()
          ..sort((a, b) => (a.dueAt ?? 0).compareTo(b.dueAt ?? 0));

    // New entries: never reviewed (box = 0).
    final newEntries = nonMastered.where((e) => e.box == 0).toList();

    final result = <VocabEntry>[];
    result.addAll(due.take(cap));
    if (result.length < cap) {
      result.addAll(newEntries.take(cap - result.length));
    }
    return result;
  }
}
