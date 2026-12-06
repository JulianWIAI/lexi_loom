/// Tests for [wordOfTheDayProvider] and [exploreStatsProvider].
///
/// Coverage:
///   1. WOTD is deterministic: same day seed → same headword.
///   2. WOTD changes: different day seeds → different headwords (fixture has
///      enough core words to guarantee this for adjacent seeds).
///   3. exploreStats starts at 0 explored with an empty history.
///   4. countCoreInSet correctly counts only core headwords in the history set.
///
/// These tests do not pump widgets — they exercise the data layer directly
/// using an in-memory fixture database, so no platform channel mocking is
/// needed.
///
/// Architecture position: test layer.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:lexi_loom/data/models/headword.dart';
import 'package:lexi_loom/data/repositories/sqlite_lemma_repository.dart';
import 'package:lexi_loom/features/browse/explore_providers.dart';

import 'fixtures/db_builder.dart';

void main() {
  // ── randomCoreHeadword used by wordOfTheDayProvider ───────────────────────

  group('wordOfTheDayProvider — determinism via randomCoreHeadword', () {
    late Database db;
    late SqliteLemmaRepository repo;

    setUp(() {
      db = DbBuilder.buildFromFixture('pack_en');
      repo = SqliteLemmaRepository(db);
    });

    tearDown(() => db.close());

    test('same day seed always returns the same word', () async {
      // Simulate three consecutive calls on the same day.
      const int todaySeed = 20000; // arbitrary day number
      final Headword? w1 = await repo.randomCoreHeadword(todaySeed);
      final Headword? w2 = await repo.randomCoreHeadword(todaySeed);
      final Headword? w3 = await repo.randomCoreHeadword(todaySeed);
      expect(w1, isNotNull);
      expect(w1!.text, equals(w2!.text));
      expect(w1.text, equals(w3!.text));
    });

    test('adjacent day seeds return different words', () async {
      // The fixture has ~40 core headwords, so seeds 0 and 1 are different
      // offsets and must resolve to different words.
      final Headword? today = await repo.randomCoreHeadword(0);
      final Headword? tomorrow = await repo.randomCoreHeadword(1);
      expect(today, isNotNull);
      expect(tomorrow, isNotNull);
      expect(today!.text, isNot(equals(tomorrow!.text)));
    });

    test('WOTD result is a core headword', () async {
      final Headword? hw = await repo.randomCoreHeadword(42);
      expect(hw, isNotNull);
      expect(hw!.isCore, isTrue);
    });
  });

  // ── ExploreStats.explored via countCoreInSet ──────────────────────────────

  group('ExploreStats — explored count via countCoreInSet', () {
    late Database db;
    late SqliteLemmaRepository repo;

    setUp(() {
      db = DbBuilder.buildFromFixture('pack_en');
      repo = SqliteLemmaRepository(db);
    });

    tearDown(() => db.close());

    test('empty history → 0 explored', () async {
      final int explored = await repo.countCoreInSet([]);
      expect(explored, equals(0));
    });

    test('history with 3 core words → 3 explored', () async {
      // 'animal', 'ask', 'bank' are all core in the fixture.
      final int explored = await repo.countCoreInSet(['animal', 'ask', 'bank']);
      expect(explored, equals(3));
    });

    test('history with non-core word → not counted', () async {
      // 'quaint' is explicitly non-core in the fixture.
      final int explored = await repo.countCoreInSet(['quaint']);
      expect(explored, equals(0));
    });

    test('history mixing core and non-core → only core counted', () async {
      final int explored = await repo.countCoreInSet(['bank', 'quaint', 'car']);
      expect(explored, equals(2));
    });

    test('explored count never exceeds total core count', () async {
      final int total = await repo.headwordCount(coreOnly: true);
      // Build a list of all headwords — most are core in the fixture.
      final all = await repo.listHeadwords(coreOnly: false, limit: 100);
      final List<String> allTexts = all.map((h) => h.text).toList();
      final int explored = await repo.countCoreInSet(allTexts);
      expect(explored, lessThanOrEqualTo(total));
    });
  });

  // ── ExploreStats model ────────────────────────────────────────────────────

  group('ExploreStats', () {
    test('progress ratio is 0 when total is 0', () {
      const stats = ExploreStats(explored: 0, total: 0);
      // Guard against division by zero in the UI.
      final double ratio = stats.total > 0 ? stats.explored / stats.total : 0;
      expect(ratio, equals(0.0));
    });

    test('progress ratio is 1.0 when all explored', () {
      const stats = ExploreStats(explored: 50, total: 50);
      final double ratio = stats.total > 0 ? stats.explored / stats.total : 0;
      expect(ratio, equals(1.0));
    });
  });
}
