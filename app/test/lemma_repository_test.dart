/// Tests for [SqliteLemmaRepository] against the fixture pack_en.db.
///
/// All tests use [DbBuilder] to build an in-memory database from
/// test/fixtures/pack_en.sql and exercise the repository methods directly.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:lexi_loom/data/models/form_result.dart';
import 'package:lexi_loom/data/repositories/sqlite_lemma_repository.dart';

import 'fixtures/db_builder.dart';

void main() {
  late Database db;
  late SqliteLemmaRepository repo;

  setUp(() {
    db = DbBuilder.buildFromFixture('pack_en');
    repo = SqliteLemmaRepository(db);
  });

  tearDown(() => db.close());

  // ── listHeadwords ────────────────────────────────────────────────────────────

  group('listHeadwords', () {
    test(
      'first page (coreOnly=true, limit=10) returns at most 10 items',
      () async {
        final headwords = await repo.listHeadwords(coreOnly: true, limit: 10);
        expect(headwords.length, lessThanOrEqualTo(10));
      },
    );

    test('all items on a core-only page have isCore=true', () async {
      final headwords = await repo.listHeadwords(coreOnly: true, limit: 20);
      for (final hw in headwords) {
        expect(hw.isCore, isTrue, reason: '"${hw.text}" should be core');
      }
    });

    test(
      'coreOnly=false returns at least as many items as coreOnly=true',
      () async {
        final coreCount = await repo.headwordCount(coreOnly: true);
        final fullCount = await repo.headwordCount(coreOnly: false);
        // The fixture has at least one non-core lemma ('quaint').
        expect(fullCount, greaterThanOrEqualTo(coreCount));
      },
    );

    test('second page (afterKey set) has no overlap with first page', () async {
      final page1 = await repo.listHeadwords(coreOnly: false, limit: 5);
      if (page1.length < 5) return; // too few headwords to test paging

      final String afterKey = page1.last.textSort;
      final page2 = await repo.listHeadwords(
        coreOnly: false,
        afterKey: afterKey,
        limit: 5,
      );

      final page1Texts = page1.map((h) => h.text).toSet();
      final page2Texts = page2.map((h) => h.text).toSet();
      expect(page1Texts.intersection(page2Texts), isEmpty);
    });

    test('section start includes the first key for each script', () async {
      for (final key in ['c', 'д', '中', 'あ', '한', '𠀀']) {
        db.execute(
          'INSERT INTO lemma(text, text_sort, text_unaccented, pos, freq_rank, is_core) VALUES (?, ?, ?, ?, ?, 1)',
          ['$key-word', '$key-word', '$key-word', 'noun', 1],
        );
        final index = await repo.letterIndex(coreOnly: true);
        final page = await repo.listHeadwords(
          coreOnly: true,
          startKey: index[key],
          limit: 1,
        );
        expect(page.single.textSort, index[key]);
      }
    });

    test('"bank" appears exactly once (dedup of noun+verb rows)', () async {
      final all = await repo.listHeadwords(coreOnly: false, limit: 100);
      final bankEntries = all.where((h) => h.text == 'bank').toList();
      expect(bankEntries, hasLength(1));
    });

    test('"bank" headword has both noun and verb in posList', () async {
      final all = await repo.listHeadwords(coreOnly: false, limit: 100);
      final bank = all.firstWhere((h) => h.text == 'bank');
      expect(bank.posList, containsAll(['noun', 'verb']));
    });

    test('results are in A-Z order (text_sort ascending)', () async {
      final all = await repo.listHeadwords(coreOnly: false, limit: 100);
      for (int i = 1; i < all.length; i++) {
        expect(
          all[i].textSort.compareTo(all[i - 1].textSort),
          greaterThanOrEqualTo(0),
          reason: '"${all[i].text}" should come after "${all[i - 1].text}"',
        );
      }
    });
  });

  // ── headwordCount ─────────────────────────────────────────────────────────────

  group('headwordCount', () {
    test('core count is at least 1', () async {
      final count = await repo.headwordCount(coreOnly: true);
      expect(count, greaterThan(0));
    });

    test('full count >= core count', () async {
      final coreCount = await repo.headwordCount(coreOnly: true);
      final fullCount = await repo.headwordCount(coreOnly: false);
      expect(fullCount, greaterThanOrEqualTo(coreCount));
    });

    test('fixture has approximately 50 headwords (45–55)', () async {
      final count = await repo.headwordCount(coreOnly: false);
      expect(count, greaterThanOrEqualTo(45));
      expect(count, lessThanOrEqualTo(55));
    });
  });

  // ── letterIndex ───────────────────────────────────────────────────────────────

  group('letterIndex', () {
    test('returns a non-empty map', () async {
      final index = await repo.letterIndex(coreOnly: false);
      expect(index, isNotEmpty);
    });

    test('contains letter "b" (fixture has "bank", "book", etc.)', () async {
      final index = await repo.letterIndex(coreOnly: false);
      expect(index.containsKey('b'), isTrue);
    });

    test('each first_key starts with its letter', () async {
      final index = await repo.letterIndex(coreOnly: false);
      for (final entry in index.entries) {
        expect(
          entry.value.startsWith(entry.key),
          isTrue,
          reason: 'Key "${entry.key}" → first_key "${entry.value}" mismatch',
        );
      }
    });

    test('keys are sorted alphabetically', () async {
      final index = await repo.letterIndex(coreOnly: false);
      final keys = index.keys.toList();
      final sorted = List<String>.from(keys)..sort();
      expect(keys, sorted);
    });
  });

  // ── searchHeadwords ───────────────────────────────────────────────────────────

  group('searchHeadwords', () {
    test('"ban" prefix finds "bank"', () async {
      final results = await repo.searchHeadwords(
        query: 'ban',
        coreOnly: false,
        limit: 20,
      );
      final texts = results.map((h) => h.text).toList();
      expect(texts, contains('bank'));
    });

    test('"xyz" prefix returns empty list', () async {
      final results = await repo.searchHeadwords(
        query: 'xyz',
        coreOnly: false,
        limit: 20,
      );
      expect(results, isEmpty);
    });

    test('empty query returns empty list', () async {
      final results = await repo.searchHeadwords(
        query: '',
        coreOnly: false,
        limit: 20,
      );
      expect(results, isEmpty);
    });

    test('"hou" prefix finds "house"', () async {
      final results = await repo.searchHeadwords(
        query: 'hou',
        coreOnly: false,
        limit: 20,
      );
      final texts = results.map((h) => h.text).toList();
      expect(texts, contains('house'));
    });

    test('search result count respects the limit', () async {
      // 'a' prefix potentially matches many words.
      final results = await repo.searchHeadwords(
        query: 'a',
        coreOnly: false,
        limit: 3,
      );
      expect(results.length, lessThanOrEqualTo(3));
    });

    test('"bank" appears once in search results (dedup)', () async {
      final results = await repo.searchHeadwords(
        query: 'bank',
        coreOnly: false,
        limit: 20,
      );
      final bankEntries = results.where((h) => h.text == 'bank').toList();
      expect(bankEntries, hasLength(1));
    });
  });

  // ── searchForms ──────────────────────────────────────────────────────────────

  group('searchForms', () {
    test('empty query returns empty list', () async {
      final List<FormResult> results = await repo.searchForms(
        query: '',
        limit: 10,
      );
      expect(results, isEmpty);
    });

    test('"ran" resolves to lemma "run"', () async {
      final List<FormResult> results = await repo.searchForms(
        query: 'ran',
        limit: 10,
      );
      expect(results, hasLength(1));
      expect(results.first.lemmaText, 'run');
      expect(results.first.pos, 'verb');
      expect(results.first.features, 'past tense');
    });

    test('"went" resolves to lemma "go"', () async {
      final List<FormResult> results = await repo.searchForms(
        query: 'went',
        limit: 10,
      );
      expect(results, hasLength(1));
      expect(results.first.lemmaText, 'go');
    });

    test('"banks" resolves to lemma "bank" (noun, plural)', () async {
      final List<FormResult> results = await repo.searchForms(
        query: 'banks',
        limit: 10,
      );
      expect(results, hasLength(1));
      expect(results.first.lemmaText, 'bank');
      expect(results.first.features, 'plural');
    });

    test('case-insensitive: "RAN" finds same result as "ran"', () async {
      final List<FormResult> upper = await repo.searchForms(
        query: 'RAN',
        limit: 10,
      );
      final List<FormResult> lower = await repo.searchForms(
        query: 'ran',
        limit: 10,
      );
      expect(
        upper.map((r) => r.lemmaText),
        equals(lower.map((r) => r.lemmaText)),
      );
    });

    test('no-match query returns empty list', () async {
      final List<FormResult> results = await repo.searchForms(
        query: 'xyzzy',
        limit: 10,
      );
      expect(results, isEmpty);
    });

    test('limit is respected', () async {
      // Insert a second form for "ran" to test the limit path.
      db.execute(
        "INSERT OR IGNORE INTO form_index VALUES('ran', 38, 'verb', 'archaic past')",
      );
      final List<FormResult> results = await repo.searchForms(
        query: 'ran',
        limit: 1,
      );
      expect(results.length, lessThanOrEqualTo(1));
    });

    test('pack without form_index table returns empty list (graceful fallback)', () async {
      // Build a fresh in-memory pack that has no form_index table.
      final Database noFormDb = sqlite3.openInMemory();
      addTearDown(noFormDb.close);
      noFormDb.execute('CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT)');
      noFormDb.execute(
        'CREATE TABLE lemma(id INTEGER PRIMARY KEY, text TEXT NOT NULL, '
        'text_sort TEXT NOT NULL, text_unaccented TEXT NOT NULL, reading TEXT, '
        'romaji TEXT, ipa TEXT, pos TEXT, gender TEXT, article TEXT, '
        'freq_rank INTEGER, is_core INTEGER NOT NULL DEFAULT 0)',
      );

      final repo2 = SqliteLemmaRepository(noFormDb);
      final List<FormResult> results = await repo2.searchForms(
        query: 'ran',
        limit: 10,
      );
      expect(results, isEmpty);
    });

    test(
      '"were" maps to lemma "be" with features "past tense plural"',
      () async {
        final List<FormResult> results = await repo.searchForms(
          query: 'were',
          limit: 5,
        );
        expect(results, hasLength(1));
        final FormResult r = results.first;
        expect(r.form, equals('were'));
        expect(r.lemmaText, equals('be'));
        expect(r.pos, equals('verb'));
        expect(r.features, equals('past tense plural'));
      },
    );

    test('case-insensitive match: "WERE" == "were"', () async {
      final List<FormResult> upper = await repo.searchForms(
        query: 'WERE',
        limit: 5,
      );
      final List<FormResult> lower = await repo.searchForms(
        query: 'were',
        limit: 5,
      );
      expect(upper.length, equals(lower.length));
      if (upper.isNotEmpty && lower.isNotEmpty) {
        expect(upper.first.lemmaText, equals(lower.first.lemmaText));
      }
    });

    test('unknown form returns empty', () async {
      final List<FormResult> results = await repo.searchForms(
        query: 'xyznotaform',
        limit: 5,
      );
      expect(results, isEmpty);
    });
  });

  // ── searchForms (German pack) ─────────────────────────────────────────────────

  group('searchForms (German pack)', () {
    late Database deDb;
    late SqliteLemmaRepository deRepo;

    setUp(() {
      deDb = DbBuilder.buildFromFixture('pack_de');
      deRepo = SqliteLemmaRepository(deDb);
    });

    tearDown(() => deDb.close());

    test('"ist" maps to "sein" (3rd person singular present)', () async {
      final List<FormResult> results = await deRepo.searchForms(
        query: 'ist',
        limit: 5,
      );
      expect(results, isNotEmpty);
      expect(results.first.lemmaText, equals('sein'));
      expect(results.first.features, contains('3rd person'));
    });

    test('"sind" also maps to "sein"', () async {
      final List<FormResult> results = await deRepo.searchForms(
        query: 'sind',
        limit: 5,
      );
      expect(results, isNotEmpty);
      expect(results.first.lemmaText, equals('sein'));
    });
  });

  // ── searchForms (Spanish pack) ────────────────────────────────────────────────

  group('searchForms (Spanish pack)', () {
    late Database esDb;
    late SqliteLemmaRepository esRepo;

    setUp(() {
      esDb = DbBuilder.buildFromFixture('pack_es');
      esRepo = SqliteLemmaRepository(esDb);
    });

    tearDown(() => esDb.close());

    test('"está" maps to "estar"', () async {
      final List<FormResult> results = await esRepo.searchForms(
        query: 'está',
        limit: 5,
      );
      expect(results, isNotEmpty);
      expect(results.first.lemmaText, equals('estar'));
    });
  });

  // ── randomCoreHeadword ────────────────────────────────────────────────────────

  group('randomCoreHeadword', () {
    test('returns a non-null core headword', () async {
      final hw = await repo.randomCoreHeadword(42);
      expect(hw, isNotNull);
      expect(hw!.isCore, isTrue);
    });

    test('same seed always returns the same word (deterministic)', () async {
      final hw1 = await repo.randomCoreHeadword(100);
      final hw2 = await repo.randomCoreHeadword(100);
      expect(hw1?.text, equals(hw2?.text));
    });

    test('different seeds typically return different words', () async {
      final coreCount = await repo.headwordCount(coreOnly: true);
      if (coreCount < 2) return; // skip if too few words to differ
      final hw1 = await repo.randomCoreHeadword(0);
      final hw2 = await repo.randomCoreHeadword(1);
      // With a fixture of ~40 core words, seeds 0 and 1 produce adjacent
      // words and must differ.
      expect(hw1?.text, isNot(equals(hw2?.text)));
    });

    test(
      'seed wraps around (seed = coreCount returns same as seed = 0)',
      () async {
        final count = await repo.headwordCount(coreOnly: true);
        final hw0 = await repo.randomCoreHeadword(0);
        final hwN = await repo.randomCoreHeadword(count);
        expect(hw0?.text, equals(hwN?.text));
      },
    );

    test('"bank" (multi-POS) can be WOTD and has both noun and verb', () async {
      // Find the offset of "bank" in the sorted core list to use as seed.
      final all = await repo.listHeadwords(coreOnly: true, limit: 100);
      final int bankIdx = all.indexWhere((h) => h.text == 'bank');
      if (bankIdx < 0) return; // bank might not be core in some packs
      final hw = await repo.randomCoreHeadword(bankIdx);
      expect(hw?.text, equals('bank'));
      expect(hw?.posList, containsAll(['noun', 'verb']));
    });
  });

  // ── countCoreInSet ────────────────────────────────────────────────────────────

  group('countCoreInSet', () {
    test('empty list returns 0', () async {
      final count = await repo.countCoreInSet([]);
      expect(count, equals(0));
    });

    test('list of non-core words returns 0', () async {
      // 'quaint' is explicitly non-core in the fixture.
      final count = await repo.countCoreInSet(['quaint']);
      expect(count, equals(0));
    });

    test('list containing core words returns correct count', () async {
      // 'bank', 'book', 'car' are all core in the fixture.
      final count = await repo.countCoreInSet(['bank', 'book', 'car']);
      expect(count, equals(3));
    });

    test('duplicates count once', () async {
      final count = await repo.countCoreInSet(['bank', 'bank', 'book']);
      expect(count, equals(2));
    });

    test('case-insensitive match', () async {
      final count = await repo.countCoreInSet(['Bank', 'BOOK']);
      expect(count, equals(2));
    });

    test('mixed core + non-core returns only core count', () async {
      final count = await repo.countCoreInSet(['bank', 'quaint']);
      expect(count, equals(1));
    });
  });

  // ── freqRank exposed on Headword ──────────────────────────────────────────────

  group('Headword.freqRank', () {
    test('listHeadwords exposes freqRank for core words', () async {
      final headwords = await repo.listHeadwords(coreOnly: true, limit: 20);
      // All fixture core words have freq_rank set; none should be null.
      for (final hw in headwords) {
        expect(
          hw.freqRank,
          isNotNull,
          reason: '"${hw.text}" should have a freqRank',
        );
      }
    });

    test(
      '"come" (rank 22) has the lowest freqRank among C headwords',
      () async {
        final headwords = await repo.listHeadwords(coreOnly: false, limit: 100);
        final cWords = headwords.where((h) => h.text.startsWith('c')).toList();
        if (cWords.isEmpty) return;
        final come = cWords.firstWhere(
          (h) => h.text == 'come',
          orElse: () => cWords.first,
        );
        // 'come' has freq_rank=22 in the fixture — the lowest (most common)
        // among the C headwords.
        final minRank = cWords
            .map((h) => h.freqRank ?? 999999)
            .reduce((a, b) => a < b ? a : b);
        expect(come.freqRank, equals(minRank));
      },
    );
  });

  // ── searchForms (Dutch pack — homograph test) ─────────────────────────────────

  group('searchForms (Dutch pack — homograph test)', () {
    late Database nlDb;
    late SqliteLemmaRepository nlRepo;

    setUp(() {
      nlDb = DbBuilder.buildFromFixture('pack_nl');
      nlRepo = SqliteLemmaRepository(nlDb);
    });

    tearDown(() => nlDb.close());

    test('"kan" form maps to "kunnen" (not "kan" the noun)', () async {
      final List<FormResult> results = await nlRepo.searchForms(
        query: 'kan',
        limit: 5,
      );
      expect(results, isNotEmpty);
      expect(results.first.lemmaText, equals('kunnen'));
    });
  });

  group('romanizationForText (Russian pack)', () {
    late Database russianDatabase;
    late SqliteLemmaRepository russianRepository;

    setUp(() {
      russianDatabase = sqlite3.openInMemory();
      // Create only the lemma columns used by the romanization lookup.
      russianDatabase.execute('''
        CREATE TABLE lemma(
          id INTEGER PRIMARY KEY,
          text TEXT NOT NULL,
          text_unaccented TEXT NOT NULL,
          romaji TEXT,
          pos TEXT,
          freq_rank INTEGER
        )
      ''');
      // Seed one Russian headword with the stored Latin reading.
      russianDatabase.execute('''
        INSERT INTO lemma(text, text_unaccented, romaji, pos, freq_rank)
        VALUES('привет', 'привет', 'privet', 'noun', 1)
      ''');
      russianRepository = SqliteLemmaRepository(
        russianDatabase,
        languageCode: 'ru',
      );
    });

    tearDown(() => russianDatabase.close());

    test('returns an exact Russian romanization', () async {
      expect(await russianRepository.romanizationForText('привет'), 'privet');
    });

    test('ignores Russian case and combining stress marks', () async {
      expect(
        await russianRepository.romanizationForText('ПРИВЕ\u0301Т'),
        'privet',
      );
    });

    test(
      'does not add Russian normalization to another language pack',
      () async {
        final SqliteLemmaRepository otherRepository = SqliteLemmaRepository(
          russianDatabase,
          languageCode: 'uk',
        );
        expect(
          await otherRepository.romanizationForText('ПРИВЕ\u0301Т'),
          isNull,
        );
      },
    );
  });
}
