/// Drift (SQLite ORM) database for user-generated data: vocabulary and history.
///
/// Intentionally separate from the read-only pack databases so user data
/// survives pack upgrades and schema changes.  Tables use `headwordText + language`
/// (or `lemmaText + lang` for History) as the durable key; `lemmaId` is stored as
/// a fast-lookup cache but may become stale if a pack is rebuilt.
///
/// Schema version: 11
///   v1 → v2: Favorites table removed, VocabEntries added.  Existing favorite
///   rows are migrated: headword and language are preserved; englishGloss is set
///   to '' since favorites carried no sense information.
///   v2 → v3: sense_definition column added.  englishGloss now stores the
///   English headword(s) (e.g. 'hand / arm') instead of the sense definition;
///   the definition moves to sense_definition.
///   v3 → v4: path_progress table added.  Tracks lesson completion for the
///   structured learning path feature.
///   v4 → v5: path levels changed from 1 000-word bands to 500-word bands.
///   The (level, unitKey) composite key in path_progress_entries no longer
///   maps to the new band boundaries.  Prototype migration: all path progress
///   rows are cleared.  A future version could convert rows if the original
///   band size is stored in meta.
///   v5 → v6: vocab_lists and vocab_list_entries tables added for custom
///   vocabulary list feature.  No data migration needed (new empty tables).
///   v6 → v7: language column added to vocab_lists so each list belongs to one
///   dictionary language.  Migration inspects linked vocab_entries to infer the
///   language for existing lists.  Lists spanning multiple languages are split
///   into one per-language list named `"<name> (<lang>)"`.  Empty lists keep
///   language = '' (unset).
///   v7 → v8: vocab_entries gains learned_at and freq_rank columns so the path
///   lessons can share one "learned word" source with the vocabulary list.
///   vocab_lists gains a source column ('user' | 'path' | 'category') so the
///   Learn tab can group guided (path/category) lists separately from user lists.
///   v8 → v9: vocab_lists gains nullable source_language metadata and the
///   'translation' source value. Translator lists are unique per source/target
///   pair; legacy lists stay ungrouped because their source_language is NULL.
///   v9 → v10: vocab_entries gains nullable word_type and example_sentence
///   fields for user-created vocabulary cards.
///   v10 → v11: vocab_entries gains nullable reading, romanization and
///   concept_id fields so imported words retain script metadata without packs.
///
/// The generated companion file `user_database.g.dart` is produced by running:
///   flutter pub run build_runner build --delete-conflicting-outputs
///
/// Architecture position: data layer.
library;

import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'user_database.g.dart';

// ---------------------------------------------------------------------------
// Table definitions
// ---------------------------------------------------------------------------

/// Vocabulary entries saved by the user.
///
/// The unique constraint on `(language, headwordText, englishGloss)` is the
/// durable key that survives pack rebuilds.  [lemmaId] is stored as an
/// optional fast-lookup cache; treat it as stale when a pack is rebuilt.
///
/// SRS fields ([box], [streak], [dueAt], [lastReviewedAt], [masteredAt]) are
/// reserved for future spaced-repetition features and default to zero / null.
class VocabEntries extends Table {
  /// Auto-generated row ID.
  IntColumn get id => integer().autoIncrement()();

  /// BCP-47 language code, e.g. 'de'.
  TextColumn get language => text()();

  /// Display form of the headword, e.g. 'Hand'.
  TextColumn get headwordText => text()();

  /// Optional lemma ID in the current pack.  May be null or stale.
  IntColumn get lemmaId => integer().nullable()();

  /// English sense label used as a stable key; '' for migrated favorites.
  ///
  /// Stored with [withDefault] so rows inserted without this field still have
  /// a defined value rather than NULL, keeping the unique constraint valid.
  TextColumn get englishGloss => text().withDefault(const Constant(''))();

  /// Human-readable sense label; reserved for future UI use.
  TextColumn get senseLabel => text().nullable()();

  /// Optional part of speech or word type entered on a custom card.
  TextColumn get wordType => text().nullable()();

  /// Long-form sense definition, e.g. "body part at the end of the arm".
  ///
  /// Stores the definition text separately from [englishGloss] so the headword
  /// can serve as a stable unique key while the definition is still displayable.
  /// Null for entries created before schema v3 that have not yet been
  /// re-resolved by [VocabReResolver].
  TextColumn get senseDefinition => text().nullable()();

  /// Category display name, e.g. 'Finance'.  Null = uncategorised.
  TextColumn get categoryName => text().nullable()();

  /// Optional example sentence supplied with a custom card.
  TextColumn get exampleSentence => text().nullable()();

  /// Pack-provided reading preserved for portable vocabulary imports.
  TextColumn get reading => text().nullable()();

  /// Pack-provided Latin reading or romanization preserved for imports.
  TextColumn get romanization => text().nullable()();

  /// Optional stable concept identifier carried by a vocabulary export.
  IntColumn get conceptId => integer().nullable()();

  /// When this entry was added to the vocabulary list.
  DateTimeColumn get addedAt => dateTime().withDefault(currentDateAndTime)();

  /// User note attached to this entry; reserved for future use.
  TextColumn get note => text().nullable()();

  /// SRS box (0 = new).  Higher values = less frequent review.
  IntColumn get box => integer().withDefault(const Constant(0))();

  /// SRS streak: consecutive correct reviews.
  IntColumn get streak => integer().withDefault(const Constant(0))();

  /// SRS: next review time as milliseconds since epoch.  Null = not scheduled.
  IntColumn get dueAt => integer().nullable()();

  /// SRS: when the entry was last reviewed; ms since epoch.
  IntColumn get lastReviewedAt => integer().nullable()();

  /// SRS: when the entry reached the mastered state; ms since epoch.
  IntColumn get masteredAt => integer().nullable()();

  /// When this entry was first marked as learned; null = not yet learned.
  ///
  /// Added in schema v8.  Written by [DriftVocabRepository.markLearned] on
  /// lesson completion so path progress and vocabulary share one source.
  IntColumn get learnedAt => integer().nullable()();

  /// Frequency rank from the pack when the word was added/learned.
  ///
  /// Added in schema v8.  Null for entries added before v8 (retroactive
  /// backfill is out of scope).  Used to compute learned-count-in-band
  /// progress rings on the path overview screen.
  IntColumn get freqRank => integer().nullable()();

  /// Only one entry per (language, headword, englishGloss) triple.
  @override
  List<Set<Column>> get uniqueKeys => [
    {language, headwordText, englishGloss},
  ];
}

/// Per-lesson completion records for the structured learning path.
///
/// The unique constraint on `(language, level, unitKey, lessonIndex)` lets the
/// app upsert a row on completion without worrying about duplicates.
/// [bestScore] is the number of words answered correctly on the first attempt
/// in the quiz phase (0–[kPathLessonSize]).
class PathProgressEntries extends Table {
  /// Auto-generated row ID.
  IntColumn get id => integer().autoIncrement()();

  /// BCP-47 language code for the pack this progress belongs to.
  TextColumn get language => text()();

  /// 1-based level number (1, 2, 3).
  IntColumn get level => integer()();

  /// Stable unit key (e.g. 'basics', 'body', 'everyday').
  TextColumn get unitKey => text()();

  /// 0-based lesson index within the unit.
  IntColumn get lessonIndex => integer()();

  /// When the lesson was completed; null means started but not finished.
  DateTimeColumn get completedAt => dateTime().nullable()();

  /// Number of words answered correctly on first attempt (0–10).
  IntColumn get bestScore => integer().withDefault(const Constant(0))();

  /// Durable composite key — one row per lesson per language.
  @override
  List<Set<Column>> get uniqueKeys => [
    {language, level, unitKey, lessonIndex},
  ];
}

/// User-created vocabulary lists (named collections of vocab entries).
///
/// Each list is bound to one target [language]. Translator lists also record
/// [sourceLanguage], allowing the Learn tab to group target lists by the
/// language the user started from. [color] is an optional hex color string.
class VocabLists extends Table {
  /// Auto-generated row ID.
  IntColumn get id => integer().autoIncrement()();

  /// User-visible list name, e.g. 'Travel words'.
  TextColumn get name => text()();

  /// Target/headword BCP-47 language code, e.g. 'es' for a de → es list.
  ///
  /// Defaults to '' for lists created before schema v7 or via the unfiltered
  /// create path.  An empty language bypasses the language-mismatch check in
  /// [DriftVocabListRepository.addEntryToList].
  TextColumn get language => text().withDefault(const Constant(''))();

  /// Source/known language for a Translator-created pair list; null otherwise.
  TextColumn get sourceLanguage => text().nullable()();

  /// When the list was created.
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// Optional hex color string for the list chip (e.g. '#FF5722').  Null = default.
  TextColumn get color => text().nullable()();

  /// Where this list came from: 'user', 'path', 'category', or 'translation'.
  ///
  /// Added in schema v8; 'translation' is used from schema v9. Defaults to
  /// 'user' so older rows and manual lists behave unchanged. The Learn tab
  /// separates user, guided, and translation lists using this and [sourceLanguage].
  TextColumn get source => text().withDefault(const Constant('user'))();
}

/// Join table linking [VocabLists] to [VocabEntries].
///
/// A vocab entry may belong to any number of lists.  Deleting a list requires
/// the caller to first delete the corresponding rows from this table (see
/// [DriftVocabListRepository.deleteList]).  Deleting a vocab entry triggers a
/// cascade delete of its rows here via [DriftVocabRepository.removeById].
class VocabListEntries extends Table {
  /// Foreign key into [VocabLists].
  IntColumn get listId => integer()();

  /// Foreign key into [VocabEntries].
  IntColumn get vocabEntryId => integer()();

  /// When this entry was added to the list.
  DateTimeColumn get addedAt => dateTime().withDefault(currentDateAndTime)();

  /// Only one membership record per (list, entry) pair.
  @override
  List<Set<Column>> get uniqueKeys => [
    {listId, vocabEntryId},
  ];
}

/// Recently viewed words (capped at 200, deduplicated per headword+language).
///
/// Deduplication is handled in code via upsert, not via a unique constraint,
/// so History has no [uniqueKeys].
class History extends Table {
  /// Auto-generated row ID.
  IntColumn get id => integer().autoIncrement()();

  /// Headword text.
  TextColumn get lemmaText => text()();

  /// Language code.
  TextColumn get lang => text()();

  /// Optional lemma ID in the current pack.
  IntColumn get lemmaId => integer().nullable()();

  /// When this word was last viewed.
  DateTimeColumn get viewedAt => dateTime().withDefault(currentDateAndTime)();
}

// ---------------------------------------------------------------------------
// Database class
// ---------------------------------------------------------------------------

/// User database for vocabulary entries and history.
///
/// Open with the default constructor in production; use [UserDatabase.forTesting]
/// to inject a custom executor (in-memory SQLite) in unit tests.
@DriftDatabase(
  tables: [
    VocabEntries,
    History,
    PathProgressEntries,
    VocabLists,
    VocabListEntries,
  ],
)
class UserDatabase extends _$UserDatabase {
  /// Opens the user database from the app documents directory.
  UserDatabase() : super(_openConnection());

  /// Opens the database with a caller-supplied [executor] (for testing).
  UserDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 11;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      // Create all tables defined in the @DriftDatabase annotation.
      await m.createAll();
      // Create a partial index on due_at for efficient SRS queue queries.
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_vocab_due_at ON vocab_entries(due_at)',
      );
      // Pair lists must be unique; legacy lists with a NULL source stay unrestricted.
      await customStatement(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_vocab_translation_pair '
        'ON vocab_lists(source_language, language) '
        'WHERE source_language IS NOT NULL',
      );
    },
    onUpgrade: (Migrator m, int from, int to) async {
      if (from < 2) {
        // v1 → v2: replace the old `favorites` table with `vocab_entries`.
        //
        // Create the new table using raw SQL.  We cannot call
        // `m.createTable(vocabEntries)` here because the generated accessor
        // `vocabEntries` does not exist until `build_runner` regenerates
        // `user_database.g.dart`, which only happens after the Dart class is
        // valid.  Using `customStatement` avoids that circular dependency and
        // matches exactly what Drift would generate for this schema.
        await customStatement('''
          CREATE TABLE IF NOT EXISTS vocab_entries (
            id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
            language TEXT NOT NULL,
            headword_text TEXT NOT NULL,
            lemma_id INTEGER,
            english_gloss TEXT NOT NULL DEFAULT '',
            sense_label TEXT,
            category_name TEXT,
            added_at INTEGER NOT NULL DEFAULT (strftime('%s','now') * 1000),
            note TEXT,
            box INTEGER NOT NULL DEFAULT 0,
            streak INTEGER NOT NULL DEFAULT 0,
            due_at INTEGER,
            last_reviewed_at INTEGER,
            mastered_at INTEGER,
            UNIQUE (language, headword_text, english_gloss)
          )
        ''');

        // Migrate existing favorites into vocab_entries.  The old schema had
        // columns: id, lemma_text, lang, lemma_id, added_at.
        // englishGloss defaults to '' (favorites carried no sense info).
        await customStatement('''
          INSERT OR IGNORE INTO vocab_entries
            (language, headword_text, lemma_id, english_gloss, added_at)
          SELECT lang, lemma_text, lemma_id, '', added_at
          FROM favorites
        ''');

        // Create the SRS index on the newly populated table.
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_vocab_due_at ON vocab_entries(due_at)',
        );

        // Drop the old favorites table now that data has been copied.
        await customStatement('DROP TABLE IF EXISTS favorites');
      }
      if (from < 3) {
        // v2 → v3: add nullable sense_definition column.
        // englishGloss now holds headwords ('hand / arm'); the definition text
        // moves here.  NULL means the row predates v3 and needs re-resolution
        // by VocabReResolver on first launch after the upgrade.
        await customStatement(
          'ALTER TABLE vocab_entries ADD COLUMN sense_definition TEXT',
        );
      }
      if (from < 4) {
        // v3 → v4: add path_progress table for the structured learning path.
        // Raw SQL is used (same rationale as the v1→v2 migration above) so the
        // migration compiles without a generated accessor for the new table.
        await customStatement('''
          CREATE TABLE IF NOT EXISTS path_progress_entries (
            id          INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
            language    TEXT    NOT NULL,
            level       INTEGER NOT NULL,
            unit_key    TEXT    NOT NULL,
            lesson_index INTEGER NOT NULL,
            completed_at INTEGER,
            best_score  INTEGER NOT NULL DEFAULT 0,
            UNIQUE (language, level, unit_key, lesson_index)
          )
        ''');
      }
      if (from < 5) {
        // v4 → v5: path level band size changed from 1 000 to 500.
        // The (level, unitKey) composite key in stored rows no longer maps to
        // the new band boundaries, so old progress is incompatible.
        // Prototype migration: clear all path progress rows.
        await customStatement('DELETE FROM path_progress_entries');
      }
      if (from < 6) {
        // v5 → v6: add vocab_lists and vocab_list_entries for custom
        // vocabulary lists.  Raw SQL is used (same rationale as previous
        // migrations) so the generated accessors are not needed at compile time.
        await customStatement('''
          CREATE TABLE IF NOT EXISTS vocab_lists (
            id         INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
            name       TEXT    NOT NULL,
            created_at INTEGER NOT NULL DEFAULT (strftime('%s','now') * 1000),
            color      TEXT
          )
        ''');
        await customStatement('''
          CREATE TABLE IF NOT EXISTS vocab_list_entries (
            list_id        INTEGER NOT NULL,
            vocab_entry_id INTEGER NOT NULL,
            added_at       INTEGER NOT NULL DEFAULT (strftime('%s','now') * 1000),
            UNIQUE (list_id, vocab_entry_id)
          )
        ''');
        // Index to speed up "which lists contain this entry?" lookups.
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_vle_entry '
          'ON vocab_list_entries(vocab_entry_id)',
        );
      }
      if (from < 7) {
        // v6 → v7: add language column to vocab_lists so each list is bound to
        // one dictionary language.  The column defaults to '' for existing rows.
        await customStatement(
          "ALTER TABLE vocab_lists ADD COLUMN language TEXT NOT NULL DEFAULT ''",
        );

        // Infer language from each list's linked vocab entries and either set it
        // directly (single language) or split the list (multiple languages).
        final listRows = await customSelect('SELECT id, name FROM vocab_lists')
            .get();

        for (final row in listRows) {
          final int listId = row.read<int>('id');
          final String listName = row.read<String>('name');

          // Find distinct languages among the linked entries.
          final langRows = await customSelect(
            '''
              SELECT DISTINCT ve.language AS lang
              FROM vocab_list_entries vle
              JOIN vocab_entries ve ON ve.id = vle.vocab_entry_id
              WHERE vle.list_id = ?
            ''',
            variables: [Variable<int>(listId)],
          ).get();

          final langs = langRows.map((r) => r.read<String>('lang')).toList();

          if (langs.isEmpty) {
            // No entries yet — leave language as '' (default already set).
          } else if (langs.length == 1) {
            // Single language — update the row in place.
            await customStatement(
              'UPDATE vocab_lists SET language = ? WHERE id = ?',
              [langs.first, listId],
            );
          } else {
            // Multiple languages — split into one list per language named
            // `"<original name> (<lang>)"`.
            for (final lang in langs) {
              await customStatement(
                "INSERT INTO vocab_lists (name, language) VALUES (?, ?)",
                ['$listName ($lang)', lang],
              );
              final newIdRow = await customSelect(
                'SELECT last_insert_rowid() AS nid',
              ).getSingle();
              final int newListId = newIdRow.read<int>('nid');

              // Copy only the entries of this language into the split list.
              await customStatement(
                '''
                  INSERT OR IGNORE INTO vocab_list_entries (list_id, vocab_entry_id, added_at)
                  SELECT ?, vle.vocab_entry_id, vle.added_at
                  FROM vocab_list_entries vle
                  JOIN vocab_entries ve ON ve.id = vle.vocab_entry_id
                  WHERE vle.list_id = ? AND ve.language = ?
                ''',
                [newListId, listId, lang],
              );
            }

            // Remove the original multi-language list and its memberships.
            await customStatement(
              'DELETE FROM vocab_list_entries WHERE list_id = ?',
              [listId],
            );
            await customStatement('DELETE FROM vocab_lists WHERE id = ?', [
              listId,
            ]);
          }
        }
      }
      if (from < 8) {
        // v7 → v8: add learned_at and freq_rank to vocab_entries and source
        // to vocab_lists.  Raw SQL keeps the migration independent of the
        // generated accessors, matching the pattern used by earlier migrations.
        await customStatement(
          'ALTER TABLE vocab_entries ADD COLUMN learned_at INTEGER',
        );
        await customStatement(
          'ALTER TABLE vocab_entries ADD COLUMN freq_rank INTEGER',
        );
        await customStatement(
          "ALTER TABLE vocab_lists ADD COLUMN source TEXT NOT NULL DEFAULT 'user'",
        );
        // Composite index used by watchLearnedCountInBand for per-level
        // progress rings on the path overview screen.
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_vocab_learned '
          'ON vocab_entries(language, learned_at, freq_rank)',
        );
      }
      if (from < 9) {
        // v8 → v9: distinguish Translator pair lists from legacy/manual lists.
        await customStatement(
          'ALTER TABLE vocab_lists ADD COLUMN source_language TEXT',
        );
        // The partial index permits multiple legacy rows with NULL source_language.
        await customStatement(
          'CREATE UNIQUE INDEX IF NOT EXISTS idx_vocab_translation_pair '
          'ON vocab_lists(source_language, language) '
          'WHERE source_language IS NOT NULL',
        );
      }
      if (from < 10) {
        // v9 → v10: preserve custom-card word type and example sentence fields.
        await customStatement(
          'ALTER TABLE vocab_entries ADD COLUMN word_type TEXT',
        );
        await customStatement(
          'ALTER TABLE vocab_entries ADD COLUMN example_sentence TEXT',
        );
      }
      if (from < 11) {
        // v10 → v11: preserve portable pronunciation and concept metadata when
        // vocabulary is imported without the source language pack installed.
        await customStatement(
          'ALTER TABLE vocab_entries ADD COLUMN reading TEXT',
        );
        await customStatement(
          'ALTER TABLE vocab_entries ADD COLUMN romanization TEXT',
        );
        await customStatement(
          'ALTER TABLE vocab_entries ADD COLUMN concept_id INTEGER',
        );
      }
    },
  );
}

// ---------------------------------------------------------------------------
// Connection helper
// ---------------------------------------------------------------------------

/// Creates a lazy native database in the app documents directory.
///
/// [LazyDatabase] defers opening until the first query so it does not block
/// app startup.  [NativeDatabase.createInBackground] runs all SQLite I/O on
/// a background isolate, keeping the UI thread free.
LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final Directory dir = await getApplicationDocumentsDirectory();
    final File file = File(p.join(dir.path, 'user.db'));
    return NativeDatabase.createInBackground(file);
  });
}
