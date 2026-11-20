/// Tests for [SqliteLemmaRelationRepository] against the fixture pack_en.db.
///
/// Verifies that:
///   - v3 packs return expected synonym/antonym rows.
///   - Packs without the table return empty lists (graceful degradation).
///
/// Architecture position: test layer.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:lexi_loom/data/models/lemma_relation.dart';
import 'package:lexi_loom/data/repositories/sqlite_lemma_relation_repository.dart';

import 'fixtures/db_builder.dart';

void main() {
  group('SqliteLemmaRelationRepository (v3 pack_en fixture)', () {
    late Database db;
    late SqliteLemmaRelationRepository repo;

    setUp(() {
      db = DbBuilder.buildFromFixture('pack_en');
      repo = SqliteLemmaRelationRepository(db);
    });

    tearDown(() => db.close());

    test(
      'relationsFor run (id=38) returns sprint (syn) and walk (ant)',
      () async {
        final List<LemmaRelation> relations = await repo.relationsFor(
          38,
        ); // run
        expect(relations, isNotEmpty);
        final syns = relations.where((r) => r.relation == 'syn').toList();
        final ants = relations.where((r) => r.relation == 'ant').toList();
        expect(syns.map((r) => r.relatedText), contains('sprint'));
        expect(ants.map((r) => r.relatedText), contains('walk'));
      },
    );

    test('relationsFor lemma with no relations returns empty', () async {
      // Lemma id 999 does not exist in the fixture.
      final List<LemmaRelation> relations = await repo.relationsFor(999);
      expect(relations, isEmpty);
    });

    test('relationsFor think (id=44) returns consider (syn)', () async {
      final List<LemmaRelation> relations = await repo.relationsFor(44);
      expect(relations, isNotEmpty);
      final syns = relations.where((r) => r.relation == 'syn').toList();
      expect(syns.map((r) => r.relatedText), contains('consider'));
    });

    test('all returned rows have matching lemmaId', () async {
      final List<LemmaRelation> relations = await repo.relationsFor(38);
      for (final r in relations) {
        expect(
          r.lemmaId,
          equals(38),
          reason: 'Every row must belong to the queried lemmaId',
        );
      }
    });
  });

  group('SqliteLemmaRelationRepository (graceful degradation — no table)', () {
    late Database db;
    late SqliteLemmaRelationRepository repo;

    setUp(() {
      // Build an in-memory DB with no lemma_relation table (simulates v2 pack).
      db = sqlite3.openInMemory();
      db.execute('''
        CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT);
        INSERT INTO meta VALUES('schema_version','2');
        CREATE TABLE lemma(id INTEGER PRIMARY KEY, text TEXT NOT NULL,
          text_sort TEXT NOT NULL, text_unaccented TEXT NOT NULL,
          reading TEXT, romaji TEXT, ipa TEXT, pos TEXT, gender TEXT,
          article TEXT, freq_rank INTEGER, is_core INTEGER NOT NULL DEFAULT 0);
      ''');
      repo = SqliteLemmaRelationRepository(db);
    });

    tearDown(() => db.close());

    test(
      'relationsFor returns empty when lemma_relation table is absent',
      () async {
        final List<LemmaRelation> relations = await repo.relationsFor(1);
        expect(relations, isEmpty);
      },
    );
  });
}
