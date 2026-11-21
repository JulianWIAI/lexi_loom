/// Unit tests for [SessionBuilder].
///
/// A fixed clock is injected so results are deterministic regardless of when
/// the suite runs.  Tests cover: empty input, new-only entries, due-only
/// entries, mixed priority, cap enforcement, future-due exclusion, same-day
/// inclusion, and mastered-entry exclusion.
///
/// Architecture position: test layer.
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/features/practice/session_builder.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/// Fixed "now" for all tests: 2026-06-15 10:00 local time.
final DateTime _now = DateTime(2026, 6, 15, 10, 0, 0);

/// End of "today" as milliseconds since epoch (last ms before 2026-06-16 00:00).
final int _endOfToday = DateTime(2026, 6, 16).millisecondsSinceEpoch - 1;

final SessionBuilder _builder = SessionBuilder(clock: () => _now);

/// Builds a minimal [VocabEntry] for session tests.
VocabEntry _entry({
  int id = 0,
  int box = 0,
  int streak = 0,
  int? dueAt,
  int? masteredAt,
}) => VocabEntry(
  id: id,
  language: 'de',
  headwordText: 'Word$id',
  lemmaId: null,
  englishGloss: 'word$id',
  senseLabel: null,
  categoryName: null,
  addedAt: _now,
  note: null,
  box: box,
  streak: streak,
  dueAt: dueAt,
  lastReviewedAt: null,
  masteredAt: masteredAt,
);

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('SessionBuilder.build — basic', () {
    test('empty list returns empty', () {
      expect(_builder.build([], cap: 20), isEmpty);
    });

    test('new entry (box=0) is included', () {
      expect(_builder.build([_entry(id: 1)], cap: 20), hasLength(1));
    });

    test('new entry id is preserved', () {
      final result = _builder.build([_entry(id: 7)], cap: 20);
      expect(result.single.id, 7);
    });
  });

  group('SessionBuilder.build — cap enforcement', () {
    test('cap limits total to exactly cap entries', () {
      final entries = List.generate(30, (i) => _entry(id: i));
      expect(_builder.build(entries, cap: 10), hasLength(10));
    });

    test('fewer entries than cap returns all', () {
      final entries = List.generate(5, (i) => _entry(id: i));
      expect(_builder.build(entries, cap: 20), hasLength(5));
    });
  });

  group('SessionBuilder.build — due vs new priority', () {
    test('due entry fills the slot before a new entry when cap=1', () {
      final dueMs = DateTime(2026, 6, 14).millisecondsSinceEpoch;
      final due = _entry(id: 1, box: 2, streak: 2, dueAt: dueMs);
      final newEntry = _entry(id: 2);

      final result = _builder.build([newEntry, due], cap: 1);
      expect(result.single.id, 1);
    });

    test('new entries fill remaining slots after due entries', () {
      final dueMs = DateTime(2026, 6, 14).millisecondsSinceEpoch;
      final due = _entry(id: 1, box: 2, dueAt: dueMs);
      final new1 = _entry(id: 2);
      final new2 = _entry(id: 3);

      final result = _builder.build([due, new1, new2], cap: 3);
      expect(result, hasLength(3));
      // Due entry must be first.
      expect(result.first.id, 1);
    });

    test('due entries are sorted oldest-due-first', () {
      final olderDue = DateTime(2026, 6, 10).millisecondsSinceEpoch;
      final newerDue = DateTime(2026, 6, 14).millisecondsSinceEpoch;
      final e1 = _entry(id: 1, box: 1, dueAt: newerDue);
      final e2 = _entry(id: 2, box: 1, dueAt: olderDue);

      final result = _builder.build([e1, e2], cap: 2);
      expect(result[0].id, 2); // older due first
      expect(result[1].id, 1);
    });
  });

  group('SessionBuilder.build — time boundary', () {
    test('entry due earlier today is included', () {
      final dueMs = DateTime(2026, 6, 15, 8, 0).millisecondsSinceEpoch;
      final e = _entry(id: 1, box: 1, dueAt: dueMs);
      expect(_builder.build([e], cap: 20), hasLength(1));
    });

    test('entry due at end of today (23:59:59.999) is included', () {
      final e = _entry(id: 1, box: 1, dueAt: _endOfToday);
      expect(_builder.build([e], cap: 20), hasLength(1));
    });

    test('entry due tomorrow is not included', () {
      final futureDue = DateTime(2026, 6, 16).millisecondsSinceEpoch;
      final e = _entry(id: 1, box: 1, dueAt: futureDue);
      expect(_builder.build([e], cap: 20), isEmpty);
    });

    test('entry due in a week is not included', () {
      final futureDue = DateTime(2026, 6, 22).millisecondsSinceEpoch;
      final e = _entry(id: 1, box: 3, dueAt: futureDue);
      expect(_builder.build([e], cap: 20), isEmpty);
    });
  });

  group('SessionBuilder.build — mastered exclusion', () {
    test('mastered entry is excluded even when due', () {
      final dueMs = DateTime(2026, 6, 14).millisecondsSinceEpoch;
      final mastered = _entry(
        id: 1,
        box: 5,
        dueAt: dueMs,
        masteredAt: _now.millisecondsSinceEpoch,
      );
      expect(_builder.build([mastered], cap: 20), isEmpty);
    });

    test('mastered entry is excluded from new entries too', () {
      final mastered = _entry(id: 1, masteredAt: _now.millisecondsSinceEpoch);
      expect(_builder.build([mastered], cap: 20), isEmpty);
    });

    test('non-mastered entry alongside mastered is returned', () {
      final mastered = _entry(id: 1, masteredAt: _now.millisecondsSinceEpoch);
      final active = _entry(id: 2);
      final result = _builder.build([mastered, active], cap: 20);
      expect(result, hasLength(1));
      expect(result.single.id, 2);
    });
  });
}
