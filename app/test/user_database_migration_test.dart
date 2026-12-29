/// Migration tests for persisted user-database schema upgrades.
///
/// Architecture position: test layer.
library;

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite3;

import 'package:lexi_loom/data/repositories/drift_vocab_list_repository.dart';
import 'package:lexi_loom/data/user_database.dart';

void main() {
  test(
    'schema v10 upgrade preserves vocabulary and adds transfer metadata',
    () async {
      final Directory directory = await Directory.systemTemp.createTemp(
        'lexi-loom-user-db-v11-migration-',
      );
      final File databaseFile = File(p.join(directory.path, 'user.db'));
      UserDatabase? database;
      try {
        database = UserDatabase.forTesting(NativeDatabase(databaseFile));
        await DriftVocabListRepository(database).saveCustomCard(
          listName: 'Shared',
          sourceLanguage: 'en',
          targetLanguage: 'ja',
          sourceWord: 'cat',
          targetWord: '猫',
        );
        await database.close();
        database = null;

        final sqlite3.Database legacy = sqlite3.sqlite3.open(databaseFile.path);
        legacy.execute('ALTER TABLE vocab_entries DROP COLUMN reading');
        legacy.execute('ALTER TABLE vocab_entries DROP COLUMN romanization');
        legacy.execute('ALTER TABLE vocab_entries DROP COLUMN concept_id');
        legacy.execute('PRAGMA user_version = 10');
        legacy.close();

        database = UserDatabase.forTesting(NativeDatabase(databaseFile));
        final VocabEntry entry =
            (await database.select(database.vocabEntries).get()).single;
        expect(entry.headwordText, '猫');
        expect(entry.reading, isNull);
        expect(entry.romanization, isNull);
        expect(entry.conceptId, isNull);
      } finally {
        await database?.close();
        await directory.delete(recursive: true);
      }
    },
  );

  test(
    'schema v9 upgrade adds custom-card columns without losing entries',
    () async {
      final Directory directory = await Directory.systemTemp.createTemp(
        'lexi-loom-user-db-migration-',
      );
      final File databaseFile = File(p.join(directory.path, 'user.db'));
      UserDatabase? database;

      try {
        database = UserDatabase.forTesting(NativeDatabase(databaseFile));
        await DriftVocabListRepository(database).saveCustomCard(
          listName: '→ Español',
          sourceLanguage: 'de',
          targetLanguage: 'es',
          sourceWord: 'die Katze',
          targetWord: 'gato',
        );
        await database.close();
        database = null;

        final sqlite3.Database legacyDatabase = sqlite3.sqlite3.open(
          databaseFile.path,
        );
        legacyDatabase.execute(
          'ALTER TABLE vocab_entries DROP COLUMN word_type',
        );
        legacyDatabase.execute(
          'ALTER TABLE vocab_entries DROP COLUMN example_sentence',
        );
        legacyDatabase.execute('ALTER TABLE vocab_entries DROP COLUMN reading');
        legacyDatabase.execute(
          'ALTER TABLE vocab_entries DROP COLUMN romanization',
        );
        legacyDatabase.execute(
          'ALTER TABLE vocab_entries DROP COLUMN concept_id',
        );
        legacyDatabase.execute('PRAGMA user_version = 9');
        legacyDatabase.close();

        database = UserDatabase.forTesting(NativeDatabase(databaseFile));
        final List<VocabEntry> entries = await database
            .select(database.vocabEntries)
            .get();
        expect(entries, hasLength(1));
        expect(entries.single.headwordText, 'gato');
        expect(entries.single.englishGloss, 'die Katze');
        expect(entries.single.wordType, isNull);
        expect(entries.single.exampleSentence, isNull);

        final List<String> columnNames =
            (await database
                    .customSelect('PRAGMA table_info(vocab_entries)')
                    .get())
                .map((row) => row.read<String>('name'))
                .toList();
        expect(columnNames, containsAll(['word_type', 'example_sentence']));
      } finally {
        await database?.close();
        await directory.delete(recursive: true);
      }
    },
  );
}
