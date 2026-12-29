/// Validates, serializes and merges portable Lexi Loom vocabulary JSON.
///
/// Architecture position: services layer — shared by Vocabulary export/import
/// UI and unit tests; repository writes stay behind [VocabRepository].
library;

import 'dart:convert';

import '../data/models/vocabulary_export_deck.dart';
import '../data/models/vocabulary_export_entry.dart';
import '../data/models/vocabulary_export_payload.dart';
import '../data/models/vocabulary_import_summary.dart';
import '../data/models/vocabulary_transfer_content.dart';
import '../data/repositories/vocab_repository.dart';
import '../data/user_database.dart';

/// Maximum accepted vocabulary JSON file size.
const int kMaxVocabularyImportBytes = 5 * 1024 * 1024;

/// Maximum number of entries accepted in one vocabulary document.
const int kMaxVocabularyImportEntries = 10000;

/// Resolves an optional Latin reading while exporting one vocabulary entry.
typedef VocabularyReadingResolver =
    Future<({String? reading, String? romanization})> Function(
      VocabEntry entry,
    );

/// Serializes and safely imports versioned vocabulary documents.
class VocabularyTransferService {
  /// Creates a vocabulary transfer service.
  const VocabularyTransferService();

  /// Builds human-readable JSON for [entries], resolving missing script data.
  Future<String> encode({
    required List<VocabEntry> entries,
    VocabularyExportDeck? deck,
    VocabularyReadingResolver? resolveReading,
    DateTime? exportedAt,
  }) async {
    final List<VocabularyExportEntry> portable = [];
    for (final VocabEntry entry in entries) {
      String? reading = entry.reading;
      String? romanization = entry.romanization;
      if ((reading == null || romanization == null) && resolveReading != null) {
        final resolved = await resolveReading(entry);
        reading ??= resolved.reading;
        romanization ??= resolved.romanization;
      }
      portable.add(
        VocabularyExportEntry(
          language: entry.language,
          text: entry.headwordText,
          reading: reading,
          romanization: romanization,
          translation: entry.englishGloss,
          definition: entry.senseDefinition,
          note: entry.note,
          category: entry.categoryName,
          wordType: entry.wordType,
          exampleSentence: entry.exampleSentence,
          conceptId: entry.conceptId,
        ),
      );
    }
    final VocabularyExportPayload payload = VocabularyExportPayload(
      exportedAt: exportedAt ?? DateTime.now(),
      deck: deck,
      entries: portable,
    );
    return const JsonEncoder.withIndent('  ').convert(payload.toJson());
  }

  /// Parses and validates [jsonText] without writing user data.
  ///
  /// Root/schema/type failures throw [FormatException]. Individual malformed
  /// entries are counted and omitted so one bad card cannot discard the file.
  VocabularyTransferContent parse(String jsonText) {
    if (utf8.encode(jsonText).length > kMaxVocabularyImportBytes) {
      throw const FormatException('Vocabulary file exceeds 5 MB.');
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(jsonText);
    } on FormatException catch (error) {
      throw FormatException('Invalid vocabulary JSON.', error.source);
    }
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Vocabulary document must be an object.');
    }
    if (decoded['format'] != 'lexiloom-vocabulary') {
      throw const FormatException('This is not a Lexi Loom vocabulary file.');
    }
    if (decoded['schemaVersion'] != kVocabularyExportSchemaVersion) {
      throw FormatException(
        'Unsupported vocabulary schema version: ${decoded['schemaVersion']}.',
      );
    }
    final String? exportedAt = decoded['exportedAt'] as String?;
    if (exportedAt == null || DateTime.tryParse(exportedAt) == null) {
      throw const FormatException('exportedAt must be an ISO-8601 timestamp.');
    }
    final Object? rawEntries = decoded['entries'];
    if (rawEntries is! List) {
      throw const FormatException('entries must be an array.');
    }
    if (rawEntries.length > kMaxVocabularyImportEntries) {
      throw const FormatException('Vocabulary file contains too many entries.');
    }

    String? deckName;
    final Object? rawDeck = decoded['deck'];
    if (rawDeck != null) {
      if (rawDeck is! Map<String, Object?>) {
        throw const FormatException('deck must be an object.');
      }
      deckName = _optionalString(rawDeck['name'], 'deck.name', max: 200);
    }

    final List<VocabularyExportEntry> entries = [];
    int invalid = 0;
    for (final Object? raw in rawEntries) {
      if (raw is! Map<String, Object?>) {
        invalid++;
        continue;
      }
      try {
        entries.add(_parseEntry(raw));
      } on FormatException {
        invalid++;
      }
    }
    return VocabularyTransferContent(
      entries: entries,
      invalidEntries: invalid,
      deckName: deckName,
    );
  }

  /// Merges [content] into [repository], skipping durable-key duplicates.
  Future<VocabularyImportSummary> import(
    VocabularyTransferContent content,
    VocabRepository repository, {
    required Set<String> installedLanguages,
  }) async {
    final List<VocabEntry> existing = await repository.watchAll().first;
    final Set<String> keys = {
      for (final VocabEntry entry in existing)
        _durableKey(entry.language, entry.headwordText, entry.englishGloss),
    };
    int imported = 0;
    int duplicates = 0;
    int missingPackEntries = 0;

    for (final VocabularyExportEntry entry in content.entries) {
      final String key = _durableKey(
        entry.language,
        entry.text,
        entry.translation,
      );
      if (!keys.add(key)) {
        duplicates++;
        continue;
      }
      if (!installedLanguages.contains(entry.language)) {
        missingPackEntries++;
      }
      await repository.add(
        language: entry.language,
        headwordText: entry.text,
        englishGloss: entry.translation,
        senseDefinition: entry.definition,
        categoryName: entry.category,
        note: entry.note,
        reading: entry.reading,
        romanization: entry.romanization,
        conceptId: entry.conceptId,
        wordType: entry.wordType,
        exampleSentence: entry.exampleSentence,
      );
      imported++;
    }
    return VocabularyImportSummary(
      imported: imported,
      duplicates: duplicates,
      invalid: content.invalidEntries,
      missingPackEntries: missingPackEntries,
      deckName: content.deckName,
    );
  }

  VocabularyExportEntry _parseEntry(Map<String, Object?> json) {
    final String language = _requiredString(
      json['language'],
      'language',
      max: 16,
    ).toLowerCase();
    if (!RegExp(r'^[a-z]{2,8}(-[a-z0-9]{1,8})*$').hasMatch(language)) {
      throw const FormatException('Invalid language code.');
    }
    final Object? rawConceptId = json['conceptId'];
    if (rawConceptId != null && rawConceptId is! int) {
      throw const FormatException('conceptId must be an integer.');
    }
    return VocabularyExportEntry(
      language: language,
      text: _requiredString(json['text'], 'text', max: 500),
      reading: _optionalString(json['reading'], 'reading', max: 1000),
      romanization: _optionalString(
        json['romanization'],
        'romanization',
        max: 1000,
      ),
      translation: _requiredString(
        json['translation'],
        'translation',
        max: 2000,
      ),
      definition: _optionalString(json['definition'], 'definition', max: 4000),
      note: _optionalString(json['note'], 'note', max: 4000),
      category: _optionalString(json['category'], 'category', max: 200),
      wordType: _optionalString(json['wordType'], 'wordType', max: 100),
      exampleSentence: _optionalString(
        json['exampleSentence'],
        'exampleSentence',
        max: 4000,
      ),
      conceptId: rawConceptId as int?,
    );
  }

  String _requiredString(Object? value, String field, {required int max}) {
    final String? parsed = _optionalString(value, field, max: max);
    if (parsed == null || parsed.isEmpty) {
      throw FormatException('$field must be a non-empty string.');
    }
    return parsed;
  }

  String? _optionalString(Object? value, String field, {required int max}) {
    if (value == null) return null;
    if (value is! String) {
      throw FormatException('$field must be a string.');
    }
    final String trimmed = value.trim();
    if (trimmed.length > max) {
      throw FormatException('$field is too long.');
    }
    return trimmed.isEmpty ? null : trimmed;
  }

  String _durableKey(String language, String text, String translation) =>
      '$language\u0000$text\u0000$translation';
}
