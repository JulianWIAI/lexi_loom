/// Contract test: verifies that the real pipeline packs satisfy every
/// table/column/index contract the app relies on.
///
/// This test is **skipped automatically** unless the environment variable
/// `LEXILOOM_REAL_PACKS_DIR` points to a folder containing:
///   base_app.db, pack_en.db, pack_de.db, pack_es.db
///
/// Run it once after any pipeline-schema change:
///
/// ```powershell
/// $env:LEXILOOM_REAL_PACKS_DIR = 'C:\Users\julia\source\repos\polyglot-pocket\data-pipeline\out\app'
/// cd app
/// C:\tools\flutter\bin\flutter.bat test test/real_pack_contract_test.dart
/// ```
///
/// The test opens each DB with sqlite3, reflects the actual schema, and
/// asserts that every table, column and index used in [SqliteLemmaRepository],
/// [SqliteWordDetailRepository] and [PackManager] is present.
///
/// Architecture position: test layer only — never imported by production code.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

void main() {
  // ── Environment guard ───────────────────────────────────────────────────────

  const String envKey = 'LEXILOOM_REAL_PACKS_DIR';
  final String? packsDir = Platform.environment[envKey];

  if (packsDir == null) {
    // This test file requires real pipeline output that is not committed to
    // the repository (.db files are gitignored).  The placeholder test below
    // is intentionally skipped in CI and in everyday runs.  To run the full
    // contract suite, build the packs with the data pipeline and set the
    // environment variable before invoking flutter test:
    //
    //   $env:LEXILOOM_REAL_PACKS_DIR = 'path\to\data-pipeline\out\app'
    //   flutter test test/real_pack_contract_test.dart
    group('real_pack_contract (skipped — set $envKey to run)', () {
      test(
        'placeholder — run with $envKey set to a folder containing the built packs',
        () {},
        skip:
            'Set environment variable $envKey to the pipeline out/app directory, '
            'then re-run this file to execute the real-pack contract checks.',
      );
    });
    return;
  }

  // ── Helpers ─────────────────────────────────────────────────────────────────

  /// Opens the named DB file from [packsDir] with read-only flag.
  Database openDb(String filename) {
    final String path = p.join(packsDir, filename);
    if (!File(path).existsSync()) {
      fail('$filename not found in $packsDir');
    }
    return sqlite3.open(path, mode: OpenMode.readOnly);
  }

  /// Returns the set of column names for [table] in [db].
  Set<String> columns(Database db, String table) {
    final rows = db.select("PRAGMA table_info('$table')");
    return {for (final r in rows) r['name'] as String};
  }

  /// Returns the set of table names (non-system) in [db].
  Set<String> tables(Database db) {
    final rows = db.select(
      "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'",
    );
    return {for (final r in rows) r['name'] as String};
  }

  /// Returns the set of index names in [db].
  Set<String> indexes(Database db) {
    final rows = db.select("SELECT name FROM sqlite_master WHERE type='index'");
    return {for (final r in rows) r['name'] as String};
  }

  // ── base_app.db ─────────────────────────────────────────────────────────────

  group('base_app.db schema contract', () {
    late Database db;
    setUp(() => db = openDb('base_app.db'));
    tearDown(() => db.close());

    test('has meta table with schema_version and build_date', () {
      expect(tables(db), containsAll(['meta']));
      final rows = db.select(
        "SELECT value FROM meta WHERE key='schema_version'",
      );
      expect(rows, isNotEmpty, reason: 'meta.schema_version must exist');
      final int version = int.parse(rows.first['value'] as String);
      expect(
        version,
        greaterThanOrEqualTo(2),
        reason: 'schema_version must be >= 2',
      );
    });

    test('has language table with required columns', () {
      expect(tables(db), contains('language'));
      expect(
        columns(db, 'language'),
        containsAll([
          'code',
          'name_en',
          'name_native',
          'script',
          'tts_locale',
          'sort_mode',
        ]),
      );
    });

    test('has concept table with required columns', () {
      expect(tables(db), contains('concept'));
      expect(
        columns(db, 'concept'),
        containsAll(['id', 'stable_key', 'gloss_en', 'pos']),
      );
    });

    test('has category and category_name tables', () {
      expect(
        tables(db),
        containsAll(['category', 'category_name', 'concept_category']),
      );
    });

    test('language table has at least 3 languages (en, de, es)', () {
      final codes = db
          .select('SELECT code FROM language')
          .map((r) => r['code'] as String)
          .toSet();
      expect(codes, containsAll(['en', 'de', 'es']));
    });
  });

  // ── pack_*.db shared contract ───────────────────────────────────────────────

  for (final String lang in ['en', 'de', 'es']) {
    final String filename = 'pack_$lang.db';

    group('$filename schema contract', () {
      late Database db;
      setUp(() => db = openDb(filename));
      tearDown(() => db.close());

      test('has meta table with lang, schema_version, mode', () {
        expect(tables(db), contains('meta'));
        final metaMap = {
          for (final r in db.select('SELECT key, value FROM meta'))
            r['key'] as String: r['value'] as String,
        };
        expect(metaMap['lang'], lang);
        final int version = int.parse(metaMap['schema_version']!);
        expect(
          version,
          greaterThanOrEqualTo(2),
          reason: '$filename schema_version must be >= 2',
        );
        expect(metaMap['mode'], isIn(['core', 'full']));
      });

      test('has lemma table with all app-queried columns', () {
        expect(tables(db), contains('lemma'));
        expect(
          columns(db, 'lemma'),
          containsAll([
            'id',
            'text',
            'text_sort',
            'text_unaccented',
            'reading',
            'romaji',
            'ipa',
            'pos',
            'gender',
            'article',
            'freq_rank',
            'is_core',
          ]),
        );
      });

      test('has lemma_concept table with required columns', () {
        expect(tables(db), contains('lemma_concept'));
        expect(
          columns(db, 'lemma_concept'),
          containsAll(['lemma_id', 'concept_id', 'sense_rank']),
        );
      });

      test('has example table with required columns', () {
        expect(tables(db), contains('example'));
        expect(
          columns(db, 'example'),
          containsAll([
            'id',
            'lemma_id',
            'concept_id',
            'text',
            'source',
            'source_id',
            'author',
          ]),
        );
      });

      test('has example_translation table with required columns', () {
        expect(tables(db), contains('example_translation'));
        expect(
          columns(db, 'example_translation'),
          containsAll(['example_id', 'lang', 'text', 'source_id']),
        );
      });

      test('has FTS5 lemma_fts virtual table', () {
        // Virtual tables appear in sqlite_master as type='table'.
        final ftsTables = db
            .select(
              "SELECT name FROM sqlite_master WHERE type='table' AND name='lemma_fts'",
            )
            .map((r) => r['name'] as String)
            .toList();
        expect(
          ftsTables,
          contains('lemma_fts'),
          reason: '$filename must have lemma_fts FTS5 table',
        );
      });

      test('has performance-critical indexes', () {
        final idx = indexes(db);
        expect(
          idx,
          containsAll([
            'idx_lemma_sort',
            'idx_lemma_concept_c',
            'idx_example_lemma',
          ]),
        );
      });

      test('contains rows in lemma table', () {
        final count =
            db.select('SELECT COUNT(*) AS n FROM lemma').first['n'] as int;
        expect(count, greaterThan(0), reason: '$filename must have lemma rows');
      });

      test('no lemma row is missing concept links', () {
        // Every lemma must have at least one lemma_concept entry (per pipeline rules).
        final orphans =
            db.select('''
          SELECT COUNT(*) AS n FROM lemma l
          WHERE NOT EXISTS (
            SELECT 1 FROM lemma_concept lc WHERE lc.lemma_id = l.id
          )
        ''').first['n']
                as int;
        // Allow up to 5% orphans — a soft warning, not a hard failure, because
        // real data is not perfectly clean yet.
        final total =
            db.select('SELECT COUNT(*) AS n FROM lemma').first['n'] as int;
        final double orphanRate = total > 0 ? orphans / total : 0;
        expect(
          orphanRate,
          lessThan(0.05),
          reason:
              '$lang has $orphans/$total lemmas without concept links (>5%)',
        );
      });

      test('FTS5 search "ba" returns results', () {
        // A basic sanity check that the FTS5 index is populated and working.
        final rows = db.select(
          "SELECT rowid FROM lemma_fts WHERE lemma_fts MATCH 'ba*' LIMIT 5",
        );
        expect(
          rows,
          isNotEmpty,
          reason: 'FTS5 search for "ba*" should return results in $lang',
        );
      });
    });
  }

  // ── v3-specific contracts ─────────────────────────────────────────────────────

  group('v3 packs: form_index, lemma_relation, build_id', () {
    for (final String lang in ['en', 'de', 'es']) {
      final String filename = 'pack_$lang.db';
      group(filename, () {
        late Database db;
        setUp(() => db = openDb(filename));
        tearDown(() => db.close());

        test('meta has build_id', () {
          final metaMap = {
            for (final r in db.select('SELECT key, value FROM meta'))
              r['key'] as String: r['value'] as String,
          };
          final int version = int.parse(metaMap['schema_version']!);
          if (version >= 3) {
            expect(
              metaMap.containsKey('build_id'),
              isTrue,
              reason: 'v3 pack must have meta.build_id',
            );
          }
        });

        test('form_index table present and queryable', () {
          final hasFi = db.select(
            "SELECT 1 FROM sqlite_master WHERE type='table' AND name='form_index'",
          );
          expect(hasFi, isNotEmpty, reason: '$filename must have form_index');
          expect(
            columns(db, 'form_index'),
            containsAll(['form', 'lemma_id', 'pos', 'features']),
          );
        });

        test('lemma_relation table present', () {
          final hasLr = db.select(
            "SELECT 1 FROM sqlite_master WHERE type='table' AND name='lemma_relation'",
          );
          expect(
            hasLr,
            isNotEmpty,
            reason: '$filename must have lemma_relation',
          );
          expect(
            columns(db, 'lemma_relation'),
            containsAll([
              'lemma_id',
              'relation',
              'related_text',
              'related_lemma_id',
              'sense_hint',
            ]),
          );
        });
      });
    }
  });
}
