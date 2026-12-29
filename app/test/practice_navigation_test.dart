/// Navigation tests for the practice session flow.
///
/// Verifies that:
///   1. The practice route is pushed (the vocab screen remains on the stack),
///      so the AppBar back button is present.
///   2. The summary screen's "Done" button starts a fresh round.
///   3. The AppBar BackButton pops back to the previous screen.
///
/// Root cause: the vocab FAB previously used `context.goNamed()` which
/// *replaces* the router stack, leaving nothing below the practice screen for
/// `context.pop()` to return to.  The fix is `context.pushNamed()`.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/data/repositories/vocab_repository.dart';
import 'package:lexi_loom/data/settings_providers.dart';
import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/data/user_database_provider.dart';
import 'package:lexi_loom/features/practice/practice_screen.dart';
import 'package:lexi_loom/features/practice/practice_session_args.dart';
import 'package:lexi_loom/features/practice/practice_session_notifier.dart';
import 'package:lexi_loom/features/practice/practice_session_state.dart';
import 'package:lexi_loom/features/practice/session_item.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';
import 'package:lexi_loom/services/settings_service.dart';
import 'package:lexi_loom/services/srs_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ---------------------------------------------------------------------------
// Minimal VocabRepository stub
// ---------------------------------------------------------------------------

class _StubRepo implements VocabRepository {
  @override
  Stream<List<VocabEntry>> watchAll({String? language, String? category}) =>
      Stream.value([]);

  @override
  Stream<bool> watchAnyAdded(String l, String h) => Stream.value(false);

  @override
  Stream<bool> watchIsAdded(String l, String h, String g) =>
      Stream.value(false);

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
  Future<void> removeByKey(String l, String h, String g) async {}

  @override
  Future<List<VocabEntry>> findByWord(String l, String h) async => [];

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

// ---------------------------------------------------------------------------
// Fake notifier — immediately completes the session
// ---------------------------------------------------------------------------

VocabEntry _entry(int id) => VocabEntry(
  id: id,
  language: 'de',
  headwordText: 'Wort',
  lemmaId: null,
  englishGloss: 'word',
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

/// [PracticeSessionNotifier] override that returns an already-completed state.
///
/// Extending [PracticeSessionNotifier] (not the base class) satisfies the
/// [overrideWith] type constraint.  Overriding only [build] is sufficient
/// because the summary screen only reads state; it never calls notifier
/// methods.
class _CompletedSessionNotifier extends PracticeSessionNotifier {
  @override
  Future<PracticeSessionState> build() async => PracticeSessionState(
    items: [SessionItem(entry: _entry(1), answer: SessionAnswer.correct)],
    mode: kPracticeModeFlashcard,
    direction: kPracticeDirectionForeignFirst,
    currentIndex: 1, // past the end → isComplete == true
  );
}

// ---------------------------------------------------------------------------
// Minimal app builder
// ---------------------------------------------------------------------------

/// Returns a [MaterialApp.router] with:
///   - `/home`  — a simple screen with a "Start" button that pushes `/practice`
///   - `/practice` — [PracticeScreen] with a completed-session override
///
/// Both routes share provider overrides injected at the top-level
/// [ProviderScope].
Widget _buildApp() {
  SharedPreferences.setMockInitialValues({});

  const String kHome = 'home';
  const String kPractice = 'practice';

  final GoRouter router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(
        path: '/home',
        name: kHome,
        builder: (_, _) => Scaffold(
          body: Center(
            child: Builder(
              builder: (BuildContext ctx) => ElevatedButton(
                onPressed: () => ctx.pushNamed(kPractice),
                child: const Text('Start'),
              ),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/practice',
        name: kPractice,
        builder: (_, _) => ProviderScope(
          overrides: [
            practiceSessionArgsProvider.overrideWithValue(
              const PracticeSessionArgs(),
            ),
            practiceSessionProvider.overrideWith(_CompletedSessionNotifier.new),
          ],
          child: const PracticeScreen(),
        ),
      ),
    ],
  );

  return ProviderScope(
    overrides: [
      vocabRepositoryProvider.overrideWithValue(_StubRepo()),
      settingsServiceProvider.overrideWith(
        (ref) async => SettingsService(await SharedPreferences.getInstance()),
      ),
      practiceSessionProvider.overrideWith(_CompletedSessionNotifier.new),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    ),
  );
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('Practice navigation — push/pop contract', () {
    testWidgets('Done starts a fresh round from card one', (tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      // Start on /home.
      expect(find.text('Start'), findsOneWidget);

      // Push practice via the button.
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();

      // The summary screen is visible (session starts already complete).
      expect(find.text('Session Complete'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);

      // Tap "Done" — the completed deck should reset without leaving Practice.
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
    });

    testWidgets(
      'AppBar BackButton on practice screen pops back to previous screen',
      (tester) async {
        await tester.pumpWidget(_buildApp());
        await tester.pumpAndSettle();

        await tester.tap(find.text('Start'));
        await tester.pumpAndSettle();

        expect(find.text('Session Complete'), findsOneWidget);

        // go_router automatically adds a BackButton when the route was pushed.
        final Finder back = find.byWidgetPredicate(
          (w) =>
              w is BackButton ||
              (w is IconButton &&
                  w.icon is Icon &&
                  (w.icon as Icon).icon == Icons.arrow_back),
        );
        expect(back, findsOneWidget);

        await tester.tap(back);
        await tester.pumpAndSettle();

        expect(find.text('Start'), findsOneWidget);
        expect(find.text('Session Complete'), findsNothing);
      },
    );
  });
}
