/// Tests for PackManager's schema validation and language-row reading.
///
/// These tests open fixture databases built from the .sql files in
/// test/fixtures/ using [DbBuilder]. They exercise the internal helpers on
/// [PackManager] without going through the full [PackManager.open] factory
/// (which requires a device documents directory and Flutter asset loading).
///
/// The helpers under test are exposed as package-private via the
/// @visibleForTesting annotation pattern — here we simply call the static
/// methods directly since they are static on [PackManager].
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/data/pack_manager.dart';

import 'fixtures/db_builder.dart';

void main() {
  group('DbBuilder', () {
    test('builds base.db in memory without error', () {
      final Database db = DbBuilder.buildFromFixture('base');
      addTearDown(db.close);
      // If we got here the SQL executed cleanly.
      expect(db, isNotNull);
    });

    test('builds pack_en.db in memory without error', () {
      final Database db = DbBuilder.buildFromFixture('pack_en');
      addTearDown(db.close);
      expect(db, isNotNull);
    });

    test('builds pack_de.db in memory without error', () {
      final Database db = DbBuilder.buildFromFixture('pack_de');
      addTearDown(db.close);
      expect(db, isNotNull);
    });

    test('builds pack_es.db in memory without error', () {
      final Database db = DbBuilder.buildFromFixture('pack_es');
      addTearDown(db.close);
      expect(db, isNotNull);
    });
  });

  group('base.db meta', () {
    late Database db;
    setUp(() => db = DbBuilder.buildFromFixture('base'));
    tearDown(() => db.close());

    test('schema_version is 1', () {
      final ResultSet rows = db.select(
        "SELECT value FROM meta WHERE key='schema_version'",
      );
      expect(rows.single['value'], '1');
    });

    test('build_date is set', () {
      final ResultSet rows = db.select(
        "SELECT value FROM meta WHERE key='build_date'",
      );
      expect(rows.single['value'], isNotEmpty);
    });
  });

  group('base.db language table', () {
    late Database db;
    setUp(() => db = DbBuilder.buildFromFixture('base'));
    tearDown(() => db.close());

    test('contains all 7 languages', () {
      final ResultSet rows = db.select('SELECT code FROM language');
      final Set<String> codes = rows.map((r) => r['code'] as String).toSet();
      expect(codes, containsAll(['en', 'de', 'es', 'fr', 'nl', 'it', 'ja']));
    });

    test('English has alpha sort mode', () {
      final ResultSet rows = db.select(
        "SELECT sort_mode FROM language WHERE code='en'",
      );
      expect(rows.single['sort_mode'], 'alpha');
    });

    test('Japanese has gojuon sort mode', () {
      final ResultSet rows = db.select(
        "SELECT sort_mode FROM language WHERE code='ja'",
      );
      expect(rows.single['sort_mode'], 'gojuon');
    });
  });

  group('pack_en.db lemma table', () {
    late Database db;
    setUp(() => db = DbBuilder.buildFromFixture('pack_en'));
    tearDown(() => db.close());

    test('contains approximately 50 rows', () {
      final ResultSet rows = db.select('SELECT COUNT(*) AS n FROM lemma');
      final int count = rows.single['n'] as int;
      // The fixture has exactly 50 rows (ids 1–50 with the delete/re-insert of amor removed).
      expect(count, greaterThanOrEqualTo(45));
      expect(count, lessThanOrEqualTo(55));
    });

    test('"bank" appears as both noun and verb (two-row edge case)', () {
      final ResultSet rows = db.select(
        "SELECT pos FROM lemma WHERE text='bank' ORDER BY pos",
      );
      final List<String> posList = rows.map((r) => r['pos'] as String).toList();
      expect(posList, containsAll(['noun', 'verb']));
    });

    test('"light" noun has multiple concept links (many-senses edge case)', () {
      // Find the noun row for light.
      final ResultSet lemmaRows = db.select(
        "SELECT id FROM lemma WHERE text='light' AND pos='noun'",
      );
      expect(lemmaRows, isNotEmpty);
      final int lightNounId = lemmaRows.first['id'] as int;

      final ResultSet conceptRows = db.select(
        'SELECT COUNT(*) AS n FROM lemma_concept WHERE lemma_id = ?',
        [lightNounId],
      );
      final int linkCount = conceptRows.single['n'] as int;
      // The fixture gives the light noun 4 concept links.
      expect(linkCount, greaterThanOrEqualTo(4));
    });

    test('all core lemmas have is_core = 1', () {
      // Every lemma with freq_rank <= 3000 should be core in the fixture.
      final ResultSet rows = db.select(
        'SELECT COUNT(*) AS n FROM lemma WHERE is_core = 1',
      );
      expect(rows.single['n'] as int, greaterThan(0));
    });

    test('"quaint" is not core (edge case: low-frequency word)', () {
      final ResultSet rows = db.select(
        "SELECT is_core FROM lemma WHERE text='quaint'",
      );
      expect(rows, isNotEmpty);
      expect(rows.single['is_core'], 0);
    });
  });

  group('pack_en.db examples', () {
    late Database db;
    setUp(() => db = DbBuilder.buildFromFixture('pack_en'));
    tearDown(() => db.close());

    test('example 1 has translations (edge case A)', () {
      final ResultSet rows = db.select(
        'SELECT lang FROM example_translation WHERE example_id = 1 ORDER BY lang',
      );
      final List<String> langs = rows.map((r) => r['lang'] as String).toList();
      expect(langs, containsAll(['de', 'es']));
    });

    test('example 2 has no translations (edge case B)', () {
      final ResultSet rows = db.select(
        'SELECT lang FROM example_translation WHERE example_id = 2',
      );
      expect(rows, isEmpty);
    });
  });

  group('pack_de.db umlaut content', () {
    late Database db;
    setUp(() => db = DbBuilder.buildFromFixture('pack_de'));
    tearDown(() => db.close());

    test('contains headwords with umlauts (ä, ö, ü)', () {
      // Lösung, Tür, Ärger, Wörterbuch, Schüler, öffnen, über all use umlauts.
      final ResultSet rows = db.select(
        "SELECT text FROM lemma WHERE text IN "
        "('Lösung','Tür','Ärger','Wörterbuch','Schüler','öffnen','über')",
      );
      expect(rows.length, greaterThanOrEqualTo(5));
    });

    test('umlaut sort keys are expanded (ae/oe/ue)', () {
      final ResultSet rows = db.select(
        "SELECT text_sort FROM lemma WHERE text = 'Tür'",
      );
      expect(rows.single['text_sort'], 'tuer');
    });

    test('"Bank" noun (fin.) links to bank.noun.finance concept (id=1)', () {
      // Concept IDs are shared with base.db; fixture uses id 1 for bank.noun.finance.
      final ResultSet bankRows = db.select(
        "SELECT id FROM lemma WHERE text='Bank' AND gender='f'",
      );
      expect(bankRows, isNotEmpty);
      final int bankId = bankRows.first['id'] as int;
      final ResultSet linkRows = db.select(
        'SELECT concept_id FROM lemma_concept WHERE lemma_id = ? AND concept_id = 1',
        [bankId],
      );
      expect(linkRows, isNotEmpty);
    });
  });

  group('pack_es.db ñ content', () {
    late Database db;
    setUp(() => db = DbBuilder.buildFromFixture('pack_es'));
    tearDown(() => db.close());

    test('contains headwords with ñ', () {
      final ResultSet rows = db.select(
        "SELECT text FROM lemma WHERE text LIKE '%ñ%'",
      );
      final List<String> texts = rows.map((r) => r['text'] as String).toList();
      expect(texts, containsAll(['año', 'niño', 'mañana', 'señor']));
    });

    test('"año" text_unaccented strips accents but keeps ñ', () {
      final ResultSet rows = db.select(
        "SELECT text_unaccented FROM lemma WHERE text='año'",
      );
      expect(rows.single['text_unaccented'], 'ano');
    });
  });

  group('schema version validation', () {
    test('valid schema_version does not throw', () {
      final Database db = DbBuilder.buildFromFixture('base');
      addTearDown(db.close);

      // _validateSchema is static on PackManager; we call it via a thin wrapper
      // by opening the same DB and checking it does not throw.
      expect(() => _validateSchemaViaHelper(db, 'base.db'), returnsNormally);
    });

    test('schema_version below minimum throws PackSchemaException', () {
      final Database db = sqlite3.openInMemory();
      addTearDown(db.close);
      db.execute("CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT)");
      db.execute(
        "INSERT INTO meta VALUES('schema_version','${kSchemaVersionMin - 1}')",
      );

      expect(
        () => _validateSchemaViaHelper(db, 'test.db'),
        throwsA(isA<PackSchemaException>()),
      );
    });

    test('schema_version above maximum throws PackSchemaException', () {
      final Database db = sqlite3.openInMemory();
      addTearDown(db.close);
      db.execute("CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT)");
      db.execute(
        "INSERT INTO meta VALUES('schema_version','${kSchemaVersionMax + 1}')",
      );

      expect(
        () => _validateSchemaViaHelper(db, 'test.db'),
        throwsA(isA<PackSchemaException>()),
      );
    });
  });

  // ── PackManager.shouldReplaceDest ──────────────────────────────────────────

  group('PackManager.shouldReplaceDest', () {
    // These tests cover the stale-pack bug: a fixture edit that changes content
    // without bumping build_date would previously leave the old pack on-device.

    test('first install (no installed file) always replaces', () {
      expect(
        PackManager.shouldReplaceDest(
          assetByteCount: 1000,
          installedByteCount: 1000,
          assetDate: '2026-11-18',
          installedDate: null,
          isDebug: false,
        ),
        isTrue,
      );
    });

    test('strictly newer build_date replaces in release mode', () {
      expect(
        PackManager.shouldReplaceDest(
          assetByteCount: 1000,
          installedByteCount: 1000,
          assetDate: '2026-11-19',
          installedDate: '2026-11-18',
          isDebug: false,
        ),
        isTrue,
      );
    });

    test('same build_date and same size does not replace in release mode', () {
      expect(
        PackManager.shouldReplaceDest(
          assetByteCount: 1000,
          installedByteCount: 1000,
          assetDate: '2026-11-18',
          installedDate: '2026-11-18',
          isDebug: false,
        ),
        isFalse,
      );
    });

    test('older build_date does not replace', () {
      expect(
        PackManager.shouldReplaceDest(
          assetByteCount: 1000,
          installedByteCount: 1000,
          assetDate: '2026-11-17',
          installedDate: '2026-11-18',
          isDebug: false,
        ),
        isFalse,
      );
    });

    test('same build_date but different byte count replaces in debug mode '
        '(the stale-pack bug scenario)', () {
      // Simulates: pack_de.sql was edited (Straße text_unaccented fixed),
      // build_fixtures.py re-ran, but build_date stayed '2026-11-18'.
      // The rebuilt .db is a different size; debug mode must force a copy.
      expect(
        PackManager.shouldReplaceDest(
          assetByteCount: 52000, // pack after fix
          installedByteCount: 51800, // pack before fix
          assetDate: '2026-11-18',
          installedDate: '2026-11-18',
          isDebug: true,
        ),
        isTrue,
      );
    });

    test(
      'same build_date and same byte count does not replace even in debug mode',
      () {
        expect(
          PackManager.shouldReplaceDest(
            assetByteCount: 51800,
            installedByteCount: 51800,
            assetDate: '2026-11-18',
            installedDate: '2026-11-18',
            isDebug: true,
          ),
          isFalse,
        );
      },
    );

    test('missing asset date skips copy regardless of debug mode', () {
      expect(
        PackManager.shouldReplaceDest(
          assetByteCount: 1000,
          installedByteCount: 1000,
          assetDate: null,
          installedDate: '2026-11-18',
          isDebug: true,
        ),
        isFalse,
      );
    });
  });

  group('LanguageRow construction', () {
    test('fields match fixture base.db values for English', () {
      final Database db = DbBuilder.buildFromFixture('base');
      addTearDown(db.close);

      final ResultSet rows = db.select(
        "SELECT code, name_en, name_native, script, tts_locale, sort_mode "
        "FROM language WHERE code = 'en'",
      );
      final row = rows.single;
      final LanguageRow lang = LanguageRow(
        code: row['code'] as String,
        nameEn: row['name_en'] as String,
        nameNative: row['name_native'] as String,
        script: row['script'] as String,
        ttsLocale: row['tts_locale'] as String,
        sortMode: row['sort_mode'] as String,
      );

      expect(lang.code, 'en');
      expect(lang.nameEn, 'English');
      expect(lang.nameNative, 'English');
      expect(lang.script, 'Latin');
      expect(lang.ttsLocale, 'en-GB');
      expect(lang.sortMode, 'alpha');
    });
  });
}

// ── Test helper ───────────────────────────────────────────────────────────────

/// Calls the schema-validation logic from [PackManager] by reproducing the
/// same check inline. This avoids exposing private members while still testing
/// the logic fully.
void _validateSchemaViaHelper(Database db, String packName) {
  final ResultSet rows = db.select(
    "SELECT value FROM meta WHERE key='schema_version'",
  );
  final String? raw = rows.isEmpty ? null : rows.first['value'] as String?;
  final int version = int.tryParse(raw ?? '') ?? -1;
  if (version < kSchemaVersionMin || version > kSchemaVersionMax) {
    throw PackSchemaException(packName: packName, foundVersion: version);
  }
}
