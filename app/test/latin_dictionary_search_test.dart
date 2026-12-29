/// Tests Latin romanization search against a small schema-v3 SQLite pack.
///
/// The fixture exercises Pinyin, Hangul romanization, Vietnamese accentless
/// text, and Russian transliteration through the same FTS query path.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:lexi_loom/data/repositories/sqlite_lemma_repository.dart';

/// Runs romanized dictionary-search tests against an in-memory FTS5 pack.
void main() {
  late Database database;
  late SqliteLemmaRepository repository;

  setUp(() {
    database = sqlite3.openInMemory();

    // This minimal lemma schema mirrors the columns selected by the repository.
    database.execute('''
      CREATE TABLE lemma(
        id INTEGER PRIMARY KEY,
        text TEXT NOT NULL,
        text_sort TEXT NOT NULL,
        text_unaccented TEXT NOT NULL,
        reading TEXT,
        romaji TEXT,
        pos TEXT,
        freq_rank INTEGER,
        is_core INTEGER NOT NULL
      )
    ''');
    // External-content FTS indexes native text, normalized text, readings, and
    // Latin romanization so both native and Latin prefixes can match.
    database.execute('''
      CREATE VIRTUAL TABLE lemma_fts USING fts5(
        text, text_unaccented, reading, romaji,
        content='lemma', content_rowid='id', prefix='2 3 4'
      )
    ''');
    database.execute(
      "INSERT INTO lemma VALUES(1, '你好', '你好', '你好', NULL, 'nǐ hǎo', 'noun', 1, 1)",
    );
    database.execute(
      "INSERT INTO lemma VALUES(2, '안녕하세요', '안녕하세요', '안녕하세요', NULL, 'annyeonghaseyo', 'noun', 2, 1)",
    );
    database.execute(
      "INSERT INTO lemma VALUES(3, 'xin chào', 'xin chao', 'xin chao', NULL, 'xin chào', 'noun', 3, 1)",
    );
    database.execute(
      "INSERT INTO lemma VALUES(4, 'привет', 'привет', 'привет', NULL, 'privet', 'noun', 4, 1)",
    );
    // Rebuild the external-content FTS index after inserting its source rows.
    database.execute("INSERT INTO lemma_fts(lemma_fts) VALUES('rebuild')");
    repository = SqliteLemmaRepository(database);
  });

  tearDown(() => database.close());

  test('matches Latin prefixes for all four new language scripts', () async {
    final Map<String, String> queriesToHeadwords = {
      'ni': '你好',
      'annyeong': '안녕하세요',
      'chao': 'xin chào',
      'privet': 'привет',
    };

    for (final MapEntry<String, String> entry in queriesToHeadwords.entries) {
      final results = await repository.searchHeadwords(
        query: entry.key,
        coreOnly: false,
        limit: 10,
      );
      expect(
        results.map((headword) => headword.text),
        contains(entry.value),
        reason: 'Latin query "${entry.key}" should find "${entry.value}"',
      );
    }
  });

  test('matches native-script queries too', () async {
    final results = await repository.searchHeadwords(
      query: 'привет',
      coreOnly: false,
      limit: 10,
    );
    expect(results.map((headword) => headword.text), contains('привет'));
  });

  test('matches tone-marked Pinyin and Vietnamese queries', () async {
    final pinyinResults = await repository.searchHeadwords(
      query: 'nǐ',
      coreOnly: false,
      limit: 10,
    );
    final vietnameseResults = await repository.searchHeadwords(
      query: 'chào',
      coreOnly: false,
      limit: 10,
    );

    expect(pinyinResults.map((headword) => headword.text), contains('你好'));
    expect(
      vietnameseResults.map((headword) => headword.text),
      contains('xin chào'),
    );
  });
}
