/// Widget tests for custom vocabulary card validation and keyboard layout.
///
/// Architecture position: test layer.
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/data/repositories/drift_vocab_list_repository.dart';
import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/data/user_database_provider.dart';
import 'package:lexi_loom/features/learn/custom_vocab_card_sheet.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';

/// Runs custom vocabulary card form, persistence, and keyboard tests.
void main() {
  late UserDatabase db;
  late DriftVocabListRepository repository;

  setUp(() {
    db = UserDatabase.forTesting(NativeDatabase.memory());
    repository = DriftVocabListRepository(db);
  });

  tearDown(() async => db.close());

  testWidgets('validates required fields and saves all custom card details', (
    WidgetTester tester,
  ) async {
    await _pumpHost(tester, db: db, repository: repository);
    await tester.tap(find.byKey(const ValueKey<String>('open-card-form')));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<DropdownButtonFormField<String>>(
            _languageDropdown('custom-card-source-language'),
          )
          .initialValue,
      'de',
    );
    expect(
      tester
          .widget<DropdownButtonFormField<String>>(
            _languageDropdown('custom-card-target-language'),
          )
          .initialValue,
      'es',
    );

    await _scrollToBottom(tester);
    await tester.tap(find.byKey(const ValueKey<String>('custom-card-save')));
    await tester.pumpAndSettle();
    expect(find.text('This field is required.'), findsNWidgets(2));

    await _enterText(tester, 'custom-card-source-word', 'die Katze');
    await _enterText(tester, 'custom-card-target-word', 'gato');
    await _enterText(tester, 'custom-card-category', 'Animals');
    await _enterText(
      tester,
      'custom-card-definition',
      'A small domesticated feline.',
    );
    await _enterText(tester, 'custom-card-word-type', 'Noun');
    await _enterText(tester, 'custom-card-example-sentence', 'El gato duerme.');
    final Finder saveButton = find.byKey(
      const ValueKey<String>('custom-card-save'),
    );
    await _scrollToBottom(tester);
    await tester.tap(saveButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final VocabList savedList = await db.select(db.vocabLists).getSingle();
    final VocabEntry savedEntry = await db.select(db.vocabEntries).getSingle();
    expect(savedList.name, '→ Español');
    expect(savedList.sourceLanguage, 'de');
    expect(savedList.language, 'es');
    expect(savedEntry.language, 'es');
    expect(savedEntry.headwordText, 'gato');
    expect(savedEntry.englishGloss, 'die Katze');
    expect(savedEntry.categoryName, 'Animals');
    expect(savedEntry.senseDefinition, 'A small domesticated feline.');
    expect(savedEntry.wordType, 'Noun');
    expect(savedEntry.exampleSentence, 'El gato duerme.');
  });

  testWidgets('changing source to target keeps the pair languages distinct', (
    WidgetTester tester,
  ) async {
    await _pumpHost(tester, db: db, repository: repository);
    await tester.tap(find.byKey(const ValueKey<String>('open-card-form')));
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey<String>('custom-card-source-language')),
        matching: find.byType(DropdownButton<String>),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Español').last);
    await tester.pumpAndSettle();

    final FormFieldState<String> sourceState = tester
        .state<FormFieldState<String>>(
          _languageDropdown('custom-card-source-language'),
        );
    final FormFieldState<String> targetState = tester
        .state<FormFieldState<String>>(
          _languageDropdown('custom-card-target-language'),
        );
    expect(sourceState.value, 'es');
    expect(targetState.value, isNot('es'));
  });

  testWidgets('keeps the focused field and save action above keyboard insets', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pumpHost(tester, db: db, repository: repository);
    await tester.tap(find.byKey(const ValueKey<String>('open-card-form')));
    await tester.pumpAndSettle();

    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(SingleChildScrollView).last,
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    final Finder sourceWord = find.byKey(
      const ValueKey<String>('custom-card-source-word'),
    );
    expect(sourceWord, findsOneWidget);
    await tester.ensureVisible(sourceWord);
    await tester.pumpAndSettle();
    await tester.tap(sourceWord);
    await tester.pump();

    const double keyboardTop = 480 - 280;
    final Rect fieldRect = tester.getRect(sourceWord);
    final Finder saveButton = find.byKey(
      const ValueKey<String>('custom-card-save'),
    );
    await tester.ensureVisible(saveButton);
    await tester.pump();
    final Rect saveRect = tester.getRect(saveButton);
    expect(fieldRect.top, greaterThanOrEqualTo(0));
    expect(fieldRect.bottom, lessThanOrEqualTo(keyboardTop));
    expect(saveRect.bottom, lessThanOrEqualTo(keyboardTop));
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpHost(
  WidgetTester tester, {
  required UserDatabase db,
  required DriftVocabListRepository repository,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        userDatabaseProvider.overrideWithValue(db),
        vocabListRepositoryProvider.overrideWithValue(repository),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) => Center(
              child: FilledButton(
                key: const ValueKey<String>('open-card-form'),
                onPressed: () => showModalBottomSheet<bool>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  builder: (BuildContext sheetContext) => AnimatedPadding(
                    padding: EdgeInsets.only(
                      bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
                    ),
                    duration: const Duration(milliseconds: 150),
                    curve: Curves.easeOut,
                    child: const CustomVocabCardSheet(
                      initialSourceLanguage: 'de',
                      initialTargetLanguage: 'es',
                    ),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _languageDropdown(String key) => find.descendant(
  of: find.byKey(ValueKey<String>(key)),
  matching: find.byType(DropdownButtonFormField<String>),
);

Future<void> _enterText(WidgetTester tester, String key, String value) async {
  final Finder editableText = find.descendant(
    of: find.byKey(ValueKey<String>(key)),
    matching: find.byType(EditableText),
  );
  await tester.enterText(editableText, value);
  await tester.pump();
}

Future<void> _scrollToBottom(WidgetTester tester) async {
  await tester.drag(
    find.byType(SingleChildScrollView).last,
    const Offset(0, -500),
  );
  await tester.pump(const Duration(milliseconds: 500));
}
