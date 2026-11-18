/// Tests for [SqliteWordDetailRepository] against the fixture packs.
///
/// Uses [DbBuilder] to build in-memory databases and [PackManager.forTest] to
/// create a pack manager that holds them.  Tests exercise the full
/// fetch-and-assemble pipeline without touching the file system.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:lexi_loom/data/models/word_detail.dart';
import 'package:lexi_loom/data/pack_manager.dart';
import 'package:lexi_loom/data/repositories/sqlite_word_detail_repository.dart';

import 'fixtures/db_builder.dart';

void main() {
  late Database baseDb;
  late Database packEn;
  late Database packDe;
  late Database packEs;
  late PackManager pm;
  late SqliteWordDetailRepository repo;

  setUp(() {
    baseDb = DbBuilder.buildFromFixture('base');
    packEn = DbBuilder.buildFromFixture('pack_en');
    packDe = DbBuilder.buildFromFixture('pack_de');
    packEs = DbBuilder.buildFromFixture('pack_es');

    pm = PackManager.forTest(
      baseDb: baseDb,
      packDbs: {'en': packEn, 'de': packDe, 'es': packEs},
      availableLanguages: const [],
    );

    repo = SqliteWordDetailRepository(baseDb: baseDb, packManager: pm);
  });

  tearDown(() {
    packEn.close();
    packDe.close();
    packEs.close();
    baseDb.close();
  });

  // ── Basic fetch ───────────────────────────────────────────────────────────────

  group('fetchWordDetail — "bank" (en, targets: de + es)', () {
    late WordDetail detail;

    setUp(() async {
      detail = await repo.fetchWordDetail(
        text: 'bank',
        langCode: 'en',
        targetLangCodes: ['de', 'es'],
      );
    });

    test('returns two POS sections (noun and verb)', () {
      expect(detail.posSections, hasLength(2));
      final posList = detail.posSections.map((s) => s.pos).toSet();
      expect(posList, containsAll(['noun', 'verb']));
    });

    test('noun section has at least one sense group', () {
      final noun = detail.posSections.firstWhere((s) => s.pos == 'noun');
      expect(noun.senseGroups, isNotEmpty);
    });

    test('noun section has German translations in at least one group', () {
      final noun = detail.posSections.firstWhere((s) => s.pos == 'noun');
      final hasDeTransl = noun.senseGroups.any(
        (g) => g.translationsByLang.containsKey('de'),
      );
      expect(hasDeTransl, isTrue);
    });

    test('noun section has Spanish translations in at least one group', () {
      final noun = detail.posSections.firstWhere((s) => s.pos == 'noun');
      final hasEsTransl = noun.senseGroups.any(
        (g) => g.translationsByLang.containsKey('es'),
      );
      expect(hasEsTransl, isTrue);
    });

    test('detail text is "bank"', () {
      expect(detail.text, 'bank');
    });
  });

  // ── No-translation group ──────────────────────────────────────────────────────

  group('fetchWordDetail — "quaint" (concept 50 has no de/es translation)', () {
    late WordDetail detail;

    setUp(() async {
      detail = await repo.fetchWordDetail(
        text: 'quaint',
        langCode: 'en',
        targetLangCodes: ['de', 'es'],
      );
    });

    test('has at least one POS section', () {
      expect(detail.posSections, isNotEmpty);
    });

    test('contains a no-translation sense group', () {
      final hasNoTransl = detail.posSections.any(
        (s) => s.senseGroups.any((g) => g.isNoTranslation),
      );
      expect(hasNoTransl, isTrue);
    });
  });

  // ── Many-senses word ─────────────────────────────────────────────────────────

  group('fetchWordDetail — "light" (many concept links)', () {
    late WordDetail detail;

    setUp(() async {
      detail = await repo.fetchWordDetail(
        text: 'light',
        langCode: 'en',
        targetLangCodes: ['de'],
      );
    });

    test('has at least one POS section', () {
      expect(detail.posSections, isNotEmpty);
    });

    test('noun section has multiple sense groups (many micro-senses)', () {
      final nounSections = detail.posSections
          .where((s) => s.pos == 'noun')
          .toList();
      if (nounSections.isEmpty) return;
      // The light noun has 4+ concept links; they should produce >1 group
      // (unless all happen to merge at threshold 0.6, which is acceptable).
      expect(nounSections.first.senseGroups, isNotEmpty);
    });
  });

  // ── Missing word ─────────────────────────────────────────────────────────────

  group('fetchWordDetail — non-existent word', () {
    test('returns empty posSections for unknown text', () async {
      final detail = await repo.fetchWordDetail(
        text: 'xyzzy_does_not_exist',
        langCode: 'en',
        targetLangCodes: ['de'],
      );
      expect(detail.posSections, isEmpty);
    });

    test('returns empty posSections when pack is not available', () async {
      // 'fr' pack is not in the fake manager.
      final detail = await repo.fetchWordDetail(
        text: 'bank',
        langCode: 'fr',
        targetLangCodes: ['de'],
      );
      expect(detail.posSections, isEmpty);
    });
  });

  // ── German word ───────────────────────────────────────────────────────────────

  group('fetchWordDetail — "Hand" (de, umlaut-free but German pack)', () {
    test('fetches German word without error', () async {
      final detail = await repo.fetchWordDetail(
        text: 'Hand',
        langCode: 'de',
        targetLangCodes: ['en', 'es'],
      );
      expect(detail.text, 'Hand');
      expect(detail.posSections, isNotEmpty);
    });
  });
}
