/// Fake repository implementations for use in widget tests.
///
/// [_FakeVocabRepository] implements [VocabRepository] with no-op streams and
/// writes.  [_FakeHistoryRepository] subclasses [HistoryRepository] and
/// overrides all methods similarly.  Both prevent Drift [QueryStream] teardown
/// from scheduling a 0-duration [FakeAsync] timer when a stream subscription
/// is cancelled during widget disposal, which would otherwise cause "Pending
/// timers" failures in widget tests.
///
/// Architecture position: test layer.
library;

import 'package:drift/native.dart';

import 'package:lexi_loom/data/repositories/history_repository.dart';
import 'package:lexi_loom/data/repositories/vocab_repository.dart';
import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/data/user_database_provider.dart';
import 'package:lexi_loom/services/srs_service.dart';

/// Returns Riverpod overrides for [vocabRepositoryProvider] and
/// [historyRepositoryProvider] backed by no-op fake implementations.
///
/// Usage:
/// ```dart
/// ProviderScope(
///   overrides: [...fakeUserRepoOverrides()],
///   child: ...,
/// )
/// ```
// Return type is List<dynamic> because Riverpod's Override sealed class is
// not exported from the public flutter_riverpod API.
List<dynamic> fakeUserRepoOverrides() {
  // The database is passed to the HistoryRepository super constructor but
  // never queried because all methods are overridden.  NativeDatabase.memory()
  // lets the constructor succeed without opening a real file.
  final UserDatabase db = UserDatabase.forTesting(NativeDatabase.memory());
  return [
    vocabRepositoryProvider.overrideWithValue(_FakeVocabRepository()),
    historyRepositoryProvider.overrideWithValue(_FakeHistoryRepository(db)),
  ];
}

// ---------------------------------------------------------------------------
// Fake repository implementations
// ---------------------------------------------------------------------------

/// [VocabRepository] that returns empty streams and no-op writes.
///
/// All stream methods return [Stream.empty] or constant [Stream.value]s,
/// avoiding any Drift [QueryStream] subscription and therefore avoiding the
/// pending-timer teardown issue in widget tests.
class _FakeVocabRepository implements VocabRepository {
  @override
  Stream<List<VocabEntry>> watchAll({String? language, String? category}) =>
      const Stream.empty();

  @override
  Stream<bool> watchAnyAdded(String language, String headwordText) =>
      Stream.value(false);

  @override
  Stream<bool> watchIsAdded(
    String language,
    String headwordText,
    String englishGloss,
  ) => Stream.value(false);

  @override
  Future<void> add({
    required String language,
    required String headwordText,
    int? lemmaId,
    required String englishGloss,
    String? senseDefinition,
    String? senseLabel,
    String? categoryName,
    String? note,
  }) async {}

  @override
  Future<void> removeById(int id) async {}

  @override
  Future<void> removeByKey(
    String language,
    String headwordText,
    String englishGloss,
  ) async {}

  @override
  Future<List<VocabEntry>> findByWord(
    String language,
    String headwordText,
  ) async => [];

  @override
  Stream<Map<String, int>> watchLanguageCounts() => Stream.value({});

  @override
  Stream<List<String?>> watchDistinctCategories({String? language}) =>
      Stream.value([]);

  @override
  Future<void> updateSrs(int id, SrsUpdate update) async {}

  @override
  Stream<VocabStats> watchStats({
    String? language,
    String? category,
    required int dueBefore,
  }) => Stream.value(const VocabStats(total: 0, dueToday: 0, mastered: 0));

  @override
  Future<List<VocabEntry>> findSessionEntries({
    String? language,
    String? category,
    int? listId,
    required int cap,
    required int dueBefore,
  }) async => [];

  @override
  Stream<int> watchDueCount({
    String? language,
    String? category,
    required int dueBefore,
  }) => Stream.value(0);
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
