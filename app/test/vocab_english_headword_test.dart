/// Tests verifying that vocab entries store English headword(s) as the
/// stable key and that the [VocabReResolver] back-fills pre-v3 entries.
///
/// Checks:
///   1. add() with a headword string stores it in englishGloss.
///   2. add() with multiple headwords (' / ' joined) stores all of them.
///   3. Fallback to definition when englishGloss is empty keeps the entry.
///   4. Two senses with the same English headword merge (INSERT OR IGNORE).
///   5. VocabReResolver.reResolve() back-fills englishGloss + senseDefinition
///      for entries where senseDefinition IS NULL.
///
/// Architecture position: test layer.
library;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:lexi_loom/data/pack_manager.dart';
import 'package:lexi_loom/data/repositories/drift_vocab_repository.dart';
import 'package:lexi_loom/data/repositories/vocab_re_resolver.dart';
import 'package:lexi_loom/data/user_database.dart';

import 'fixtures/db_builder.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/// Creates a fresh in-memory [UserDatabase] for each test.
UserDatabase _freshDb() => UserDatabase.forTesting(NativeDatabase.memory());

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  // ── 1. add() stores a single headword ─────────────────────────────────────
  group('add() — single English headword', () {
    test('englishGloss is stored verbatim', () async {
      final db = _freshDb();
      final repo = DriftVocabRepository(db);

      await repo.add(
        language: 'de',
        headwordText: 'Hand',
        englishGloss: 'hand',
        senseDefinition: 'body part at end of arm',
      );

      final entries = await repo.findByWord('de', 'Hand');
      expect(entries, hasLength(1));
      expect(entries.first.englishGloss, 'hand');
      expect(entries.first.senseDefinition, 'body part at end of arm');

      await db.close();
    });
  });

  // ── 2. add() with multiple headwords joined ────────────────────────────────
  group('add() — multiple English headwords', () {
    test(
      'slash-joined headwords stored as a single englishGloss string',
      () async {
        final db = _freshDb();
        final repo = DriftVocabRepository(db);

        await repo.add(
          language: 'de',
          headwordText: 'Hand',
          englishGloss: 'hand / arm',
          senseDefinition: 'body part at end of arm',
        );

        final entries = await repo.findByWord('de', 'Hand');
        expect(entries, hasLength(1));
        expect(entries.first.englishGloss, 'hand / arm');

        await db.close();
      },
    );
  });

  // ── 3. Fallback: empty englishGloss still adds the entry ──────────────────
  group('add() — empty englishGloss fallback', () {
    test('entry is created when englishGloss is empty string', () async {
      final db = _freshDb();
      final repo = DriftVocabRepository(db);

      await repo.add(language: 'de', headwordText: 'Haus', englishGloss: '');

      final entries = await repo.findByWord('de', 'Haus');
      expect(entries, hasLength(1));
      expect(entries.first.englishGloss, '');

      await db.close();
    });
  });

  // ── 4. Two senses with same English headword → INSERT OR IGNORE merge ─────
  group('add() — duplicate key merge', () {
    test('second add() with the same (language, headwordText, englishGloss) is a no-op', () async {
      final db = _freshDb();
      final repo = DriftVocabRepository(db);

      await repo.add(
        language: 'de',
        headwordText: 'Bank',
        englishGloss: 'bank',
        senseDefinition: 'financial institution',
      );
      // A different sense that maps to the same English headword.
      await repo.add(
        language: 'de',
        headwordText: 'Bank',
        englishGloss: 'bank',
        senseDefinition: 'river bank',
      );

      // Only one entry should exist because the second was ignored.
      final entries = await repo.findByWord('de', 'Bank');
      expect(entries, hasLength(1));
      // The first entry wins (INSERT OR IGNORE).
      expect(entries.first.senseDefinition, 'financial institution');

      await db.close();
    });

    test('two senses with different English headwords both survive', () async {
      final db = _freshDb();
      final repo = DriftVocabRepository(db);

      await repo.add(
        language: 'de',
        headwordText: 'Bank',
        englishGloss: 'bank',
        senseDefinition: 'financial institution',
      );
      await repo.add(
        language: 'de',
        headwordText: 'Bank',
        englishGloss: 'bench',
        senseDefinition: 'long seat',
      );

      final entries = await repo.findByWord('de', 'Bank');
      expect(entries, hasLength(2));
      expect(entries.map((e) => e.englishGloss).toSet(), {'bank', 'bench'});

      await db.close();
    });
  });

  // ── 5. VocabReResolver back-fills pre-v3 entries ──────────────────────────
  group('VocabReResolver.reResolve()', () {
    late Database baseDb;
    late Database packEn;
    late Database packDe;
    late PackManager pm;

    setUp(() {
      baseDb = DbBuilder.buildFromFixture('base');
      packEn = DbBuilder.buildFromFixture('pack_en');
      packDe = DbBuilder.buildFromFixture('pack_de');
      pm = PackManager.forTest(
        baseDb: baseDb,
        packDbs: {'en': packEn, 'de': packDe},
        availableLanguages: const [],
      );
    });

    tearDown(() {
      packEn.close();
      packDe.close();
      baseDb.close();
    });

    test('resolves a pre-v3 entry: sets englishGloss to headword and senseDefinition to old gloss', () async {
      final db = _freshDb();
      // Simulate a pre-v3 entry: englishGloss = old description, senseDefinition = null.
      // We insert directly via the low-level companion to bypass repo validation.
      await db
          .into(db.vocabEntries)
          .insert(
            VocabEntriesCompanion.insert(
              language: 'de',
              headwordText: 'Hand',
              englishGloss: const Value('body part at end of arm'),
              // senseDefinition defaults to absent (null) — pre-v3 behavior.
            ),
          );

      final resolver = VocabReResolver(db: db, packManager: pm);
      final count = await resolver.reResolve();

      expect(count, 1);

      final entries = await (db.select(db.vocabEntries)).get();
      expect(entries, hasLength(1));
      // englishGloss should now be the English headword from the pack.
      expect(entries.first.englishGloss, 'hand');
      // The old gloss (description) moves to senseDefinition.
      expect(entries.first.senseDefinition, 'body part at end of arm');

      await db.close();
    });

    test('already-resolved entry (senseDefinition set) is skipped', () async {
      final db = _freshDb();
      await db
          .into(db.vocabEntries)
          .insert(
            VocabEntriesCompanion.insert(
              language: 'de',
              headwordText: 'Hand',
              englishGloss: const Value('hand'),
              senseDefinition: const Value('body part at end of arm'),
            ),
          );

      final resolver = VocabReResolver(db: db, packManager: pm);
      final count = await resolver.reResolve();

      // No rows to process — already resolved.
      expect(count, 0);

      await db.close();
    });

    test(
      'entry with empty englishGloss is skipped (migrated favorites)',
      () async {
        final db = _freshDb();
        await db
            .into(db.vocabEntries)
            .insert(
              VocabEntriesCompanion.insert(
                language: 'de',
                headwordText: 'Hand',
                // englishGloss defaults to '' — migrated favorite.
              ),
            );

        final resolver = VocabReResolver(db: db, packManager: pm);
        final count = await resolver.reResolve();

        // englishGloss = '' → skipped, nothing updated.
        expect(count, 0);

        await db.close();
      },
    );

    test('entry with missing pack falls back: senseDefinition is set to old gloss', () async {
      final db = _freshDb();
      // Insert entry for a language whose pack is not in the stub PackManager.
      await db
          .into(db.vocabEntries)
          .insert(
            VocabEntriesCompanion.insert(
              language: 'fr', // French pack not in pm.
              headwordText: 'maison',
              englishGloss: const Value('house (building)'),
            ),
          );

      final resolver = VocabReResolver(db: db, packManager: pm);
      final count = await resolver.reResolve();

      expect(count, 1);

      final entries = await (db.select(db.vocabEntries)).get();
      // englishGloss stays unchanged (best available without a pack).
      expect(entries.first.englishGloss, 'house (building)');
      // senseDefinition is set so the row is not reprocessed.
      expect(entries.first.senseDefinition, 'house (building)');

      await db.close();
    });
  });
}
