/// Widget test proving learning-path lists appear under Guided Lists.
///
/// The test uses in-memory fixture packs and repository fakes.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/data/pack_manager.dart';
import 'package:lexi_loom/data/pack_manager_provider.dart';
import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/features/learn/learn_screen.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';

import 'fixtures/db_builder.dart';
import 'fixtures/fake_user_repositories.dart';
import 'fixtures/stub_pack_manager.dart';

void main() {
  testWidgets('path-sourced lists are shown in Guided Lists', (tester) async {
    SharedPreferences.setMockInitialValues({kPrefDictLanguage: 'en'});
    final Database baseDb = DbBuilder.buildFromFixture('base');
    addTearDown(baseDb.close);
    final PackManager packManager = PackManager.forTest(
      baseDb: baseDb,
      packDbs: const {},
      availableLanguages: const [],
    );
    final FakeVocabListRepository listRepository = FakeVocabListRepository()
      ..addList(
        VocabList(
          id: 1,
          name: 'Basics',
          language: 'en',
          sourceLanguage: null,
          color: null,
          source: 'path',
          createdAt: DateTime(2026, 1, 1),
        ),
      );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          packManagerProvider.overrideWith(
            () => StubPackManagerNotifier(packManager),
          ),
          vocabRepositoryTestOverride(
            onAdd: (language, headwordText, englishGloss) async {},
          ),
          vocabListRepositoryTestOverride(listRepository),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: LearnScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 5));

    expect(find.text('Guided Lists'), findsOneWidget);
    expect(find.text('Basics'), findsOneWidget);
    expect(find.text('My Lists'), findsNothing);
  });

  testWidgets('translation lists group by source and preselect separately', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({kPrefDictLanguage: 'en'});
    final Database baseDb = DbBuilder.buildFromFixture('base');
    addTearDown(baseDb.close);
    final PackManager packManager = PackManager.forTest(
      baseDb: baseDb,
      packDbs: const {},
      availableLanguages: const [],
    );
    final FakeVocabListRepository listRepository = FakeVocabListRepository()
      ..addList(
        VocabList(
          id: 1,
          name: '→ Español',
          language: 'es',
          sourceLanguage: 'de',
          color: null,
          source: 'translation',
          createdAt: DateTime(2026, 1, 1),
        ),
      )
      ..addList(
        VocabList(
          id: 2,
          name: '→ English',
          language: 'en',
          sourceLanguage: 'de',
          color: null,
          source: 'translation',
          createdAt: DateTime(2026, 1, 2),
        ),
      );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          packManagerProvider.overrideWith(
            () => StubPackManagerNotifier(packManager),
          ),
          vocabRepositoryTestOverride(
            onAdd: (language, headwordText, englishGloss) async {},
          ),
          vocabListRepositoryTestOverride(listRepository),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: LearnScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 5));

    expect(find.text('Translation Lists'), findsOneWidget);
    expect(find.text('New card'), findsOneWidget);
    expect(find.text('Deutsch'), findsOneWidget);
    expect(find.text('→ Español'), findsOneWidget);
    expect(find.text('→ English'), findsOneWidget);

    final Finder addCardButton = find.byIcon(Icons.add_card_outlined).last;
    await tester.ensureVisible(addCardButton);
    await tester.pumpAndSettle();
    await tester.tap(addCardButton);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<DropdownButtonFormField<String>>(
            find.descendant(
              of: find.byKey(
                const ValueKey<String>('custom-card-source-language'),
              ),
              matching: find.byType(DropdownButtonFormField<String>),
            ),
          )
          .initialValue,
      'de',
    );
    expect(
      tester
          .widget<DropdownButtonFormField<String>>(
            find.descendant(
              of: find.byKey(
                const ValueKey<String>('custom-card-target-language'),
              ),
              matching: find.byType(DropdownButtonFormField<String>),
            ),
          )
          .initialValue,
      'es',
    );
    Navigator.of(tester.element(find.text('Create custom card'))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('→ Español'));
    await tester.pumpAndSettle();
    final Finder spanishChip = find.ancestor(
      of: find.text('Deutsch → Español').last,
      matching: find.byType(ChoiceChip),
    );
    expect(tester.widget<ChoiceChip>(spanishChip).selected, isTrue);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    await tester.tap(find.text('→ English'));
    await tester.pumpAndSettle();
    final Finder englishChip = find.ancestor(
      of: find.text('Deutsch → English').last,
      matching: find.byType(ChoiceChip),
    );
    expect(tester.widget<ChoiceChip>(englishChip).selected, isTrue);
  });
}
