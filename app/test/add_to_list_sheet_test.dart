/// Widget tests for AddToListSheet.
///
/// Verifies:
///   1. The sheet renders the title and "Done" button.
///   2. When lists exist a checkbox row appears per list.
///   3. The "New list" tile is always present.
///   4. Tapping "Done" dismisses the sheet.
///   5. Tapping the close icon dismisses the sheet.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lexi_loom/features/vocab/add_to_list_sheet.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';

import 'fixtures/fake_user_repositories.dart';

// ---------------------------------------------------------------------------
// App builder
// ---------------------------------------------------------------------------

Widget _buildApp({
  List<int> entryIds = const [1],
  FakeVocabListRepository? listRepo,
}) {
  SharedPreferences.setMockInitialValues({});
  final repo = listRepo ?? FakeVocabListRepository();
  return ProviderScope(
    overrides: [
      vocabListRepositoryTestOverride(repo),
    ],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (ctx) => ElevatedButton(
            onPressed: () => showModalBottomSheet<void>(
              context: ctx,
              isScrollControlled: true,
              builder: (_) => AddToListSheet(entryIds: entryIds),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('AddToListSheet', () {
    testWidgets('renders title, New list tile, and Done button', (tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Add to list'), findsOneWidget);
      expect(find.text('New list'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
    });

    testWidgets('shows a checkbox row for each existing list', (tester) async {
      final repo = FakeVocabListRepository();
      await repo.createList('Travel', 'de');
      await repo.createList('Finance', 'de');

      await tester.pumpWidget(_buildApp(listRepo: repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Travel'), findsOneWidget);
      expect(find.text('Finance'), findsOneWidget);
      // Two CheckboxListTile widgets â€” one per list.
      expect(find.byType(CheckboxListTile), findsNWidgets(2));
    });

    testWidgets('Done button dismisses the sheet', (tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(find.text('Done'), findsNothing);
      expect(find.text('Open'), findsOneWidget);
    });

    testWidgets('close icon dismisses the sheet', (tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      expect(find.text('Add to list'), findsNothing);
      expect(find.text('Open'), findsOneWidget);
    });
  });
}
