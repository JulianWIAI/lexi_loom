/// Widget tests for responsive translation-history script display.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/core/kana_to_romaji.dart';
import 'package:lexi_loom/data/headword_romanization_provider.dart';
import 'package:lexi_loom/data/lemma_repository_provider.dart';
import 'package:lexi_loom/data/models/translation_entry.dart';
import 'package:lexi_loom/data/repositories/sqlite_lemma_repository.dart';
import 'package:lexi_loom/data/script_display_provider.dart';
import 'package:lexi_loom/features/translate/translation_history_card.dart';

void main() {
  testWidgets('history cards apply all display modes to both language sides', (
    tester,
  ) async {
    final List<TranslationEntry> entries = [
      TranslationEntry(
        sourceText: '東京',
        translatedText: '你好',
        fromLang: 'ja',
        toLang: 'zh',
        timestamp: DateTime(2026, 1, 1),
      ),
      TranslationEntry(
        sourceText: '再见',
        translatedText: '안녕',
        fromLang: 'zh',
        toLang: 'ko',
        timestamp: DateTime(2026, 1, 2),
      ),
      TranslationEntry(
        sourceText: '감사합니다',
        translatedText: 'cảm ơn',
        fromLang: 'ko',
        toLang: 'vi',
        timestamp: DateTime(2026, 1, 3),
      ),
      TranslationEntry(
        sourceText: 'xin chào',
        translatedText: 'привет',
        fromLang: 'vi',
        toLang: 'ru',
        timestamp: DateTime(2026, 1, 4),
      ),
      TranslationEntry(
        sourceText: 'дом',
        translatedText: 'ありがとう',
        fromLang: 'ru',
        toLang: 'ja',
        timestamp: DateTime(2026, 1, 5),
      ),
    ];
    const Map<String, String> romanizations = {
      '你好': 'nǐ hǎo',
      '再见': 'zàijiàn',
      '안녕': 'annyeong',
      '감사합니다': 'gamsahamnida',
      'cảm ơn': 'cam on',
      'xin chào': 'xin chao',
      'привет': 'privet',
      'дом': 'dom',
    };
    const Map<String, String> readings = {'東京': 'とうきょう', 'ありがとう': 'ありがとう'};

    final overrides = [
      for (final TranslationEntry entry in entries)
        for (final (String text, String lang) in [
          (entry.sourceText, entry.fromLang),
          (entry.translatedText, entry.toLang),
        ]) ...[
          headwordRomanizationProvider((text: text, langCode: lang))
              .overrideWith((ref) async => romanizations[text]),
          if (lang == 'ja')
            headwordReadingProvider((text: text, langCode: lang))
                .overrideWith((ref) async => readings[text]),
        ],
    ];
    SharedPreferences.setMockInitialValues({});
    final ProviderContainer container = ProviderContainer(overrides: overrides);
    addTearDown(container.dispose);
    await container.read(scriptDisplayProvider.future);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  for (final TranslationEntry entry in entries)
                    TranslationHistoryCard(entry: entry),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final String mode in [
      kScriptDisplayNative,
      kScriptDisplayLatin,
      kScriptDisplayBoth,
    ]) {
      await container.read(scriptDisplayProvider.notifier).set(mode);
      await tester.pumpAndSettle();

      for (final TranslationEntry entry in entries) {
        final String sourceLatin =
            romanizations[entry.sourceText] ??
            kanaToRomaji(readings[entry.sourceText]!);
        final String targetLatin =
            romanizations[entry.translatedText] ??
            kanaToRomaji(readings[entry.translatedText]!);
        final List<String> nativeTexts = [
          entry.sourceText,
          entry.translatedText,
        ];
        final List<String> latinTexts = [sourceLatin, targetLatin];

        if (mode == kScriptDisplayNative) {
          for (final String text in nativeTexts) {
            expect(find.text(text), findsOneWidget);
          }
          for (final String text in latinTexts) {
            expect(find.text(text), findsNothing);
          }
        } else if (mode == kScriptDisplayLatin) {
          for (final String text in latinTexts) {
            expect(find.text(text), findsOneWidget);
          }
          for (final String text in nativeTexts) {
            expect(find.text(text), findsNothing);
          }
        } else {
          for (final String text in nativeTexts) {
            expect(find.text(text), findsOneWidget);
          }
          for (final String text in latinTexts) {
            expect(find.text(text), findsOneWidget);
          }
        }
      }

      if (mode == kScriptDisplayBoth) {
        expect(
          find.byKey(const ValueKey('translation-history-stacked')),
          findsNWidgets(entries.length),
        );
      } else {
        expect(
          find.byKey(const ValueKey('translation-history-horizontal')),
          findsNWidgets(entries.length),
        );
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('long text stacks at narrow widths without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final TranslationEntry entry = TranslationEntry(
      sourceText: 'xin chào mừng bạn đến với thế giới',
      translatedText: 'достопримечательность',
      fromLang: 'vi',
      toLang: 'ru',
      timestamp: DateTime(2026, 1, 1),
    );
    SharedPreferences.setMockInitialValues({
      kPrefScriptDisplay: kScriptDisplayLatin,
    });
    final ProviderContainer container = ProviderContainer(
      overrides: [
        headwordRomanizationProvider((
          text: entry.sourceText,
          langCode: entry.fromLang,
        )).overrideWith((ref) async => 'xin chao mung ban den voi the gioi'),
        headwordRomanizationProvider((
          text: entry.translatedText,
          langCode: entry.toLang,
        )).overrideWith((ref) async => 'dostoprimechatelnost'),
      ],
    );
    addTearDown(container.dispose);
    await container.read(scriptDisplayProvider.future);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: EdgeInsets.all(8),
              child: TranslationHistoryCard(entry: entry),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('translation-history-stacked')),
      findsOneWidget,
    );
    expect(find.text('xin chao mung ban den voi the gioi'), findsOneWidget);
    expect(find.text('dostoprimechatelnost'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Latin mode transliterates Russian when no pack reading exists', (
    tester,
  ) async {
    final TranslationEntry entry = TranslationEntry(
      sourceText: 'пока',
      translatedText: 'goodbye',
      fromLang: 'ru',
      toLang: 'en',
      timestamp: DateTime(2026, 1, 1),
    );
    SharedPreferences.setMockInitialValues({
      kPrefScriptDisplay: kScriptDisplayLatin,
    });
    final ProviderContainer container = ProviderContainer(
      overrides: [
        lemmaRepositoryProvider('ru').overrideWithValue(null),
        lemmaRepositoryProvider('en').overrideWithValue(null),
      ],
    );
    addTearDown(container.dispose);
    await container.read(scriptDisplayProvider.future);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(body: TranslationHistoryCard(entry: entry)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('poka'), findsOneWidget);
    expect(find.text('пока'), findsNothing);
    expect(find.text('goodbye'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Russian history resolves case and stress marks in every mode', (
    tester,
  ) async {
    final Database database = sqlite3.openInMemory();
    addTearDown(database.close);
    // Create only the lemma columns used by the romanization provider.
    database.execute('''
      CREATE TABLE lemma(
        id INTEGER PRIMARY KEY,
        text TEXT NOT NULL,
        text_unaccented TEXT NOT NULL,
        romaji TEXT,
        pos TEXT,
        freq_rank INTEGER
      )
    ''');
    // Seed one Russian headword with the stored Latin reading.
    database.execute('''
      INSERT INTO lemma(text, text_unaccented, romaji, pos, freq_rank)
      VALUES('привет', 'привет', 'privet', 'noun', 1)
    ''');
    const String native = 'ПРИВЕ\u0301Т';
    final TranslationEntry entry = TranslationEntry(
      sourceText: 'hello',
      translatedText: native,
      fromLang: 'en',
      toLang: 'ru',
      timestamp: DateTime(2026, 1, 1),
    );
    final ProviderContainer container = ProviderContainer(
      overrides: [
        lemmaRepositoryProvider('ru').overrideWithValue(
          SqliteLemmaRepository(database, languageCode: 'ru'),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(scriptDisplayProvider.future);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(body: TranslationHistoryCard(entry: entry)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final String mode in [
      kScriptDisplayNative,
      kScriptDisplayLatin,
      kScriptDisplayBoth,
    ]) {
      await container.read(scriptDisplayProvider.notifier).set(mode);
      await tester.pumpAndSettle();

      if (mode == kScriptDisplayNative) {
        expect(find.text(native), findsOneWidget);
        expect(find.text('privet'), findsNothing);
      } else if (mode == kScriptDisplayLatin) {
        expect(find.text('privet'), findsOneWidget);
        expect(find.text(native), findsNothing);
      } else {
        expect(find.text(native), findsOneWidget);
        expect(find.text('privet'), findsOneWidget);
      }
    }
    expect(tester.takeException(), isNull);
  });
}
