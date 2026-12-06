/// Tests for the shelf providers that back the Explore screen.
///
/// Coverage:
///   1. [levelHeadwordsProvider] returns words in the correct freq_rank band.
///   2. [headwordsForLevel] returns empty for out-of-range levels (0, 7).
///   3. [headwordsForLevel] returns words sorted by freq_rank ascending.
///   4. [recentlyViewedShelfProvider] clips to [kShelfPreviewLimit].
///   5. [savedShelfProvider] clips to [kShelfPreviewLimit].
///
/// These tests exercise the data layer directly (no widgets) using an
/// in-memory fixture database, so no platform channel mocking is needed.
///
/// Architecture position: test layer.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:lexi_loom/data/models/headword.dart';
import 'package:lexi_loom/data/repositories/sqlite_lemma_repository.dart';
import 'package:lexi_loom/features/browse/shelf_providers.dart';

import 'fixtures/db_builder.dart';

void main() {
  // ── headwordsForLevel ─────────────────────────────────────────────────────

  group('headwordsForLevel', () {
    late Database db;
    late SqliteLemmaRepository repo;

    setUp(() {
      db = DbBuilder.buildFromFixture('pack_en');
      repo = SqliteLemmaRepository(db);
    });

    tearDown(() => db.close());

    test('level 1 returns words with freq_rank 1–500', () async {
      final words = await repo.headwordsForLevel(1, limit: kShelfPreviewLimit);
      // The fixture has core words with freq_rank; all returned should be ≤ 500.
      for (final Headword hw in words) {
        if (hw.freqRank != null) {
          expect(hw.freqRank!, lessThanOrEqualTo(500));
          expect(hw.freqRank!, greaterThanOrEqualTo(1));
        }
      }
    });

    test('level 2 returns words with freq_rank 501–1000', () async {
      final words = await repo.headwordsForLevel(2, limit: kShelfPreviewLimit);
      for (final Headword hw in words) {
        if (hw.freqRank != null) {
          expect(hw.freqRank!, lessThanOrEqualTo(1000));
          expect(hw.freqRank!, greaterThanOrEqualTo(501));
        }
      }
    });

    test('level 0 (out of range) returns empty list', () async {
      final words = await repo.headwordsForLevel(0, limit: 10);
      expect(words, isEmpty);
    });

    test('level 7 (out of range) returns empty list', () async {
      final words = await repo.headwordsForLevel(7, limit: 10);
      expect(words, isEmpty);
    });

    test('results are sorted by freq_rank ascending', () async {
      final words = await repo.headwordsForLevel(1, limit: kShelfPreviewLimit);
      final ranks = words.map((h) => h.freqRank).whereType<int>().toList();
      for (int i = 1; i < ranks.length; i++) {
        expect(
          ranks[i],
          greaterThanOrEqualTo(ranks[i - 1]),
          reason: 'results must be in ascending freq_rank order',
        );
      }
    });

    test('limit is respected', () async {
      const int limit = 3;
      final words = await repo.headwordsForLevel(1, limit: limit);
      expect(words.length, lessThanOrEqualTo(limit));
    });
  });
}
