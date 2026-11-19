/// FTS5 availability spike.
///
/// Verifies that the sqlite3 build bundled by Dart hooks supports FTS5 and
/// reports the compile options. Run with:
///   flutter test test/fts5_spike_test.dart --reporter=expanded
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('sqlite3 version and compile options', () {
    final String ver = sqlite3.version.libVersion;
    final int num = sqlite3.version.versionNumber;
    // ignore: avoid_print
    print('sqlite3 version: $ver ($num)');

    final Database db = sqlite3.openInMemory();
    addTearDown(db.close);

    // PRAGMA compile_options lists every compile-time flag baked into the
    // library. We collect them and print the full list for the spike report.
    final ResultSet rows = db.select('PRAGMA compile_options');
    final List<String> opts =
        rows.map((r) => r['compile_options'] as String).toList()..sort();
    // ignore: avoid_print
    for (final String o in opts) {
      // ignore: avoid_print
      print('  compile_option: $o');
    }

    final bool hasFts5 = opts.any((o) => o.contains('ENABLE_FTS5'));
    // ignore: avoid_print
    print('FTS5 available: $hasFts5');
    expect(hasFts5, isTrue, reason: 'FTS5 must be compiled in');
  });

  test('FTS5 virtual table can be created and queried', () {
    final Database db = sqlite3.openInMemory();
    addTearDown(db.close);

    db.execute('''
      CREATE TABLE doc(id INTEGER PRIMARY KEY, body TEXT);
      INSERT INTO doc VALUES(1,'hello world');
      INSERT INTO doc VALUES(2,'world cup');
      INSERT INTO doc VALUES(3,'foo bar');

      CREATE VIRTUAL TABLE doc_fts USING fts5(
        body,
        content='doc', content_rowid='id',
        prefix='2 3 4'
      );
      INSERT INTO doc_fts(rowid,body) SELECT id,body FROM doc;
    ''');

    // Exact prefix match.
    final ResultSet r1 = db.select(
      "SELECT rowid FROM doc_fts WHERE doc_fts MATCH 'wor*'",
    );
    expect(r1.map((r) => r['rowid']).toSet(), {1, 2});

    // Single-token prefix.
    final ResultSet r2 = db.select(
      "SELECT rowid FROM doc_fts WHERE doc_fts MATCH 'foo*'",
    );
    expect(r2.map((r) => r['rowid']).toSet(), {3});

    // No match returns empty.
    final ResultSet r3 = db.select(
      "SELECT rowid FROM doc_fts WHERE doc_fts MATCH 'xyz*'",
    );
    expect(r3, isEmpty);
  });

  test('FTS5 prefix index works on lemma_fts fixture schema', () {
    final Database db = sqlite3.openInMemory();
    addTearDown(db.close);

    // Minimal replica of the pack schema used in build_fixtures.py.
    db.execute('''
      CREATE TABLE lemma(
        id INTEGER PRIMARY KEY,
        text TEXT NOT NULL,
        text_unaccented TEXT NOT NULL
      );
      INSERT INTO lemma VALUES(1,'bank','bank');
      INSERT INTO lemma VALUES(2,'banker','banker');
      INSERT INTO lemma VALUES(3,'Straße','strasse');
      INSERT INTO lemma VALUES(4,'señor','senor');

      CREATE VIRTUAL TABLE lemma_fts USING fts5(
        text, text_unaccented,
        content='lemma', content_rowid='id',
        prefix='2 3 4'
      );
      INSERT INTO lemma_fts(rowid,text,text_unaccented)
        SELECT id,text,text_unaccented FROM lemma;
    ''');

    // Prefix search on text_unaccented column to cover accent-insensitive lookups.
    final ResultSet rows = db.select(
      "SELECT rowid FROM lemma_fts WHERE text_unaccented MATCH 'ban*'",
    );
    expect(rows.map((r) => r['rowid']).toSet(), {1, 2});

    // Accent-insensitive: searching 'strasse' finds 'Straße'.
    final ResultSet rows2 = db.select(
      "SELECT rowid FROM lemma_fts WHERE text_unaccented MATCH 'strass*'",
    );
    expect(rows2.map((r) => r['rowid']).toSet(), {3});

    // ñ stripped to n in text_unaccented.
    final ResultSet rows3 = db.select(
      "SELECT rowid FROM lemma_fts WHERE text_unaccented MATCH 'senor*'",
    );
    expect(rows3.map((r) => r['rowid']).toSet(), {4});
  });
}
