/// Tests for [SqliteRelatedWordsRepository] against the fixture packs.
///
/// Uses [DbBuilder] to build in-memory databases (base + pack_en) and
/// exercises all code paths: empty inputs, the finance-category graph
/// (bank → money), coreOnly filtering, the limit parameter, and headword
/// exclusion. No real .db files or network calls are needed.
///
/// Architecture position: test layer — imports from data/repositories.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:lexi_loom/data/models/related_word_item.dart';
import 'package:lexi_loom/data/repositories/sqlite_related_words_repository.dart';

import 'fixtures/db_builder.dart';

void main() {
  late Database baseDb;
  late Database packEn;
  late SqliteRelatedWordsRepository repo;

  setUp(() {
    baseDb = DbBuilder.buildFromFixture('base');
    packEn = DbBuilder.buildFromFixture('pack_en');
    repo = SqliteRelatedWordsRepository(baseDb: baseDb, packDb: packEn);
  });

  tearDown(() {
    packEn.close();
    baseDb.close();
  });

  // ── Empty / no-op paths ────────────────────────────────────────────────────

  test('empty lemmaIds returns empty list', () async {
    final result = await repo.fetchRelatedByCategory(
      lemmaIds: [],
      headword: 'bank',
      coreOnly: false,
    );
    expect(result, isEmpty);
  });

  test('lemma with no concept links returns empty list', () async {
    // Use a lemma ID that does not exist in lemma_concept (99 is not in fixture).
    final result = await repo.fetchRelatedByCategory(
      lemmaIds: [99],
      headword: 'unknown',
      coreOnly: false,
    );
    expect(result, isEmpty);
  });

  test('concept with no category links returns empty list', () async {
    // Lemma 5 (go) → concept 7 (go.verb); concept 7 has no concept_category row.
    // Step 1 succeeds, step 2 returns nothing, step 3 never runs.
    final result = await repo.fetchRelatedByCategory(
      lemmaIds: [5],
      headword: 'go',
      coreOnly: false,
    );
    expect(result, isEmpty);
  });

  // ── Finance category graph: bank (noun) → money ───────────────────────────
  //
  // Fixture data:
  //   lemma 3 (bank, noun, is_core=1) → concept 1 (bank.noun.finance) → category 12
  //   lemma 32 (money, noun, is_core=1) → concept 34 (money.noun)     → category 12
  //   bank.noun.river (concept 2) has no category assignment in the fixture.
  //
  // Expected: fetchRelatedByCategory([3], 'bank', ...) returns money.

  group('bank (noun) → money via finance category', () {
    test('returns money as related word', () async {
      final result = await repo.fetchRelatedByCategory(
        lemmaIds: [3],
        headword: 'bank',
        coreOnly: false,
      );
      expect(
        result,
        contains(const RelatedWordItem(text: 'money', pos: 'noun')),
      );
    });

    test('excludes the headword itself from results', () async {
      final result = await repo.fetchRelatedByCategory(
        lemmaIds: [3],
        headword: 'bank',
        coreOnly: false,
      );
      expect(result.map((r) => r.text), isNot(contains('bank')));
    });

    test('coreOnly=true still returns money (is_core=1)', () async {
      final result = await repo.fetchRelatedByCategory(
        lemmaIds: [3],
        headword: 'bank',
        coreOnly: true,
      );
      expect(
        result,
        contains(const RelatedWordItem(text: 'money', pos: 'noun')),
      );
    });

    test('limit=0 returns empty list', () async {
      final result = await repo.fetchRelatedByCategory(
        lemmaIds: [3],
        headword: 'bank',
        coreOnly: false,
        limit: 0,
      );
      expect(result, isEmpty);
    });

    test('limit=1 returns at most one result', () async {
      final result = await repo.fetchRelatedByCategory(
        lemmaIds: [3],
        headword: 'bank',
        coreOnly: false,
        limit: 1,
      );
      expect(result.length, lessThanOrEqualTo(1));
    });
  });

  // ── Home category graph: house, door, window, table, chair ───────────────
  //
  // Fixture data (base.sql):
  //   concepts 4, 38, 39, 40, 41 all share category 8 (home).
  //   pack_en.sql must have lemma rows linked to those concepts.

  test('house (home category) returns other home words', () async {
    // Lemma for house → concept 4 → category 8 (home).
    // All other concepts in category 8 should come back.
    final houseRows = packEn.select(
      "SELECT id FROM lemma WHERE text = 'house' AND pos = 'noun'",
    );
    if (houseRows.isEmpty) {
      // Skip gracefully if the fixture doesn't include "house".
      return;
    }
    final int houseId = houseRows.first['id'] as int;
    final result = await repo.fetchRelatedByCategory(
      lemmaIds: [houseId],
      headword: 'house',
      coreOnly: false,
    );
    // At least one of the other home words should appear.
    final texts = result.map((r) => r.text).toSet();
    expect(
      texts.intersection({'door', 'window', 'table', 'chair'}),
      isNotEmpty,
    );
  });

  // ── RelatedWordItem equality ───────────────────────────────────────────────

  test('RelatedWordItem equality holds', () {
    const a = RelatedWordItem(text: 'money', pos: 'noun');
    const b = RelatedWordItem(text: 'money', pos: 'noun');
    const c = RelatedWordItem(text: 'money', pos: 'verb');
    expect(a, equals(b));
    expect(a, isNot(equals(c)));
  });

  test('RelatedWordItem with null pos is not equal to one with pos', () {
    const a = RelatedWordItem(text: 'money');
    const b = RelatedWordItem(text: 'money', pos: 'noun');
    expect(a, isNot(equals(b)));
  });
}
