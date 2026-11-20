/// Fake repository implementations for use in widget tests.
///
/// [_FakeFavoritesRepository] and [_FakeHistoryRepository] override every
/// method of their real counterparts to use plain [Stream.value] /
/// [Stream.empty] values and async no-ops.  This prevents the Drift
/// [QueryStream] teardown from scheduling a 0-duration [FakeAsync] timer when
/// a stream subscription is cancelled during widget disposal, which would
/// otherwise cause "Pending timers" failures in widget tests.
///
/// Architecture position: test layer.
library;

import 'package:drift/native.dart';

import 'package:lexi_loom/data/repositories/favorites_repository.dart';
import 'package:lexi_loom/data/repositories/history_repository.dart';
import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/data/user_database_provider.dart';

/// Returns Riverpod overrides for [favoritesRepositoryProvider] and
/// [historyRepositoryProvider] backed by no-op fake implementations.
///
/// Usage:
/// ```dart
/// ProviderScope(
///   overrides: [...fakeUserRepoOverrides()],
///   child: ...,
/// )
/// ```
// Return type is List<dynamic> because riverpod's Override sealed class is
// not exported from the public flutter_riverpod API.
List<dynamic> fakeUserRepoOverrides() {
  // The database is passed to the super constructor but never queried because
  // all methods are overridden.  We use NativeDatabase.memory() so the
  // constructor succeeds without opening a real file.
  final UserDatabase db = UserDatabase.forTesting(NativeDatabase.memory());
  return [
    favoritesRepositoryProvider.overrideWithValue(_FakeFavoritesRepository(db)),
    historyRepositoryProvider.overrideWithValue(_FakeHistoryRepository(db)),
  ];
}

// ---------------------------------------------------------------------------
// Fake repository subclasses
// ---------------------------------------------------------------------------

/// [FavoritesRepository] that returns no-op streams and writes.
///
/// All stream methods return [Stream.empty] or [Stream.value], avoiding any
/// Drift [QueryStream] subscription and therefore avoiding the pending-timer
/// teardown issue in widget tests.
class _FakeFavoritesRepository extends FavoritesRepository {
  _FakeFavoritesRepository(super.db);

  @override
  Stream<List<Favorite>> watchAll() => const Stream.empty();

  @override
  Stream<bool> watchIsFavorite(String lemmaText, String lang) =>
      Stream.value(false);

  @override
  Future<bool> isFavorite(String lemmaText, String lang) async => false;

  @override
  Future<void> add(String lemmaText, String lang, {int? lemmaId}) async {}

  @override
  Future<void> remove(String lemmaText, String lang) async {}

  @override
  Future<bool> toggle(String lemmaText, String lang, {int? lemmaId}) async =>
      false;
}

/// [HistoryRepository] that records nothing and returns empty streams.
class _FakeHistoryRepository extends HistoryRepository {
  _FakeHistoryRepository(super.db);

  @override
  Stream<List<HistoryData>> watchAll() => const Stream.empty();

  @override
  Future<void> record(String lemmaText, String lang, {int? lemmaId}) async {}

  @override
  Future<void> deleteEntry(int id) async {}

  @override
  Future<void> clearAll() async {}
}
