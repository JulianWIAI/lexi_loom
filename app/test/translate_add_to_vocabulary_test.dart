/// Widget tests for saving translations into the vocabulary trainer.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/data/lemma_repository_provider.dart';
import 'package:lexi_loom/features/translate/translate_screen.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';
import 'package:lexi_loom/services/language_identification_service.dart';
import 'package:lexi_loom/services/language_identification_service_provider.dart';
import 'package:lexi_loom/services/tts_provider.dart';
import 'package:lexi_loom/services/translation_service_provider.dart';

import 'fixtures/fake_tts_service.dart';
import 'fixtures/fake_translation_service.dart';
import 'fixtures/fake_user_repositories.dart';

Future<void> _pumpTranslate(
  WidgetTester tester, {
  required FakeTranslationService translationService,
  required FakeVocabListRepository listRepository,
  LanguageIdentificationService? languageIdentifier,
}) async {
  SharedPreferences.setMockInitialValues({
    kPrefJapaneseDisplay: kJapaneseDisplayKanaKanji,
  });
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        vocabListRepositoryTestOverride(listRepository),
        ttsProvider.overrideWithValue(FakeTtsService()),
        translationServiceProvider.overrideWithValue(translationService),
        languageIdentificationServiceProvider.overrideWithValue(
          languageIdentifier,
        ),
        headwordReadingProvider((text: '猫', langCode: 'ja'))
            .overrideWith((ref) async => 'ねこ'),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TranslateScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle(const Duration(seconds: 3));
}

Future<void> _selectLanguage(
  WidgetTester tester, {
  required String pickerKey,
  required String searchText,
  required String languageName,
}) async {
  await tester.tap(find.byKey(ValueKey<String>(pickerKey)));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.byKey(const ValueKey<String>('language-picker-search')),
    searchText,
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text(languageName).last);
  await tester.pumpAndSettle();
}

Future<void> _translateText(
  WidgetTester tester,
  String text, {
  bool waitForDetection = false,
}) async {
  await tester.enterText(find.byType(TextField).first, text);
  await tester.pump(
    waitForDetection ? const Duration(milliseconds: 400) : Duration.zero,
  );
  if (waitForDetection) {
    await tester.pumpAndSettle(const Duration(seconds: 3));
  }
  tester.testTextInput.hide();
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
  await tester.pumpAndSettle(const Duration(seconds: 3));
  tester.testTextInput.hide();
  await tester.pumpAndSettle();
}

Future<void> _selectAutoDetectSource(WidgetTester tester) async {
  await tester.tap(
    find.byKey(const ValueKey<String>('language-picker-source')),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Auto-detect').last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('saves Japanese output to the target vocabulary by default', (
    tester,
  ) async {
    final FakeVocabListRepository lists = FakeVocabListRepository();
    final FakeTranslationService translationService = FakeTranslationService(
      translationResult: '猫',
    );
    await _pumpTranslate(
      tester,
      translationService: translationService,
      listRepository: lists,
    );
    await _selectLanguage(
      tester,
      pickerKey: 'language-picker-target',
      searchText: 'ja',
      languageName: '日本語',
    );
    await _translateText(tester, 'hello');

    expect(find.text('猫'), findsOneWidget);
    expect(find.text('ねこ'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey<String>('translate-add-to-vocabulary')),
    );
    await tester.pumpAndSettle();

    expect(lists.translationSaves, [
      (
        sourceLanguage: 'en',
        targetLanguage: 'ja',
        entryLanguage: 'ja',
        headwordText: '猫',
        englishGloss: 'hello',
      ),
    ]);
    expect(translationService.lastTo, 'ja');
  });

  testWidgets('allows saving the source side into its language vocabulary', (
    tester,
  ) async {
    final FakeVocabListRepository lists = FakeVocabListRepository();
    await _pumpTranslate(
      tester,
      translationService: FakeTranslationService(translationResult: '猫'),
      listRepository: lists,
    );
    await _selectLanguage(
      tester,
      pickerKey: 'language-picker-target',
      searchText: 'ja',
      languageName: '日本語',
    );
    await _translateText(tester, 'hello');
    await tester.tap(
      find.byKey(const ValueKey<String>('translate-vocab-options')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Source language: English'));
    await tester.pumpAndSettle();

    expect(lists.translationSaves, [
      (
        sourceLanguage: 'en',
        targetLanguage: 'ja',
        entryLanguage: 'en',
        headwordText: 'hello',
        englishGloss: '猫',
      ),
    ]);
  });

  testWidgets(
    'saves auto-detected German translations into separate target lists',
    (tester) async {
      final FakeVocabListRepository lists = FakeVocabListRepository();
      final LanguageIdentificationService identifier =
          LanguageIdentificationService.forTesting(
            identifyPossibleLanguages: (String text) async => [
              (languageTag: 'de', confidence: 0.97),
            ],
          );
      addTearDown(identifier.close);
      await _pumpTranslate(
        tester,
        translationService: FakeTranslationService(translationResult: 'word'),
        listRepository: lists,
        languageIdentifier: identifier,
      );
      await _selectAutoDetectSource(tester);
      await _selectLanguage(
        tester,
        pickerKey: 'language-picker-target',
        searchText: 'es',
        languageName: 'Español',
      );
      await _translateText(tester, 'hallo', waitForDetection: true);
      await tester.tap(
        find.byKey(const ValueKey<String>('translate-add-to-vocabulary')),
      );
      await tester.pumpAndSettle();
      ScaffoldMessenger.of(tester.element(find.byType(TranslateScreen)))
          .clearSnackBars();
      await tester.pumpAndSettle();

      await _selectLanguage(
        tester,
        pickerKey: 'language-picker-target',
        searchText: 'en',
        languageName: 'English',
      );
      await _translateText(tester, 'guten Morgen');
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('translate-add-to-vocabulary')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('translate-add-to-vocabulary')),
      );
      await tester.pumpAndSettle();

      expect(
        lists.translationSaves.map(
          (save) => (save.sourceLanguage, save.targetLanguage),
        ),
        [('de', 'es'), ('de', 'en')],
      );
      expect(
        (await lists.watchLists().first)
            .map((list) => (list.sourceLanguage, list.language))
            .toSet(),
        {('de', 'es'), ('de', 'en')},
      );
    },
  );
}
