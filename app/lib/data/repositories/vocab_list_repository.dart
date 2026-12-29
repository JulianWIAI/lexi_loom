/// Abstract interface for custom vocabulary list operations.
///
/// A vocab list is a named, optionally color-coded collection of [VocabEntry]
/// rows. Translator pair lists retain both source and target languages so the
/// Learn screen can group them by source. Deleting a list never deletes entries.
///
/// Architecture position: data/repositories layer.
library;

import '../user_database.dart';

// ---------------------------------------------------------------------------
// Export data models
// ---------------------------------------------------------------------------

/// A single entry in a [VocabListExport].
///
/// Contains only plain Dart types so the export is decoupled from Drift and
/// safe to pass to any serialization or share layer.
class VocabListExportEntry {
  /// Creates an export entry.
  const VocabListExportEntry({
    required this.language,
    required this.headwordText,
    required this.englishGloss,
    this.reading,
    this.romanization,
    this.conceptId,
    required this.addedAt,
    this.senseDefinition,
    this.categoryName,
    this.wordType,
    this.exampleSentence,
  });

  /// BCP-47 language code, e.g. 'de'.
  final String language;

  /// Display form of the headword, e.g. 'Hand'.
  final String headwordText;

  /// English headword(s) used as the stable key, e.g. 'hand / arm'.
  final String englishGloss;

  /// Optional source-script reading stored for portable display.
  final String? reading;

  /// Optional Latin reading or romanization.
  final String? romanization;

  /// Optional shared concept identifier from the source pack.
  final int? conceptId;

  /// Long-form sense definition; null for entries that have not been re-resolved.
  final String? senseDefinition;

  /// Category display name; null if uncategorised.
  final String? categoryName;

  /// Optional part of speech or word type entered on a custom card.
  final String? wordType;

  /// Optional example sentence supplied with a custom card.
  final String? exampleSentence;

  /// When this entry was added to the vocabulary (from [VocabEntry.addedAt]).
  final DateTime addedAt;
}

/// A snapshot of one vocabulary list and all its entries.
///
/// Returned by [VocabListRepository.exportList]; suitable for serialization
/// to CSV, JSON, or any future share format without further DB access.
class VocabListExport {
  /// Creates a list export snapshot.
  const VocabListExport({required this.name, required this.entries});

  /// User-visible name of the list.
  final String name;

  /// All entries in the list at the time of the export, ordered by headword.
  final List<VocabListExportEntry> entries;
}

// ---------------------------------------------------------------------------
// Abstract interface
// ---------------------------------------------------------------------------

/// Abstract interface for custom vocabulary list (CRUD + membership) operations.
///
/// Implementations must be injected via Riverpod; widgets must not instantiate
/// them directly.
abstract class VocabListRepository {
  /// Creates a new list with [name] bound to [language], with optional [color].
  ///
  /// [language]: BCP-47 code (e.g. 'de'); use '' to create an unbound list
  /// that skips language-mismatch checks.
  /// [color]: CSS-style hex string, e.g. '#FF5722', or null for the default
  /// tint.  Returns the auto-generated id of the new list.
  Future<int> createList(String name, String language, {String? color});

  /// Saves a translation entry in its source-to-target list.
  ///
  /// Creates or reuses the list identified by [sourceLanguage] and
  /// [targetLanguage]. [entryLanguage] must be one side of that pair, allowing
  /// the Translator's source-side save option to stay in the same list.
  /// Returns IDs and creation flags used to undo only the new save.
  Future<({int listId, int entryId, bool entryCreated, bool membershipCreated})>
  saveTranslation({
    required String listName,
    required String sourceLanguage,
    required String targetLanguage,
    required String entryLanguage,
    required String headwordText,
    required String englishGloss,
  });

  /// Saves a user-created card into its source-to-target language list.
  ///
  /// The target word becomes the vocabulary headword and the known-language
  /// word becomes its gloss. Optional learning metadata is stored with the
  /// entry. Existing matching entries keep their review state.
  Future<({int listId, int entryId, bool entryCreated, bool membershipCreated})>
  saveCustomCard({
    required String listName,
    required String sourceLanguage,
    required String targetLanguage,
    required String sourceWord,
    required String targetWord,
    String? categoryName,
    String? definition,
    String? wordType,
    String? exampleSentence,
  });

  /// Renames list [id] to [name].  No-op if [id] does not exist.
  Future<void> renameList(int id, String name);

  /// Sets or clears the accent [color] for list [id].
  ///
  /// Pass null to remove the color (revert to default tint).
  Future<void> recolorList(int id, String? color);

  /// Deletes list [id] and all its [VocabListEntry] membership rows.
  ///
  /// The underlying [VocabEntry] rows are NOT deleted; only the list and its
  /// membership records are removed.
  Future<void> deleteList(int id);

  /// Adds [entryId] to list [listId].
  ///
  /// No-op (INSERT OR IGNORE) if the membership already exists.
  Future<void> addEntryToList(int listId, int entryId);

  /// Removes [entryId] from list [listId].  No-op if not a member.
  Future<void> removeEntryFromList(int listId, int entryId);

  /// Stream of all lists ordered by [VocabList.createdAt] ascending.
  ///
  /// Re-emits whenever any list row is created, renamed, recolored or deleted.
  Stream<List<VocabList>> watchLists();

  /// Stream of lists whose target or source language equals [language].
  ///
  /// Used by [AddToListSheet] to show only lists that accept words of the same
  /// language as the word being added.
  Stream<List<VocabList>> watchListsForLanguage(String language);

  /// Stream of list IDs that currently contain [entryId].
  ///
  /// Used by the "Add to list" bottom sheet to show which checkboxes are
  /// checked.  Re-emits on membership changes for this entry.
  Stream<List<int>> watchListIdsForEntry(int entryId);

  /// Stream of [VocabEntry] rows in list [listId], newest-added first.
  ///
  /// Re-emits whenever the membership or the entries themselves change.
  Stream<List<VocabEntry>> watchEntriesForList(int listId);

  /// Returns the list name and all its entries as a plain data snapshot.
  ///
  /// Throws [StateError] if [listId] does not exist.  Useful for export and
  /// share features.
  Future<VocabListExport> exportList(int listId);

  /// Creates a vocab list named [name] for [language] containing [words].
  ///
  /// [source] is 'user', 'path' or 'category' — used to group lists in the
  /// Learn tab. If a list with the same [name] and [language] already exists,
  /// reuses its id, updates its source and adds any missing words;
  /// [alreadyExisted] will be true in that case. Each word is inserted into
  /// vocab_entries when absent before being added to the list, preserving
  /// existing vocabulary and spaced-repetition state.
  ///
  /// [definitions] optionally maps a headword to its long-form sense
  /// definition; it is stored on new entries and fills a missing definition on
  /// existing ones.
  Future<({int listId, bool alreadyExisted})> createListFromWords({
    required String name,
    required String language,
    required String source,
    required List<({String headwordText, String englishGloss, int? freqRank})>
    words,
    Map<String, String> definitions = const {},
  });
}
