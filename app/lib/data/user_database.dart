/// Drift (SQLite ORM) database for user-generated data: favorites and history.
///
/// Intentionally separate from the read-only pack databases so user data
/// survives pack upgrades and schema changes.  Tables use `lemmaText + lang`
/// as the durable key; `lemmaId` is stored as a fast-lookup cache but may
/// become stale if a pack is rebuilt — the app falls back to the text key.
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

/// User-starred words.
///
/// [lemmaText] + [lang] is the stable key that survives pack rebuilds.
/// [lemmaId] is optional — only valid while the same pack version is loaded.
class Favorites extends Table {
  /// Auto-generated row ID.
  IntColumn get id => integer().autoIncrement()();

  /// Headword text (display form), e.g. "bank".
  TextColumn get lemmaText => text()();

  /// Language code, e.g. "en".
  TextColumn get lang => text()();

  /// Optional lemma ID in the current pack.  May be null or stale.
  IntColumn get lemmaId => integer().nullable()();

  /// When this favorite was added.
  DateTimeColumn get addedAt =>
      dateTime().withDefault(currentDateAndTime)();

  /// Only one favorite per headword per language.
  @override
  List<Set<Column>> get uniqueKeys => [
    {lemmaText, lang},
  ];
}

/// Recently viewed words (capped at 200, deduplicated per headword+language).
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
  DateTimeColumn get viewedAt =>
      dateTime().withDefault(currentDateAndTime)();
}

// ---------------------------------------------------------------------------
// Database class
// ---------------------------------------------------------------------------

/// User database for favorites and history.
///
/// Open with the default constructor in production; use [UserDatabase.forTesting]
/// to inject a custom executor (in-memory SQLite) in unit tests.
@DriftDatabase(tables: [Favorites, History])
class UserDatabase extends _$UserDatabase {
  /// Opens the user database from the app documents directory.
  UserDatabase() : super(_openConnection());

  /// Opens the database with a caller-supplied [executor] (for testing).
  UserDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 1;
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
