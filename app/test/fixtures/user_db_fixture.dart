/// Helper that creates an in-memory [UserDatabase] for use in widget tests.
///
/// Any test that renders [WordDetailScreen] (which watches
/// [favoritesRepositoryProvider] and [historyRepositoryProvider]) must
/// override [userDatabaseProvider] so the production code does not attempt to
/// open a real file-backed SQLite database during tests.
///
/// Usage:
/// ```dart
/// ProviderScope(
///   overrides: [userDbTestOverride(), ...],
///   child: ...,
/// )
/// ```
///
/// Architecture position: test layer.
library;

import 'package:drift/native.dart';

import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/data/user_database_provider.dart';

/// Returns a Riverpod override that replaces [userDatabaseProvider] with a
/// fresh in-memory [UserDatabase].
///
/// Each call creates a new database instance; the in-memory SQLite file is
/// discarded when the test ends.
// Return type is `dynamic` because `Override` is a sealed class internal to
// riverpod and is not exported from the public flutter_riverpod API.
// The value is passed directly to ProviderScope.overrides without further use.
dynamic userDbTestOverride() {
  return userDatabaseProvider.overrideWithValue(
    UserDatabase.forTesting(NativeDatabase.memory()),
  );
}
