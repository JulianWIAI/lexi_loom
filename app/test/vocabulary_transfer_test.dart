/// Unit tests for versioned vocabulary JSON export and safe import.
///
/// Architecture position: test layer.
library;

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/data/models/vocabulary_export_deck.dart';
import 'package:lexi_loom/data/repositories/drift_vocab_repository.dart';
import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/services/vocabulary_transfer_service.dart';

/// Creates a complete generated vocabulary row for export.
VocabEntry _entry(
  int id,
  String language,
  String text,
  String translation, {
  String? reading,
  String? romanization,
}) => VocabEntry(
  id: id,
  language: language,
  headwordText: text,
  englishGloss: translation,
  reading: reading,
  romanization: romanization,
  addedAt: DateTime(2026, 1, id),
  box: 0,
  streak: 0,
);

void main() {
  test(
    'exports non-Latin entries and script metadata as readable JSON',
    () async {
      const service = VocabularyTransferService();
      final String json = await service.encode(
        entries: [
          _entry(1, 'ja', '猫', 'cat', reading: 'ねこ', romanization: 'neko'),
          _entry(2, 'zh', '你好', 'hello', romanization: 'nǐ hǎo'),
          _entry(3, 'ko', '안녕하세요', 'hello', romanization: 'annyeonghaseyo'),
          _entry(4, 'vi', 'xin chào', 'hello', romanization: 'xin chao'),
          _entry(5, 'ru', 'привет', 'hello', romanization: 'privet'),
        ],
        deck: const VocabularyExportDeck(name: 'Partner deck', language: null),
        exportedAt: DateTime.utc(2026, 11, 25),
      );

      final Map<String, Object?> payload =
          jsonDecode(json) as Map<String, Object?>;
      expect(payload['format'], 'lexiloom-vocabulary');
      expect(payload['schemaVersion'], 1);
      final List<Object?> entries = payload['entries']! as List<Object?>;
      expect(entries, hasLength(5));
      expect((entries[0] as Map<String, Object?>)['reading'], 'ねこ');
      expect((entries[4] as Map<String, Object?>)['romanization'], 'privet');
      expect(json, contains('\n  "entries"'));
    },
  );

  test(
    'imports valid entries, skips duplicates and preserves missing packs',
    () async {
      final UserDatabase database = UserDatabase.forTesting(
        NativeDatabase.memory(),
      );
      addTearDown(database.close);
      final DriftVocabRepository repository = DriftVocabRepository(database);
      await repository.add(
        language: 'de',
        headwordText: 'Hund',
        englishGloss: 'dog',
      );
      const service = VocabularyTransferService();
      final content = service.parse('''
      {
        "format": "lexiloom-vocabulary",
        "schemaVersion": 1,
        "exportedAt": "2026-11-25T00:00:00Z",
        "entries": [
          {"language":"de","text":"Hund","translation":"dog"},
          {"language":"ja","text":"猫","reading":"ねこ","romanization":"neko","translation":"cat"},
          {"language":"ja","text":"猫","reading":"ねこ","romanization":"neko","translation":"cat"},
          {"language":"xx","text":"hello","translation":"greeting"}
        ]
      }
      ''');

      final summary = await service.import(
        content,
        repository,
        installedLanguages: const {'de', 'en'},
      );

      expect(summary.imported, 2);
      expect(summary.duplicates, 2);
      expect(summary.missingPackEntries, 2);
      final List<VocabEntry> imported = await repository.watchAll().first;
      final VocabEntry cat = imported.singleWhere(
        (entry) => entry.language == 'ja',
      );
      expect(cat.reading, 'ねこ');
      expect(cat.romanization, 'neko');
    },
  );

  test('rejects malformed roots and counts malformed individual entries', () {
    const service = VocabularyTransferService();
    expect(() => service.parse('{not json'), throwsA(isA<FormatException>()));
    expect(
      () => service.parse(
        '{"format":"lexiloom-vocabulary","schemaVersion":2,"exportedAt":"2026-11-25T00:00:00Z","entries":[]}',
      ),
      throwsA(isA<FormatException>()),
    );
    final content = service.parse('''
      {
        "format": "lexiloom-vocabulary",
        "schemaVersion": 1,
        "exportedAt": "2026-11-25T00:00:00Z",
        "entries": [
          {"language":"de","text":"Haus","translation":"house"},
          {"language":"de","text":42,"translation":"number"},
          "bad"
        ]
      }
      ''');
    expect(content.entries, hasLength(1));
    expect(content.invalidEntries, 2);
  });

  test('rejects oversized vocabulary documents before decoding', () {
    const service = VocabularyTransferService();
    final String oversized = 'x' * (kMaxVocabularyImportBytes + 1);
    expect(() => service.parse(oversized), throwsA(isA<FormatException>()));
  });
}
