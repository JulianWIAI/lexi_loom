/// Unit tests for [SrsService].
///
/// A fixed clock is injected for every test so results are deterministic
/// regardless of when the suite runs.
///
/// Architecture position: test layer.
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/services/srs_service.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

final DateTime _now = DateTime(2026, 6, 15, 10, 0, 0);
final SrsService _srs = SrsService(clock: () => _now);

/// Returns a [VocabEntry] with minimal fields set for SRS tests.
VocabEntry _entry({
  int box = 0,
  int streak = 0,
  int? masteredAt,
}) =>
    VocabEntry(
      id: 1,
      language: 'de',
      headwordText: 'Hand',
      lemmaId: null,
      englishGloss: 'hand',
      senseLabel: null,
      categoryName: null,
      addedAt: _now,
      note: null,
      box: box,
      streak: streak,
      dueAt: null,
      lastReviewedAt: null,
      masteredAt: masteredAt,
    );

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('SrsService.applyCorrect', () {
    test('new entry (box 0) advances to box 1 with 1-day interval', () {
      final u = _srs.applyCorrect(_entry(box: 0, streak: 0));

      expect(u.box, 1);
      expect(u.streak, 1);
      // dueAt = now + 1 day
      final DateTime expected = _now.add(const Duration(days: 1));
      expect(u.dueAtMs, expected.millisecondsSinceEpoch);
      expect(u.lastReviewedAtMs, _now.millisecondsSinceEpoch);
      expect(u.masteredAtMs, isNull);
      expect(u.clearMasteredAt, isFalse);
    });

    test('box 1 → 2 with 2-day interval', () {
      final u = _srs.applyCorrect(_entry(box: 1, streak: 1));
      expect(u.box, 2);
      final DateTime expected = _now.add(const Duration(days: 2));
      expect(u.dueAtMs, expected.millisecondsSinceEpoch);
    });

    test('box 2 → 3 with 4-day interval', () {
      final u = _srs.applyCorrect(_entry(box: 2, streak: 2));
      expect(u.box, 3);
      final DateTime expected = _now.add(const Duration(days: 4));
      expect(u.dueAtMs, expected.millisecondsSinceEpoch);
    });

    test('box 3 → 4 with 7-day interval', () {
      final u = _srs.applyCorrect(_entry(box: 3, streak: 3));
      expect(u.box, 4);
      final DateTime expected = _now.add(const Duration(days: 7));
      expect(u.dueAtMs, expected.millisecondsSinceEpoch);
    });

    test('box 4 → 5 with 14-day interval', () {
      final u = _srs.applyCorrect(_entry(box: 4, streak: 4));
      expect(u.box, 5);
      final DateTime expected = _now.add(const Duration(days: 14));
      expect(u.dueAtMs, expected.millisecondsSinceEpoch);
    });

    test('box 5 stays at 5 (capped)', () {
      final u = _srs.applyCorrect(_entry(box: 5, streak: 10));
      expect(u.box, 5);
    });

    test('streak reaches $kSrsMasteredStreak → masteredAt is set', () {
      // streak goes from 4 to 5 on this correct answer.
      final u = _srs.applyCorrect(_entry(box: 4, streak: 4));
      expect(u.streak, 5);
      expect(u.masteredAtMs, _now.millisecondsSinceEpoch);
    });

    test('already mastered → masteredAt is not overwritten', () {
      final int existingMastered = _now
          .subtract(const Duration(days: 3))
          .millisecondsSinceEpoch;
      final u = _srs.applyCorrect(
        _entry(box: 5, streak: 10, masteredAt: existingMastered),
      );
      // masteredAtMs stays null (not set again) and clearMasteredAt is false.
      expect(u.masteredAtMs, isNull);
      expect(u.clearMasteredAt, isFalse);
    });

    test('streak below threshold → masteredAt not set', () {
      final u = _srs.applyCorrect(_entry(box: 2, streak: 3));
      expect(u.masteredAtMs, isNull);
    });
  });

  group('SrsService.applyWrong', () {
    test('resets box to 1 and streak to 0', () {
      final u = _srs.applyWrong(_entry(box: 4, streak: 3));
      expect(u.box, 1);
      expect(u.streak, 0);
    });

    test('dueAt = midnight tonight (start of tomorrow)', () {
      final u = _srs.applyWrong(_entry(box: 2, streak: 2));
      final DateTime tomorrow = DateTime(_now.year, _now.month, _now.day + 1);
      expect(u.dueAtMs, tomorrow.millisecondsSinceEpoch);
    });

    test('lastReviewedAt = now', () {
      final u = _srs.applyWrong(_entry());
      expect(u.lastReviewedAtMs, _now.millisecondsSinceEpoch);
    });

    test('clearMasteredAt is false (wrong answer does not un-master)', () {
      final u = _srs.applyWrong(_entry(box: 1, streak: 0));
      expect(u.clearMasteredAt, isFalse);
    });
  });

  group('SrsService.applyReset', () {
    test('resets all SRS fields to zero / null', () {
      final u = _srs.applyReset(
        _entry(box: 5, streak: 7, masteredAt: _now.millisecondsSinceEpoch),
      );
      expect(u.box, 0);
      expect(u.streak, 0);
      expect(u.dueAtMs, isNull);
      expect(u.lastReviewedAtMs, isNull);
      expect(u.clearMasteredAt, isTrue);
    });

    test('clearMasteredAt is true even when entry was not mastered', () {
      final u = _srs.applyReset(_entry(box: 2, streak: 1));
      expect(u.clearMasteredAt, isTrue);
    });
  });
}
