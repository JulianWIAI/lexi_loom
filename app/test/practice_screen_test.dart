/// Widget tests covering [PracticeScreen] edge cases.
///
/// Four scenarios:
///   1. Session with 0 items → empty-session view shown, not the summary screen.
///   2. Choice mode with fewer than 4 entries → fallback banner visible and
///      flashcard mode used instead.
///   3. Answering a card mid-session → [VocabRepository.updateSrs] is called,
///      confirming that SRS progress is saved even if the user exits afterwards.
///   4. Entry removed from the DB during an in-progress session → updateSrs on
///      the missing id does not crash the screen.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/data/repositories/vocab_repository.dart';
import 'package:lexi_loom/data/settings_providers.dart';
import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/data/user_database_provider.dart';
import 'package:lexi_loom/features/practice/practice_screen.dart';
import 'package:lexi_loom/features/practice/practice_session_notifier.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';
import 'package:lexi_loom/services/settings_service.dart';
import 'package:lexi_loom/services/srs_service.dart';

// ---------------------------------------------------------------------------
// Test double
// ---------------------------------------------------------------------------

/// Fake [VocabRepository] seeded with configurable entries.
///
/// [updateSrs] records every call so tests can assert that SRS writes happen.
/// The method never throws, simulating the SQLite no-op when the target row
/// has been deleted mid-session.
class _FakeVocabRepo implements VocabRepository {
  _FakeVocabRepo({this.sessionEntries = const [], this.allEntries = const []});

  /// Entries returned by [findSessionEntries].
  final List<VocabEntry> sessionEntries;

  /// Entries returned by [watchAll] (used to compute [hasEnoughForChoice]).
  final List<VocabEntry> allEntries;

  /// Entry ids passed to [updateSrs] in call order.
  final List<int> updatedIds = [];

  @override
  Stream<List<VocabEntry>> watchAll({String? language, String? category}) =>
      Stream.value(allEntries);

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
  Future<void> updateSrs(int id, SrsUpdate update) async {
    updatedIds.add(id);
    // Intentionally does not check whether id exists — simulates both a live
    // row (normal) and a row deleted mid-session (SQLite UPDATE touches 0 rows
    // but raises no error).
  }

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
  }) async => sessionEntries;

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

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/// Returns a minimal [VocabEntry] suitable for practice tests.
VocabEntry _entry(
  int id, {
  String headword = 'Wort',
  String gloss = 'word',
  String language = 'de',
}) => VocabEntry(
  id: id,
  language: language,
  headwordText: headword,
  lemmaId: null,
  englishGloss: gloss,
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

/// Pumps [PracticeScreen] inside a localised [MaterialApp] with the given
/// [repo] injected.
///
/// [practiceMode] is stored in the mock SharedPreferences before the
/// [SettingsService] is created so the notifier picks it up at session-build
/// time.  Returns the same [repo] for call inspection.
Future<_FakeVocabRepo> _pump(
  WidgetTester tester, {
  List<VocabEntry> sessionEntries = const [],
  List<VocabEntry>? allEntries,
  String practiceMode = kPracticeModeFlashcard,
  String practiceDirection = kPracticeDirectionForeignFirst,
}) async {
  // Set up mock prefs before the provider reads them.
  SharedPreferences.setMockInitialValues({
    kPrefPracticeMode: practiceMode,
    kPrefPracticeDirection: practiceDirection,
    kPrefPracticeCap: kPracticeCapDefault,
  });

  final repo = _FakeVocabRepo(
    sessionEntries: sessionEntries,
    allEntries: allEntries ?? sessionEntries,
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        vocabRepositoryProvider.overrideWithValue(repo),
        settingsServiceProvider.overrideWith(
          // Resolve SharedPreferences now (mock values already set above).
          (ref) async => SettingsService(await SharedPreferences.getInstance()),
        ),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: PracticeScreen(),
      ),
    ),
  );

  // Wait for the async notifier build and all resulting rebuilds to settle.
  await tester.pumpAndSettle();
  return repo;
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('PracticeScreen edge cases', () {
    testWidgets(
      '1. empty session → friendly empty-state view, not the summary screen',
      (tester) async {
        await _pump(tester, sessionEntries: []);

        // The check-circle icon is specific to _EmptySessionView.
        expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
        // The "Nothing due today" headline from app_en.arb must be present.
        expect(find.text('Nothing due today'), findsOneWidget);
        // The summary screen's "Session complete" area must NOT appear.
        expect(find.text('Session complete'), findsNothing);
      },
    );

    testWidgets(
      '2. choice mode with <4 entries → fallback banner shown, flashcard used',
      (tester) async {
        // Only 1 entry — fewer than the 4 required for multiple-choice.
        await _pump(
          tester,
          sessionEntries: [_entry(1)],
          practiceMode: kPracticeModeChoice,
        );

        // The info banner must be visible.
        expect(
          find.textContaining('Multiple-choice needs at least 4'),
          findsOneWidget,
        );
        // The flashcard "Tap to reveal" reveal button confirms flashcard mode was used.
        // The text appears on both the button and the hint label inside the card,
        // so we match on the FilledButton specifically.
        expect(
          find.widgetWithText(FilledButton, 'Tap to reveal'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      '3. answering a flashcard calls updateSrs (SRS progress persisted)',
      (tester) async {
        final e = _entry(42, headword: 'Hand', gloss: 'hand');
        final repo = await _pump(tester, sessionEntries: [e]);

        // Step 1: tap the "Tap to reveal" button (the text also appears as a hint
        // label inside the card face, so narrow to the button widget).
        await tester.tap(find.widgetWithText(FilledButton, 'Tap to reveal'));
        await tester.pumpAndSettle();

        // Step 2: tap "Got it" to record a correct answer.
        // HapticFeedback is fire-and-forget in _handleCorrect, so there is no
        // platform-channel await blocking the animation.  Sequence:
        //   1. tap → animation starts immediately
        //   2. pump(400ms) → slide animation (300 ms) completes
        //   3. widget.onCorrect() fires as a microtask within that pump
        //   4. answerFlashcard → updateSrs runs in the same microtask batch
        //   5. pumpAndSettle → drains any state-rebuild frames
        await tester.tap(find.text('Got it'));
        await tester.pump(
          const Duration(milliseconds: 400),
        ); // cover 300ms slide
        await tester.pumpAndSettle(); // settle state-rebuild frames

        // updateSrs must have been called exactly once with the entry's id.
        expect(repo.updatedIds, [42]);
      },
    );

    testWidgets(
      '4. entry deleted mid-session → updateSrs on missing id does not crash',
      (tester) async {
        // The entry is in the session but conceptually gone from the DB (the
        // fake repo accepts any id without throwing, mirroring SQLite's
        // no-row-affected behavior on UPDATE).
        final e = _entry(99, headword: 'Baum', gloss: 'tree');
        final repo = await _pump(tester, sessionEntries: [e]);

        await tester.tap(find.widgetWithText(FilledButton, 'Tap to reveal'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Got it'));
        await tester.pump(
          const Duration(milliseconds: 400),
        ); // cover 300ms slide
        await tester.pumpAndSettle(); // settle remaining frames

        // The screen must still be alive (no uncaught exception / error state).
        expect(find.byType(Scaffold), findsOneWidget);
        // updateSrs was called, confirming the attempt was made.
        expect(repo.updatedIds, [99]);
      },
    );

    testWidgets('Done resets a completed round to the first unanswered card', (
      tester,
    ) async {
      await _pump(
        tester,
        sessionEntries: [_entry(77, headword: 'Hand', gloss: 'hand')],
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Tap to reveal'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Got it'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(find.text('Session Complete'), findsOneWidget);
      expect(find.text('Correct: 1'), findsOneWidget);

      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(find.text('Session Complete'), findsNothing);
      expect(find.text('1 / 1'), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(PracticeScreen)),
      );
      final restarted = container.read(practiceSessionProvider).asData!.value;
      expect(restarted.currentIndex, 0);
      expect(restarted.correctCount, 0);
      expect(restarted.wrongCount, 0);
      expect(restarted.currentItem!.isAnswered, isFalse);
    });

    testWidgets(
      'typing handles a long prompt, wrong-answer feedback, and next question',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final String longDefinition = List<String>.generate(
          14,
          (int index) =>
              'Definition detail ${index + 1}: a longer explanation used to '
              'test wrapping and vertical scrolling in the typing question.',
        ).join('\n');

        await _pump(
          tester,
          sessionEntries: [
            _entry(
              101,
              headword: 'appel',
              gloss: longDefinition,
              language: 'nl',
            ),
            _entry(102, headword: 'boom', gloss: 'tree', language: 'nl'),
          ],
          practiceMode: kPracticeModeTyping,
          practiceDirection: kPracticeDirectionEnFirst,
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Translate to NL:'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'incorrect answer');
        await tester.tap(find.widgetWithText(FilledButton, 'Check'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Incorrect'), findsOneWidget);
        expect(find.text('Expected: appel'), findsOneWidget);
        expect(find.widgetWithText(FilledButton, 'Next'), findsOneWidget);

        await tester.tap(find.widgetWithText(FilledButton, 'Next'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('2 / 2'), findsOneWidget);
        expect(find.text('tree'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'boom');
        await tester.tap(find.widgetWithText(FilledButton, 'Check'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Correct!'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Next'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Session Complete'), findsOneWidget);
      },
    );
  });
}
