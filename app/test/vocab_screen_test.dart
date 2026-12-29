/// Widget tests for [VocabScreen].
///
/// Covers empty state, language and pair filters, combined overview, and
/// swipe-to-delete with undo snackbar.
///
/// Heavy providers (PackManager, TTS) are not overridden here — the vocab
/// screen accesses [packManagerProvider] only via `.asData?.value`, so it
/// gracefully degrades when the provider is in its loading state (which is
/// the default in a plain [ProviderScope] without a splash flow).
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/data/repositories/vocab_repository.dart';
import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/data/user_database_provider.dart';
import 'package:lexi_loom/services/srs_service.dart';
import 'package:lexi_loom/services/vocabulary_file_service.dart';
import 'package:lexi_loom/services/vocabulary_file_service_provider.dart';
import 'package:lexi_loom/features/vocab/vocab_screen.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';

import 'fixtures/fake_user_repositories.dart';

// ---------------------------------------------------------------------------
// Test doubles
// ---------------------------------------------------------------------------

/// A [VocabRepository] backed by fixed data so tests can inspect calls.
class _ControlledVocabRepo implements VocabRepository {
  _ControlledVocabRepo({required this.entries, required this.langCounts});

  final List<VocabEntry> entries;
  final Map<String, int> langCounts;
  final List<int> removedIds = [];
  int addCallCount = 0;

  @override
  Stream<List<VocabEntry>> watchAll({String? language, String? category}) {
    final filtered = language == null
        ? entries
        : entries.where((e) => e.language == language).toList();
    return Stream.value(filtered);
  }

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
    addCallCount++;
  }

  @override
  Future<void> removeById(int id) async => removedIds.add(id);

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
  Stream<Map<String, int>> watchLanguageCounts() => Stream.value(langCounts);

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

/// In-memory platform file adapter for Vocabulary menu tests.
class _FakeVocabularyFileService implements VocabularyFileService {
  String? jsonToPick;
  String? sharedJson;
  String? sharedFileName;

  @override
  Future<String?> pickJson() async => jsonToPick;

  @override
  Future<void> shareJson(String json, {required String fileName}) async {
    sharedJson = json;
    sharedFileName = fileName;
  }
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/// Returns a minimal [VocabEntry] for testing with sensible defaults.
VocabEntry _entry({
  required int id,
  required String language,
  required String headwordText,
  String englishGloss = '',
}) => VocabEntry(
  id: id,
  language: language,
  headwordText: headwordText,
  lemmaId: null,
  englishGloss: englishGloss,
  senseLabel: null,
  categoryName: null,
  addedAt: DateTime(2026, 1, 1),
  note: null,
  box: 0,
  streak: 0,
  dueAt: null,
  lastReviewedAt: null,
  masteredAt: null,
);

/// Pumps [VocabScreen] inside a localised [MaterialApp] with [repo] injected.
Future<void> _pumpVocabScreen(
  WidgetTester tester,
  _ControlledVocabRepo repo, {
  FakeVocabListRepository? listRepo,
  VocabularyFileService? fileService,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        vocabRepositoryProvider.overrideWithValue(repo),
        vocabListRepositoryTestOverride(listRepo ?? FakeVocabListRepository()),
        if (fileService != null)
          vocabularyFileServiceProvider.overrideWithValue(fileService),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: VocabScreen(),
      ),
    ),
  );
  // Two pumps: first resolves the ProviderScope, second lets Stream.value
  // emit and the StreamBuilder rebuild.
  await tester.pump();
  await tester.pump();
}

/// Fake list repository that returns configured entries for selected lists.
class _PairListRepository extends FakeVocabListRepository {
  _PairListRepository(this.entriesByList);

  final Map<int, List<VocabEntry>> entriesByList;

  @override
  Stream<List<VocabEntry>> watchEntriesForList(int listId) =>
      Stream.value(entriesByList[listId] ?? const <VocabEntry>[]);
}

/// Creates a source-to-target translation list for widget tests.
VocabList _pairList({
  required int id,
  required String sourceLanguage,
  required String targetLanguage,
}) => VocabList(
  id: id,
  name: '→ ${targetLanguage.toUpperCase()}',
  language: targetLanguage,
  sourceLanguage: sourceLanguage,
  createdAt: DateTime(2026, 1, 1),
  color: null,
  source: 'translation',
);

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('VocabScreen', () {
    testWidgets(
      'stored import romanization renders without an installed pack',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          kPrefScriptDisplay: kScriptDisplayLatin,
        });
        final repo = _ControlledVocabRepo(
          entries: [
            VocabEntry(
              id: 1,
              language: 'ja',
              headwordText: '猫',
              englishGloss: 'cat',
              romanization: 'neko',
              addedAt: DateTime(2026, 1, 1),
              box: 0,
              streak: 0,
            ),
          ],
          langCounts: {'ja': 1},
        );
        await _pumpVocabScreen(tester, repo);
        expect(find.text('neko'), findsOneWidget);
        expect(find.text('猫'), findsNothing);
      },
    );

    testWidgets('export menu shares valid vocabulary JSON', (tester) async {
      final repo = _ControlledVocabRepo(
        entries: [
          VocabEntry(
            id: 1,
            language: 'ja',
            headwordText: '猫',
            englishGloss: 'cat',
            reading: 'ねこ',
            romanization: 'neko',
            addedAt: DateTime(2026, 1, 1),
            box: 0,
            streak: 0,
          ),
        ],
        langCounts: {'ja': 1},
      );
      final files = _FakeVocabularyFileService();
      await _pumpVocabScreen(tester, repo, fileService: files);

      await tester.tap(find.byKey(const ValueKey('vocab-transfer-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export vocabulary'));
      await tester.pumpAndSettle();

      expect(files.sharedFileName, 'Lexi-Loom-vocabulary.json');
      expect(files.sharedJson, contains('"schemaVersion": 1'));
      expect(files.sharedJson, contains('"romanization": "neko"'));
    });

    testWidgets('import menu merges entries and shows a transparent summary', (
      tester,
    ) async {
      final repo = _ControlledVocabRepo(entries: [], langCounts: {});
      final files = _FakeVocabularyFileService()
        ..jsonToPick = '''
          {
            "format":"lexiloom-vocabulary",
            "schemaVersion":1,
            "exportedAt":"2026-11-25T00:00:00Z",
            "entries":[
              {"language":"ja","text":"猫","reading":"ねこ","romanization":"neko","translation":"cat"},
              {"language":"ja","text":4,"translation":"invalid"}
            ]
          }
        ''';
      await _pumpVocabScreen(tester, repo, fileService: files);

      await tester.tap(find.byKey(const ValueKey('vocab-transfer-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Import vocabulary'));
      await tester.pumpAndSettle();

      expect(repo.addCallCount, 1);
      expect(
        find.text(
          '1 imported · 0 already saved · 1 invalid · 1 without installed pack',
        ),
        findsOneWidget,
      );
    });

    // ── T1: Empty state ───────────────────────────────────────────────────

    testWidgets('T1 — shows empty-state headline when vocab list is empty', (
      WidgetTester tester,
    ) async {
      final repo = _ControlledVocabRepo(entries: [], langCounts: {});

      await _pumpVocabScreen(tester, repo);

      // ARB key vocabEmpty = "No words saved yet."
      expect(find.text('No words saved yet.'), findsOneWidget);
      // No list tiles should be present.
      expect(find.byType(ListTile), findsNothing);
    });

    // ── T2: Language filter chips ─────────────────────────────────────────

    testWidgets(
      'T2 — language chips appear for saved languages; tapping filters list',
      (WidgetTester tester) async {
        final entries = [
          _entry(id: 1, language: 'de', headwordText: 'Hand'),
          _entry(id: 2, language: 'de', headwordText: 'Haus'),
          _entry(id: 3, language: 'fr', headwordText: 'maison'),
        ];
        final repo = _ControlledVocabRepo(
          entries: entries,
          langCounts: {'de': 2, 'fr': 1},
        );

        await _pumpVocabScreen(tester, repo);

        // "All" chip is always present when there are entries.
        expect(find.text('All'), findsOneWidget);
        // DE and FR chips with their counts (the VocabScreen formats them as
        // "DE (2)" and "FR (1)").
        expect(find.text('DE (2)'), findsOneWidget);
        expect(find.text('FR (1)'), findsOneWidget);
        // All three entries are visible in unfiltered state.
        expect(find.text('Hand'), findsOneWidget);
        expect(find.text('Haus'), findsOneWidget);
        expect(find.text('maison'), findsOneWidget);

        // Tap the DE chip — should filter to German entries only.
        await tester.tap(find.text('DE (2)'));
        await tester.pump();
        await tester.pump();

        expect(find.text('Hand'), findsOneWidget);
        expect(find.text('Haus'), findsOneWidget);
        expect(find.text('maison'), findsNothing);
      },
    );

    testWidgets('pair chips distinguish the same target by source language', (
      WidgetTester tester,
    ) async {
      final _PairListRepository lists = _PairListRepository({});
      lists
        ..addList(_pairList(id: 1, sourceLanguage: 'de', targetLanguage: 'en'))
        ..addList(_pairList(id: 2, sourceLanguage: 'es', targetLanguage: 'en'));

      await _pumpVocabScreen(
        tester,
        _ControlledVocabRepo(
          entries: [
            _entry(id: 1, language: 'en', headwordText: 'hello'),
            _entry(id: 2, language: 'en', headwordText: 'greetings'),
          ],
          langCounts: {'en': 2, 'de': 1},
        ),
        listRepo: lists,
      );

      expect(find.text('Deutsch → English'), findsOneWidget);
      expect(find.text('Español → English'), findsOneWidget);
    });

    testWidgets('pair selection filters exactly; All restores combined view', (
      WidgetTester tester,
    ) async {
      final VocabEntry germanEnglish = _entry(
        id: 11,
        language: 'en',
        headwordText: 'hello from German',
      );
      final VocabEntry spanishEnglish = _entry(
        id: 12,
        language: 'en',
        headwordText: 'hello from Spanish',
      );
      final VocabEntry spanishOnly = _entry(
        id: 13,
        language: 'es',
        headwordText: 'casa',
      );
      final _PairListRepository lists = _PairListRepository({
        1: [germanEnglish],
        2: [spanishEnglish],
      });
      lists
        ..addList(_pairList(id: 1, sourceLanguage: 'de', targetLanguage: 'en'))
        ..addList(_pairList(id: 2, sourceLanguage: 'es', targetLanguage: 'en'));

      await _pumpVocabScreen(
        tester,
        _ControlledVocabRepo(
          entries: [germanEnglish, spanishEnglish, spanishOnly],
          langCounts: {'en': 2, 'es': 1},
        ),
        listRepo: lists,
      );

      await tester.tap(find.text('Deutsch → English'));
      await tester.pump();
      await tester.pump();

      expect(find.text('hello from German'), findsOneWidget);
      expect(find.text('hello from Spanish'), findsNothing);
      expect(find.text('casa'), findsNothing);
      expect(find.text('Total: 1'), findsOneWidget);
      expect(find.text('Practice (0 due)'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, 'All'));
      await tester.pump();
      await tester.pump();

      expect(find.text('hello from German'), findsOneWidget);
      expect(find.text('hello from Spanish'), findsOneWidget);
      expect(find.text('casa'), findsOneWidget);
    });

    // ── T3: Swipe-to-delete with undo ─────────────────────────────────────

    testWidgets('T3 — swipe deletes entry; undo snackbar action re-adds it', (
      WidgetTester tester,
    ) async {
      final entries = [_entry(id: 42, language: 'de', headwordText: 'Baum')];
      final repo = _ControlledVocabRepo(
        entries: entries,
        langCounts: {'de': 1},
      );

      await _pumpVocabScreen(tester, repo);
      expect(find.text('Baum'), findsOneWidget);

      // Swipe right-to-left to trigger the delete Dismissible.
      await tester.drag(find.text('Baum'), const Offset(-500, 0));
      await tester.pumpAndSettle();

      // removeById(42) was called on the fake.
      expect(repo.removedIds, contains(42));

      // The snackbar is visible (l10n key vocabDeletedSnackbar).
      expect(find.byType(SnackBar), findsOneWidget);

      // Tap Undo — add() is called (no-op in fake, but recorded).
      await tester.tap(find.text('Undo'));
      await tester.pump();

      expect(repo.addCallCount, 1);
    });
  });
}
