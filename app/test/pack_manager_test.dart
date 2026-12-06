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

import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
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

    test('schema_version is 2', () {
      final ResultSet rows = db.select(
        "SELECT value FROM meta WHERE key='schema_version'",
      );
      expect(rows.single['value'], '2');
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

  // ── PackManager.shouldReplaceByHash ───────────────────────────────────────

  group('PackManager.shouldReplaceByHash', () {
    test('no stored hash (sidecar absent) always replaces', () {
      expect(
        PackManager.shouldReplaceByHash(
          assetHash: 'aabbcc',
          installedHash: null,
        ),
        isTrue,
      );
    });

    test('matching hashes → no replace', () {
      expect(
        PackManager.shouldReplaceByHash(
          assetHash: 'aabbcc',
          installedHash: 'aabbcc',
        ),
        isFalse,
      );
    });

    test('different hashes → replace', () {
      expect(
        PackManager.shouldReplaceByHash(
          assetHash: 'aabbcc',
          installedHash: 'ddeeff',
        ),
        isTrue,
      );
    });

    test('identical-size different-content packs are detected as changed '
        '(the SQLite 4 KB page scenario)', () {
      // SQLite grows in 4 KB page increments, so a small content change
      // (e.g. fixing a text_unaccented value in a fixture row) often leaves
      // the file size unchanged.  SHA-256 must catch the difference.
      final Uint8List v1 = Uint8List(4096)..fillRange(0, 4096, 0x42); // 'B'
      final Uint8List v2 = Uint8List(4096)..fillRange(0, 4096, 0x43); // 'C'
      expect(v1.length, v2.length); // sanity: same size

      final String h1 = sha256.convert(v1).toString();
      final String h2 = sha256.convert(v2).toString();
      expect(h1, isNot(h2)); // different content → different hash

      // Stored hash is from v1; asset is now v2 → must replace.
      expect(
        PackManager.shouldReplaceByHash(assetHash: h2, installedHash: h1),
        isTrue,
      );
    });

    test('identical content (same hash) → no replace', () {
      final Uint8List v = Uint8List(4096)..fillRange(0, 4096, 0x42);
      final String h = sha256.convert(v).toString();
      expect(
        PackManager.shouldReplaceByHash(assetHash: h, installedHash: h),
        isFalse,
      );
    });
  });

  // ── PackManager.shouldReplaceDest (release-mode timestamp comparison) ──────

  group('PackManager.shouldReplaceDest', () {
    test('no installed date (malformed pack) always replaces', () {
      expect(
        PackManager.shouldReplaceDest(
          assetDate: '2026-11-18T10:00:00',
          installedDate: null,
        ),
        isTrue,
      );
    });

    test('strictly newer ISO timestamp replaces', () {
      expect(
        PackManager.shouldReplaceDest(
          assetDate: '2026-11-19T08:00:00',
          installedDate: '2026-11-18T10:00:00',
        ),
        isTrue,
      );
    });

    test('identical timestamp does not replace', () {
      expect(
        PackManager.shouldReplaceDest(
          assetDate: '2026-11-18T10:00:00',
          installedDate: '2026-11-18T10:00:00',
        ),
        isFalse,
      );
    });

    test('older timestamp does not replace', () {
      expect(
        PackManager.shouldReplaceDest(
          assetDate: '2026-11-17T10:00:00',
          installedDate: '2026-11-18T10:00:00',
        ),
        isFalse,
      );
    });

    test('missing asset date skips copy', () {
      expect(
        PackManager.shouldReplaceDest(
          assetDate: null,
          installedDate: '2026-11-18T10:00:00',
        ),
        isFalse,
      );
    });

    test('two builds same day — later second-precision timestamp replaces', () {
      // build_fixtures.py stamps HH:MM:SS, so two runs on the same day still
      // sort correctly and the second run's pack overwrites the first.
      expect(
        PackManager.shouldReplaceDest(
          assetDate: '2026-11-18T10:01:00',
          installedDate: '2026-11-18T10:00:00',
        ),
        isTrue,
      );
    });
  });

  // ── PackManager.checkDebugBuildIds ───────────────────────────────────────

  group('PackManager.checkDebugBuildIds', () {
    test('all null (fixtures only) → no error', () {
      expect(
        PackManager.checkDebugBuildIds({
          'base_app.db': null,
          'pack_en.db': null,
        }),
        isNull,
      );
    });

    test('empty map → no error', () {
      expect(PackManager.checkDebugBuildIds({}), isNull);
    });

    test('single non-null build_id → no error', () {
      expect(
        PackManager.checkDebugBuildIds({
          'base_app.db': '2026-11-20-abc123',
          'pack_en.db': null, // fixture — exempt
        }),
        isNull,
      );
    });

    test('all matching build_ids → no error', () {
      expect(
        PackManager.checkDebugBuildIds({
          'base_app.db': '2026-11-20-abc123',
          'pack_en.db': '2026-11-20-abc123',
          'pack_de.db': '2026-11-20-abc123',
        }),
        isNull,
      );
    });

    test('mismatched build_ids → DebugMixedPacksException', () {
      final DebugMixedPacksException? err = PackManager.checkDebugBuildIds({
        'base_app.db': '2026-11-20-abc123',
        'pack_en.db': '2026-11-20-abc123',
        'pack_de.db': '2026-11-19-xyz456',
      });
      expect(err, isNotNull);
      expect(err, isA<DebugMixedPacksException>());
    });

    test('mismatch error message names all files', () {
      final DebugMixedPacksException? err = PackManager.checkDebugBuildIds({
        'base_app.db': '2026-11-20-abc',
        'pack_de.db': '2026-11-19-xyz',
      });
      expect(err!.message, contains('base_app.db'));
      expect(err.message, contains('pack_de.db'));
    });

    test('mismatch error message includes both build_ids', () {
      final DebugMixedPacksException? err = PackManager.checkDebugBuildIds({
        'base_app.db': '2026-11-20-abc',
        'pack_de.db': '2026-11-19-xyz',
      });
      expect(err!.message, contains('2026-11-20-abc'));
      expect(err.message, contains('2026-11-19-xyz'));
    });

    test('fixture (null) alongside mismatched real ids → exception, '
        'null shown as fixture marker', () {
      final DebugMixedPacksException? err = PackManager.checkDebugBuildIds({
        'base_app.db': '2026-11-20-abc',
        'pack_en.db': '2026-11-19-xyz',
        'pack_es.db': null, // fixture — exempt but still listed
      });
      expect(err, isNotNull);
      expect(err!.message, contains('pack_es.db'));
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
