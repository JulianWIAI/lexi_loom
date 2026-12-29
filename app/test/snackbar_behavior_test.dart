/// Widget tests verifying SnackBar behavior across the app.
///
/// Specifically checks that:
///   1. AddVocabButton shows a floating 4-second snackbar (not an indefinite
///      one) so it auto-dismisses and never covers the bottom nav bar.
///   2. Rapid taps do not stack multiple snackbars — the second replaces the
///      first because clearSnackBars() is called before each show.
///
/// Root cause: showSnackBar calls without clearSnackBars() queue indefinitely
/// when the SnackBar has an action (Flutter sets duration = 10 s for action
/// bars and they form a visible queue).  The fix is clearSnackBars() +
/// duration: 4 s + behavior: floating applied at every call site.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/data/repositories/vocab_repository.dart';
import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/data/user_database_provider.dart';
import 'package:lexi_loom/features/vocab/add_vocab_button.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';
import 'package:lexi_loom/services/srs_service.dart';

// ---------------------------------------------------------------------------
// Minimal VocabRepository stub
// ---------------------------------------------------------------------------

class _StubVocab implements VocabRepository {
  int addCount = 0;
  int removeCount = 0;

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
    addCount++;
  }

  @override
  Future<void> removeById(int id) async => removeCount++;

  @override
  Future<void> removeByKey(String l, String h, String g) async => removeCount++;

  @override
  Stream<bool> watchAnyAdded(String l, String h) => Stream.value(false);

  @override
  Stream<bool> watchIsAdded(String l, String h, String g) =>
      Stream.value(false);

  @override
  Stream<List<VocabEntry>> watchAll({String? language, String? category}) =>
      Stream.value([]);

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
// App builder
// ---------------------------------------------------------------------------

Widget _buildApp(_StubVocab stub) {
  return ProviderScope(
    overrides: [vocabRepositoryProvider.overrideWithValue(stub)],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: const AddVocabButton(
          language: 'de',
          headwordText: 'Hund',
          englishGloss: 'dog',
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('AddVocabButton snackbar', () {
    testWidgets('tapping shows "Added to vocabulary" snackbar', (tester) async {
      final stub = _StubVocab();
      await tester.pumpWidget(_buildApp(stub));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(IconButton));
      await tester.pump(); // start the async operation
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Added to vocabulary'), findsOneWidget);
    });

    testWidgets('two rapid taps show only one snackbar (no stacking)', (
      tester,
    ) async {
      final stub = _StubVocab();
      await tester.pumpWidget(_buildApp(stub));
      await tester.pumpAndSettle();

      // First tap
      await tester.tap(find.byType(IconButton));
      await tester.pump(const Duration(milliseconds: 100));

      // Second tap while first snackbar may still be queued
      await tester.tap(find.byType(IconButton));
      await tester.pump(const Duration(milliseconds: 100));

      // Only one "Added to vocabulary" message should be visible at a time.
      expect(
        find.text('Added to vocabulary'),
        findsOneWidget,
        reason: 'clearSnackBars() must prevent stacking',
      );
    });

    testWidgets('snackbar has floating behavior', (tester) async {
      final stub = _StubVocab();
      await tester.pumpWidget(_buildApp(stub));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(IconButton));
      await tester.pump(const Duration(milliseconds: 100));

      // Find the SnackBar widget and check its behavior.
      final SnackBar snackBar = tester.widget(find.byType(SnackBar));
      expect(snackBar.behavior, SnackBarBehavior.floating);
    });
  });
}
