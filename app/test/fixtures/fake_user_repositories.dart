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
import 'package:lexi_loom/data/repositories/vocab_list_repository.dart';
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

/// Returns a repository override that reports vocab additions to [onAdd].
///
/// Use this when a widget test verifies saved entry fields without opening a
/// Drift database.
dynamic vocabRepositoryTestOverride({
  required Future<void> Function(
    String language,
    String headwordText,
    String englishGloss,
  )
  onAdd,
}) => vocabRepositoryProvider.overrideWithValue(
  _FakeVocabRepository(onAdd: onAdd),
);

/// Returns a Riverpod override for [vocabListRepositoryProvider] backed by a
/// no-op fake that returns empty streams and ignores writes.
///
/// Include this alongside [fakeUserRepoOverrides] in any test that pumps a
/// widget that watches [vocabListRepositoryProvider].
List<dynamic> fakeVocabListRepoOverrides() => [
  vocabListRepositoryTestOverride(FakeVocabListRepository()),
];

/// Returns a single Riverpod override that injects [repo] as the
/// [vocabListRepositoryProvider].
///
/// Use this when you need to pre-populate a [FakeVocabListRepository] before
/// passing it to the test.
dynamic vocabListRepositoryTestOverride(FakeVocabListRepository repo) =>
    vocabListRepositoryProvider.overrideWithValue(repo);

/// [VocabListRepository] that returns empty streams and ignores writes.
///
/// Exposed publicly so callers can pre-populate it if needed (see [addList]).
class FakeVocabListRepository implements VocabListRepository {
  final List<VocabList> _lists = [];
  final List<
    ({
      String sourceLanguage,
      String targetLanguage,
      String entryLanguage,
      String headwordText,
      String englishGloss,
    })
  >
  translationSaves = [];
  final List<
    ({
      String sourceLanguage,
      String targetLanguage,
      String sourceWord,
      String targetWord,
      String? categoryName,
      String? definition,
      String? wordType,
      String? exampleSentence,
    })
  >
  customCardSaves = [];

  /// Inserts a list directly for testing purposes; bypasses [createList].
  void addList(VocabList list) => _lists.add(list);

  @override
  Future<int> createList(String name, String language, {String? color}) async {
    final int id = _lists.isEmpty ? 1 : _lists.last.id + 1;
    _lists.add(
      VocabList(
        id: id,
        name: name,
        language: language,
        sourceLanguage: null,
        color: color,
        source: 'user',
        createdAt: DateTime.now(),
      ),
    );
    return id;
  }

  @override
  Future<({int listId, int entryId, bool entryCreated, bool membershipCreated})>
  saveTranslation({
    required String listName,
    required String sourceLanguage,
    required String targetLanguage,
    required String entryLanguage,
    required String headwordText,
    required String englishGloss,
  }) async {
    final List<VocabList> matchingLists = _lists
        .where(
          (list) =>
              list.sourceLanguage == sourceLanguage &&
              list.language == targetLanguage,
        )
        .toList();
    final VocabList? existing = matchingLists.isEmpty
        ? null
        : matchingLists.first;
    final int listId;
    if (existing == null) {
      listId = _lists.isEmpty ? 1 : _lists.last.id + 1;
      _lists.add(
        VocabList(
          id: listId,
          name: listName,
          language: targetLanguage,
          sourceLanguage: sourceLanguage,
          color: null,
          source: 'translation',
          createdAt: DateTime.now(),
        ),
      );
    } else {
      listId = existing.id;
    }

    translationSaves.add((
      sourceLanguage: sourceLanguage,
      targetLanguage: targetLanguage,
      entryLanguage: entryLanguage,
      headwordText: headwordText,
      englishGloss: englishGloss,
    ));
    return (
      listId: listId,
      entryId: translationSaves.length,
      entryCreated: true,
      membershipCreated: true,
    );
  }

  @override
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
  }) async {
    customCardSaves.add((
      sourceLanguage: sourceLanguage,
      targetLanguage: targetLanguage,
      sourceWord: sourceWord,
      targetWord: targetWord,
      categoryName: categoryName,
      definition: definition,
      wordType: wordType,
      exampleSentence: exampleSentence,
    ));
    return saveTranslation(
      listName: listName,
      sourceLanguage: sourceLanguage,
      targetLanguage: targetLanguage,
      entryLanguage: targetLanguage,
      headwordText: targetWord,
      englishGloss: sourceWord,
    );
  }

  @override
  Stream<List<VocabList>> watchListsForLanguage(String language) =>
      Stream.value(
        _lists
            .where(
              (l) => l.language == language || l.sourceLanguage == language,
            )
            .toList(),
      );

  @override
  Future<void> renameList(int id, String name) async {}

  @override
  Future<void> recolorList(int id, String? color) async {}

  @override
  Future<void> deleteList(int id) async =>
      _lists.removeWhere((l) => l.id == id);

  @override
  Future<void> addEntryToList(int listId, int entryId) async {}

  @override
  Future<void> removeEntryFromList(int listId, int entryId) async {}

  @override
  Stream<List<VocabList>> watchLists() =>
      Stream.value(List.unmodifiable(_lists));

  @override
  Stream<List<int>> watchListIdsForEntry(int entryId) => Stream.value([]);

  @override
  Stream<List<VocabEntry>> watchEntriesForList(int listId) => Stream.value([]);

  @override
  Future<VocabListExport> exportList(int listId) async {
    final VocabList list = _lists.firstWhere((l) => l.id == listId);
    return VocabListExport(name: list.name, entries: []);
  }

  @override
  Future<({int listId, bool alreadyExisted})> createListFromWords({
    required String name,
    required String language,
    required String source,
    required List<({String headwordText, String englishGloss, int? freqRank})>
    words,
    Map<String, String> definitions = const {},
  }) async {
    final existing = _lists.where(
      (l) => l.name == name && l.language == language,
    );
    if (existing.isNotEmpty) {
      return (listId: existing.first.id, alreadyExisted: true);
    }
    final int id = await createList(name, language);
    return (listId: id, alreadyExisted: false);
  }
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
  _FakeVocabRepository({this.onAdd});

  final Future<void> Function(
    String language,
    String headwordText,
    String englishGloss,
  )?
  onAdd;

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
    String? reading,
    String? romanization,
    int? conceptId,
    String? wordType,
    String? exampleSentence,
  }) async {
    await onAdd?.call(language, headwordText, englishGloss);
  }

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

  @override
  Future<void> markLearned({
    required String language,
    required String headwordText,
    required String englishGloss,
    int? freqRank,
  }) async {}

  @override
  Stream<int> watchLearnedCountInBand(
    String language,
    int rankFrom,
    int rankTo,
  ) => Stream.value(0);

  @override
  Stream<int> watchLearnedCountInList(int listId) => Stream.value(0);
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

  @override
  Future<List<String>> distinctLemmasForLang(String lang) async => const [];
}
