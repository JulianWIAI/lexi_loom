/// In-memory SQLite database builder for unit tests.
///
/// [DbBuilder] reads the hand-written .sql fixture files from the same
/// directory (test/fixtures/) and executes them against an in-memory SQLite
/// database. Tests use it in [setUp] so they never depend on pre-built .db
/// binaries or on the Python build script.
///
/// Usage:
/// ```dart
/// late Database baseDb;
/// late Database packEn;
///
/// setUp(() {
///   baseDb = DbBuilder.buildFromFixture('base');
///   packEn = DbBuilder.buildFromFixture('pack_en');
/// });
///
/// tearDown(() {
///   baseDb.close();
///   packEn.close();
/// });
/// ```
///
/// Architecture position: test helpers — imported only by test files.
library;

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

/// Builds in-memory SQLite databases from the fixture .sql files.
abstract final class DbBuilder {
  /// Opens an in-memory SQLite database and executes the fixture SQL for [name].
  ///
  /// [name] is the base filename without extension, e.g. `'base'`, `'pack_en'`.
  /// The corresponding file must exist at `test/fixtures/<name>.sql` relative
  /// to the repository's `app/` directory, which is the working directory when
  /// tests run via `flutter test`.
  ///
  /// Throws [FileSystemException] if the fixture file cannot be found, and
  /// [SqliteException] if the SQL is invalid.
  static Database buildFromFixture(String name) {
    // flutter test runs with the working directory set to the app/ folder.
    final String sqlPath = p.join('test', 'fixtures', '$name.sql');
    final File sqlFile = File(sqlPath);

    if (!sqlFile.existsSync()) {
      throw FileSystemException(
        'Fixture file not found. '
        'Run flutter test from the app/ directory.',
        sqlPath,
      );
    }

    final String sql = sqlFile.readAsStringSync();
    final Database db = sqlite3.openInMemory();

    // executescript runs the entire file as a series of statements and
    // implicitly commits any open transaction before executing.
    db.execute(sql);
    return db;
  }
}
