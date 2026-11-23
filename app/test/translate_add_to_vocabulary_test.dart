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
import 'package:lexi_loom/services/tts_provider.dart';
import 'package:lexi_loom/services/translation_service_provider.dart';

import 'fixtures/fake_tts_service.dart';
import 'fixtures/fake_translation_service.dart';
import 'fixtures/fake_user_repositories.dart';

Future<void> _pumpTranslate(
  WidgetTester tester, {
  required FakeTranslationService translationService,
  required Future<void> Function(
    String language,
    String headwordText,
    String englishGloss,
  )
  onVocabAdd,
}) async {
  SharedPreferences.setMockInitialValues({
    kPrefJapaneseDisplay: kJapaneseDisplayKanaKanji,
  });
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        vocabRepositoryTestOverride(onAdd: onVocabAdd),
        ttsProvider.overrideWithValue(FakeTtsService()),
        translationServiceProvider.overrideWithValue(translationService),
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

Future<void> _selectJapaneseTarget(WidgetTester tester) async {
  await tester.tap(
    find.byKey(const ValueKey<String>('language-picker-target')),
  );
  await tester.pumpAndSettle();
  await tester.enterText(
    find.byKey(const ValueKey<String>('language-picker-search')),
    'ja',
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('日本語'));
  await tester.pumpAndSettle();
}

Future<void> _translateHello(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField).first, 'hello');
  await tester.pump();
  await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
  await tester.pumpAndSettle(const Duration(seconds: 3));
}

void main() {
  testWidgets('saves Japanese output to the target vocabulary by default', (
    tester,
  ) async {
    final List<({String language, String headwordText, String englishGloss})>
    savedEntries = [];
    final FakeTranslationService translationService = FakeTranslationService(
      translationResult: '猫',
    );
    await _pumpTranslate(
      tester,
      translationService: translationService,
      onVocabAdd: (language, headwordText, englishGloss) async {
        savedEntries.add((
          language: language,
          headwordText: headwordText,
          englishGloss: englishGloss,
        ));
      },
    );
    await _selectJapaneseTarget(tester);
    await _translateHello(tester);

    expect(find.text('猫'), findsOneWidget);
    expect(find.text('ねこ'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey<String>('translate-add-to-vocabulary')),
    );
    await tester.pumpAndSettle();

    expect(savedEntries, [
      (language: 'ja', headwordText: '猫', englishGloss: 'hello'),
    ]);
    expect(translationService.lastTo, 'ja');
  });

  testWidgets('allows saving the source side into its language vocabulary', (
    tester,
  ) async {
    final List<({String language, String headwordText, String englishGloss})>
    savedEntries = [];
    await _pumpTranslate(
      tester,
      translationService: FakeTranslationService(translationResult: '猫'),
      onVocabAdd: (language, headwordText, englishGloss) async {
        savedEntries.add((
          language: language,
          headwordText: headwordText,
          englishGloss: englishGloss,
        ));
      },
    );
    await _selectJapaneseTarget(tester);
    await _translateHello(tester);
    await tester.tap(
      find.byKey(const ValueKey<String>('translate-vocab-options')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Source language: English'));
    await tester.pumpAndSettle();

    expect(savedEntries, [
      (language: 'en', headwordText: 'hello', englishGloss: '猫'),
    ]);
  });
}
