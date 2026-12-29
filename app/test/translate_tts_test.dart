/// Widget tests for the Translate screen speech controls (Round 8 Item 3).
///
/// Tests verified:
///   T1 — Source speaker calls TTS with the source language.
///   T2 — Target speaker calls TTS with the target language.
///   T3 — Source speaker is disabled when TTS has no voice for the source lang.
///   T4 — Target speaker is disabled when TTS has no voice for the target lang.
///   T5 — TTS is stopped when the screen is disposed (navigating away).
///   T6 — Online speech setting defaults to OFF (mic disabled without Vosk).
///
/// Provider overrides: [ttsProvider] is replaced by [FakeTtsService] and
/// [translationServiceProvider] by [FakeTranslationService] so no platform
/// channels are needed.
///
/// Architecture position: test layer — not part of the production build.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/data/headword_romanization_provider.dart';
import 'package:lexi_loom/data/lemma_repository_provider.dart';
import 'package:lexi_loom/data/repositories/sqlite_lemma_repository.dart';
import 'package:lexi_loom/features/translate/translate_screen.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';
import 'package:lexi_loom/services/language_identification_service.dart';
import 'package:lexi_loom/services/language_identification_service_provider.dart';
import 'package:lexi_loom/services/tts_provider.dart';
import 'package:lexi_loom/services/translation_service_provider.dart';

import 'fixtures/fake_tts_service.dart';
import 'fixtures/fake_translation_service.dart';

// ── Helpers ───────────────────────────────────────────────────────────────────

/// Pumps [TranslateScreen] with [fakeTts] and [fakeSvc] injected as overrides.
///
/// [availableLanguages] flows through [FakeTtsService] — null means all
/// languages have voices; a set restricts availability.
Future<FakeTtsService> _pumpTranslate(
  WidgetTester tester, {
  Set<String>? availableLanguages,
  FakeTranslationService? translationService,
  LanguageIdentificationService? languageIdentificationService,
  String? japaneseDisplayMode,
  String? scriptDisplayMode,
  SqliteLemmaRepository? russianRepository,
}) async {
  final Map<String, Object> initialValues = {};
  if (japaneseDisplayMode != null) {
    initialValues[kPrefJapaneseDisplay] = japaneseDisplayMode;
  }
  if (scriptDisplayMode != null) {
    initialValues[kPrefScriptDisplay] = scriptDisplayMode;
  }
  SharedPreferences.setMockInitialValues(initialValues);
  final FakeTtsService tts = FakeTtsService(
    availableLanguages: availableLanguages,
  );
  final FakeTranslationService svc =
      translationService ?? FakeTranslationService();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ttsProvider.overrideWithValue(tts),
        translationServiceProvider.overrideWithValue(svc),
        languageIdentificationServiceProvider.overrideWithValue(
          languageIdentificationService,
        ),
        if (russianRepository != null)
          lemmaRepositoryProvider('ru').overrideWithValue(russianRepository),
        headwordReadingProvider((text: '猫', langCode: 'ja'))
            .overrideWith((ref) async => 'ねこ'),
        headwordRomanizationProvider((text: '你好', langCode: 'zh'))
            .overrideWith((ref) async => 'nǐ hǎo'),
        headwordRomanizationProvider((text: '안녕하세요', langCode: 'ko'))
            .overrideWith((ref) async => 'annyeonghaseyo'),
        headwordRomanizationProvider((text: 'xin chào', langCode: 'vi'))
            .overrideWith((ref) async => 'xin chao'),
        headwordRomanizationProvider((text: 'привет', langCode: 'ru'))
            .overrideWith((ref) async => 'privet'),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TranslateScreen(),
      ),
    ),
  );

  // Wait for initState post-frame callbacks (voice check, model check, STT probe).
  await tester.pumpAndSettle(const Duration(seconds: 3));
  return tts;
}

// ── Tests ─────────────────────────────────────────────────────────────────────

void main() {
  // ── T1/T2: Right TTS language per button ──────────────────────────────────

  group('T1/T2 — speaker buttons use the correct language', () {
    testWidgets('source speaker speaks in the source language (en)', (
      tester,
    ) async {
      final FakeTtsService tts = await _pumpTranslate(tester);

      // Type some text into the source field.
      await tester.enterText(find.byType(TextField), 'Hello world');
      await tester.pump();

      // The source speaker button is the first volume_up icon (before Translate).
      // Tap the first volume_up button.
      final Finder volumeIcons = find.byIcon(Icons.volume_up_outlined);
      expect(volumeIcons, findsWidgets);
      await tester.tap(volumeIcons.first);
      await tester.pump();

      expect(tts.lastLang, 'en');
      expect(tts.lastText, 'Hello world');
    });

    testWidgets('target speaker speaks in the target language (de)', (
      tester,
    ) async {
      final FakeTtsService tts = await _pumpTranslate(tester);

      // Type text and trigger translation so the output section appears.
      await tester.enterText(find.byType(TextField), 'Hello');
      await tester.pump();

      // Tap Translate button.
      await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      // Output is 'translated:Hello'; the target speaker is now visible.
      final Finder volumeIcons = find.byIcon(Icons.volume_up_outlined);
      expect(volumeIcons, findsAtLeastNWidgets(2));

      // The second volume_up button is the target (output) speaker.
      await tester.tap(volumeIcons.at(1));
      await tester.pump();

      expect(tts.lastLang, 'de');
    });

    testWidgets('slow speech toggle exposes its active state and rate', (
      tester,
    ) async {
      final FakeTtsService tts = await _pumpTranslate(tester);
      await tester.enterText(find.byType(TextField), 'Hello');
      await tester.pump();

      await tester.tap(
        find.byKey(const ValueKey<String>('translate-slow-speed-source')),
      );
      await tester.pumpAndSettle();
      final IconButton selected = tester.widget<IconButton>(
        find.byKey(const ValueKey<String>('translate-slow-speed-source')),
      );
      expect(selected.isSelected, isTrue);
      expect(find.byTooltip('Slow speech on'), findsWidgets);

      await tester.tap(find.byIcon(Icons.volume_up_outlined).first);
      await tester.pump();
      expect(tts.lastRate, kTranslateSlowTtsRate);
    });

    testWidgets('result menu can clear only the current output', (
      tester,
    ) async {
      await _pumpTranslate(tester);
      await tester.enterText(find.byType(TextField), 'Hello');
      await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
      await tester.pumpAndSettle(const Duration(seconds: 3));
      expect(find.text('translated:Hello'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('translation-result-actions')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Copy'), findsOneWidget);
      expect(find.text('Reverse languages'), findsOneWidget);
      await tester.tap(find.text('Clear result'));
      await tester.pumpAndSettle();

      expect(find.text('translated:Hello'), findsNothing);
      expect(find.text('Hello'), findsOneWidget);
    });

    testWidgets('header script pill changes output mode without clearing it', (
      tester,
    ) async {
      await _pumpTranslate(
        tester,
        translationService: FakeTranslationService(translationResult: '你好'),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('language-picker-target')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('language-picker-search')),
        'zh',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('中文').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'hello');
      await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
      await tester.pumpAndSettle(const Duration(seconds: 3));
      expect(find.text('你好'), findsOneWidget);

      await tester.tap(find.byTooltip('Change script display'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Latin').last);
      await tester.pumpAndSettle();

      expect(find.text('nǐ hǎo'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller?.text,
        'hello',
      );
      expect(
        find.byKey(const ValueKey<String>('translation-result-actions')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });

  // ── T3/T4: Missing voice disables speaker button ───────────────────────────

  group('T3/T4 — missing voice disables the speaker button', () {
    testWidgets('source speaker is disabled when source voice is missing', (
      tester,
    ) async {
      // Provide TTS with no voices for 'en' — source lang defaults to 'en'.
      await _pumpTranslate(tester, availableLanguages: {'de'});

      // The source speaker should be disabled (onPressed == null).
      // Find the IconButton containing Icons.volume_up_outlined.
      final Finder sourceBtn = find.ancestor(
        of: find.byIcon(Icons.volume_up_outlined).first,
        matching: find.byType(IconButton),
      );
      final IconButton btn = tester.widget<IconButton>(sourceBtn.first);
      expect(
        btn.onPressed,
        isNull,
        reason: 'source speaker must be disabled when no en voice',
      );
    });

    testWidgets('target speaker is disabled when target voice is missing', (
      tester,
    ) async {
      // No voice for 'de' (default target). Source 'en' is available.
      final FakeTtsService tts = await _pumpTranslate(
        tester,
        availableLanguages: {'en'},
      );

      // Translate to get the output row.
      await tester.enterText(find.byType(TextField), 'Hi');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      // The second volume_up IconButton (target speaker) should be disabled.
      final List<IconButton> allVolumeBtns = tester
          .widgetList<IconButton>(
            find.ancestor(
              of: find.byIcon(Icons.volume_up_outlined),
              matching: find.byType(IconButton),
            ),
          )
          .toList();

      expect(allVolumeBtns.length, greaterThanOrEqualTo(2));
      // Target (second) speaker must be disabled.
      expect(
        allVolumeBtns[1].onPressed,
        isNull,
        reason: 'target speaker must be disabled when no de voice',
      );
      // Source (first) speaker must still be enabled (en is available).
      expect(
        allVolumeBtns[0].onPressed,
        isNotNull,
        reason: 'source speaker must be enabled when en voice is available',
      );
      // Verify speak was not called for the disabled button.
      expect(tts.speakCallCount, 0);
    });
  });

  // ── T5: Stop TTS on screen disposal ───────────────────────────────────────

  group('T5 — TTS stops when screen is disposed', () {
    testWidgets('stop() is called when TranslateScreen is removed from tree', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final FakeTtsService tts = FakeTtsService();

      // Wrap in a widget that can be toggled to remove TranslateScreen.
      final ValueNotifier<bool> showScreen = ValueNotifier(true);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ttsProvider.overrideWithValue(tts),
            translationServiceProvider.overrideWithValue(
              FakeTranslationService(),
            ),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ValueListenableBuilder<bool>(
              valueListenable: showScreen,
              builder: (_, show, _) =>
                  show ? const TranslateScreen() : const SizedBox.shrink(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle(const Duration(seconds: 3));
      expect(tts.stopped, isFalse);

      // Remove the translate screen — dispose() must call tts.stop().
      showScreen.value = false;
      await tester.pumpAndSettle();

      expect(
        tts.stopped,
        isTrue,
        reason: 'TTS must be stopped when screen disposes',
      );
    });
  });

  // ── T6: Online setting defaults to OFF ─────────────────────────────────────

  group('T6 — online speech recognition is OFF by default', () {
    testWidgets('mic button is disabled when no Vosk model and online is off', (
      tester,
    ) async {
      // Default SharedPreferences: allowOnline is not set (defaults to false).
      // No Vosk models are present (speechModelManagerProvider uses real
      // notifier, which finds no downloaded models).
      await _pumpTranslate(tester);

      // The mic button (Icons.mic_off) should be present and disabled.
      expect(find.byIcon(Icons.mic_off), findsOneWidget);
      final IconButton micBtn = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.mic_off),
          matching: find.byType(IconButton),
        ),
      );
      expect(
        micBtn.onPressed,
        isNull,
        reason: 'mic must be disabled when no Vosk and online consent is off',
      );
    });
  });

  group('Target language collision guard', () {
    testWidgets('selecting the explicit source as target swaps languages', (
      tester,
    ) async {
      await _pumpTranslate(tester);
      await _selectSourceLanguage(tester, 'Deutsch', search: 'de');

      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('language-picker-target')),
          matching: find.text('English'),
        ),
        findsOneWidget,
      );

      await _selectTargetLanguage(tester, 'Deutsch', search: 'de');

      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('language-picker-source')),
          matching: find.text('English'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('language-picker-target')),
          matching: find.text('Deutsch'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Auto-detect remains active and avoids a matching target', (
      tester,
    ) async {
      final LanguageIdentificationService identifier =
          LanguageIdentificationService.forTesting(
            identifyPossibleLanguages: (String text) async => [
              (languageTag: 'de', confidence: 0.97),
            ],
          );
      addTearDown(identifier.close);

      await _pumpTranslate(tester, languageIdentificationService: identifier);
      await _selectAutoSource(tester);
      await tester.enterText(find.byType(TextField), 'Guten Morgen');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle(const Duration(seconds: 3));
      await _selectTargetLanguage(tester, 'Deutsch', search: 'de');

      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('language-picker-source')),
          matching: find.text('Auto-detect'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('language-picker-target')),
          matching: find.text('English'),
        ),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(ActionChip, 'Detected: Deutsch'),
        findsOneWidget,
      );
    });
  });

  group('Script display in translation output', () {
    const List<({String code, String name, String native, String latin})>
    outputs = [
      (code: 'zh', name: '中文', native: '你好', latin: 'nǐ hǎo'),
      (code: 'ko', name: '한국어', native: '안녕하세요', latin: 'annyeonghaseyo'),
      (code: 'vi', name: 'Tiếng Việt', native: 'xin chào', latin: 'xin chao'),
      (code: 'ru', name: 'Русский', native: 'привет', latin: 'privet'),
    ];

    for (final output in outputs) {
      testWidgets('Both mode shows native and Latin for ${output.code}', (
        tester,
      ) async {
        await _pumpTranslate(
          tester,
          translationService: FakeTranslationService(
            translationResult: output.native,
          ),
          scriptDisplayMode: kScriptDisplayBoth,
        );
        await _selectTargetLanguage(tester, output.name, search: output.code);
        await tester.enterText(find.byType(TextField), 'hello');
        await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
        await tester.pumpAndSettle(const Duration(seconds: 3));

        expect(find.text(output.native), findsOneWidget);
        expect(find.text(output.latin), findsOneWidget);
      });
    }

    testWidgets('Latin mode displays only the exact Chinese reading', (
      tester,
    ) async {
      await _pumpTranslate(
        tester,
        translationService: FakeTranslationService(translationResult: '你好'),
        scriptDisplayMode: kScriptDisplayLatin,
      );
      await _selectTargetLanguage(tester, '中文', search: 'zh');
      await tester.enterText(find.byType(TextField), 'hello');
      await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      expect(find.text('nǐ hǎo'), findsOneWidget);
      expect(find.text('你好'), findsNothing);
    });

    testWidgets('Native mode displays only the Chinese headword', (
      tester,
    ) async {
      await _pumpTranslate(
        tester,
        translationService: FakeTranslationService(translationResult: '你好'),
        scriptDisplayMode: kScriptDisplayNative,
      );
      await _selectTargetLanguage(tester, '中文', search: 'zh');
      await tester.enterText(find.byType(TextField), 'hello');
      await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      expect(find.text('你好'), findsOneWidget);
      expect(find.text('nǐ hǎo'), findsNothing);
    });

    for (final String mode in [
      kScriptDisplayNative,
      kScriptDisplayLatin,
      kScriptDisplayBoth,
    ]) {
      testWidgets(
        'Russian output resolves case and stress marks in $mode mode',
        (tester) async {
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
            INSERT INTO lemma(
              text, text_unaccented, romaji, pos, freq_rank
            )
            VALUES('привет', 'привет', 'privet', 'noun', 1)
          ''');
          const String native = 'ПРИВЕ\u0301Т';

          await _pumpTranslate(
            tester,
            translationService: FakeTranslationService(
              translationResult: native,
            ),
            scriptDisplayMode: mode,
            russianRepository: SqliteLemmaRepository(
              database,
              languageCode: 'ru',
            ),
          );
          await _selectTargetLanguage(tester, 'Русский', search: 'ru');
          await tester.enterText(find.byType(TextField), 'hello');
          await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
          await tester.pumpAndSettle(const Duration(seconds: 3));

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
        },
      );
    }
  });

  group('Japanese Translate support', () {
    testWidgets('source selector accepts romaji and converts it to kana', (
      tester,
    ) async {
      final FakeTranslationService svc = FakeTranslationService(
        translationResult: 'cat',
      );
      await _pumpTranslate(tester, translationService: svc);

      await _selectSourceLanguage(tester, '日本語', search: 'ja');

      await tester.enterText(find.byType(TextField), 'neko');
      await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      expect(svc.lastFrom, 'ja');
      expect(svc.lastText, 'ねこ');
      expect(find.text('cat'), findsOneWidget);
    });

    testWidgets('language picker searches and shows model status', (
      tester,
    ) async {
      final FakeTranslationService service = FakeTranslationService(
        modelInstalled: false,
      );
      await _pumpTranslate(tester, translationService: service);

      await tester.tap(
        find.byKey(const ValueKey<String>('language-picker-source')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('language-picker-search')),
        'pt',
      );
      await tester.pumpAndSettle();

      expect(find.text('Português'), findsOneWidget);
      final Finder portugueseTile = find.ancestor(
        of: find.text('Português'),
        matching: find.byType(ListTile),
      );
      expect(
        find.descendant(
          of: portugueseTile,
          matching: find.text('Model needs download'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Português'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('language-picker-source')),
          matching: find.text('Português'),
        ),
        findsOneWidget,
      );
    });

    group('Automatic source-language detection', () {
      testWidgets('shows a detected-language chip after typing', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final LanguageIdentificationService identifier =
            LanguageIdentificationService.forTesting(
              identifyPossibleLanguages: (String text) async => [
                (languageTag: 'de-DE', confidence: 0.97),
              ],
            );
        addTearDown(identifier.close);

        await _pumpTranslate(tester, languageIdentificationService: identifier);
        await _selectAutoSource(tester);
        await tester.enterText(find.byType(TextField), 'Guten Morgen');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle(const Duration(seconds: 3));

        expect(
          find.widgetWithText(ActionChip, 'Detected: Deutsch'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('short input keeps the last resolved source language', (
        tester,
      ) async {
        final LanguageIdentificationService identifier =
            LanguageIdentificationService.forTesting(
              identifyPossibleLanguages: (String text) async => [
                (languageTag: 'de', confidence: 0.97),
              ],
            );
        addTearDown(identifier.close);
        final FakeTranslationService translationService =
            FakeTranslationService();

        await _pumpTranslate(
          tester,
          languageIdentificationService: identifier,
          translationService: translationService,
        );
        await _selectAutoSource(tester);
        await tester.enterText(find.byType(TextField), 'Guten Morgen');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle(const Duration(seconds: 3));

        await tester.enterText(find.byType(TextField), 'hi');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle(const Duration(seconds: 3));
        expect(
          find.widgetWithText(ActionChip, 'Detected: Deutsch'),
          findsNothing,
        );

        await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
        await tester.pumpAndSettle(const Duration(seconds: 3));
        expect(translationService.lastFrom, 'de');
      });

      testWidgets('changes a matching target and swaps resolved languages', (
        tester,
      ) async {
        final LanguageIdentificationService identifier =
            LanguageIdentificationService.forTesting(
              identifyPossibleLanguages: (String text) async => [
                (languageTag: 'de', confidence: 0.97),
              ],
            );
        addTearDown(identifier.close);
        final FakeTranslationService translationService =
            FakeTranslationService();

        await _pumpTranslate(
          tester,
          languageIdentificationService: identifier,
          translationService: translationService,
        );
        await _selectAutoSource(tester);
        await tester.enterText(find.byType(TextField), 'Guten Morgen');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle(const Duration(seconds: 3));

        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('language-picker-source')),
            matching: find.text('Auto-detect'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('language-picker-target')),
            matching: find.text('English'),
          ),
          findsOneWidget,
        );

        await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
        await tester.pumpAndSettle(const Duration(seconds: 3));
        expect(translationService.lastFrom, 'de');
        expect(translationService.lastTo, 'en');

        await tester.tap(find.byTooltip('Swap languages'));
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('language-picker-source')),
            matching: find.text('English'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('language-picker-target')),
            matching: find.text('Deutsch'),
          ),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(ActionChip, 'Detected: Deutsch'),
          findsNothing,
        );
      });

      testWidgets('tapping the detected chip locks a manual source', (
        tester,
      ) async {
        int detectorCalls = 0;
        final LanguageIdentificationService identifier =
            LanguageIdentificationService.forTesting(
              identifyPossibleLanguages: (String text) async {
                detectorCalls++;
                return [(languageTag: 'de', confidence: 0.97)];
              },
            );
        addTearDown(identifier.close);

        await _pumpTranslate(tester, languageIdentificationService: identifier);
        await _selectAutoSource(tester);
        await tester.enterText(find.byType(TextField), 'Guten Morgen');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle(const Duration(seconds: 3));

        await tester.tap(find.widgetWithText(ActionChip, 'Detected: Deutsch'));
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('language-picker-source')),
            matching: find.text('Deutsch'),
          ),
          findsOneWidget,
        );
        expect(find.byType(ActionChip), findsNothing);

        await tester.enterText(find.byType(TextField), 'Bonjour tout le monde');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle(const Duration(seconds: 3));
        expect(detectorCalls, 1);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('language-picker-source')),
            matching: find.text('Deutsch'),
          ),
          findsOneWidget,
        );
      });
    });

    testWidgets('legacy kanji mode migrates to native-only display', (
      tester,
    ) async {
      final FakeTranslationService svc = FakeTranslationService(
        translationResult: '猫',
      );
      await _pumpTranslate(
        tester,
        translationService: svc,
        japaneseDisplayMode: kJapaneseDisplayKanaKanji,
      );

      await _selectTargetLanguage(tester, '日本語', search: 'ja');

      await tester.enterText(find.byType(TextField), 'cat');
      await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      expect(svc.lastTo, 'ja');
      expect(find.text('猫'), findsOneWidget);
      expect(find.text('ねこ'), findsNothing);
    });

    testWidgets('legacy kana-plus-romaji mode migrates to native plus Latin', (
      tester,
    ) async {
      final FakeTranslationService svc = FakeTranslationService(
        translationResult: '猫',
      );
      await _pumpTranslate(
        tester,
        translationService: svc,
        japaneseDisplayMode: kJapaneseDisplayKanaRomaji,
      );
      await _selectJapaneseTarget(tester);
      await tester.enterText(find.byType(TextField), 'cat');
      await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      expect(find.text('猫'), findsOneWidget);
      expect(find.text('neko'), findsOneWidget);
      expect(find.text('ねこ'), findsNothing);
    });

    testWidgets('romaji-only display hides kanji and kana', (tester) async {
      final FakeTranslationService svc = FakeTranslationService(
        translationResult: '猫',
      );
      await _pumpTranslate(
        tester,
        translationService: svc,
        japaneseDisplayMode: kJapaneseDisplayRomaji,
      );
      await _selectJapaneseTarget(tester);
      await tester.enterText(find.byType(TextField), 'cat');
      await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      expect(find.text('neko'), findsOneWidget);
      expect(find.text('猫'), findsNothing);
      expect(find.text('ねこ'), findsNothing);
    });
  });

  group('Japanese model download state', () {
    testWidgets('download failure clears spinner and exposes retry', (
      tester,
    ) async {
      final FakeTranslationService svc = FakeTranslationService(
        modelInstalled: false,
        downloadError: StateError('offline'),
      );
      await _pumpTranslate(tester, translationService: svc);
      await _selectJapaneseTarget(tester);

      await tester.tap(find.widgetWithText(FilledButton, 'Download'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Check your connection'), findsOneWidget);
      expect(find.textContaining('offline'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Retry'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('successful download refreshes installed-model state', (
      tester,
    ) async {
      final FakeTranslationService svc = FakeTranslationService(
        modelInstalled: false,
      );
      await _pumpTranslate(tester, translationService: svc);
      await _selectJapaneseTarget(tester);

      await tester.tap(find.widgetWithText(FilledButton, 'Download'));
      await tester.pumpAndSettle();

      expect(
        svc.ensureModelCalls.map((call) => call.language),
        containsAll(['en', 'ja']),
      );
      expect(
        svc.ensureModelCalls.every((call) => !call.allowCellularDownload),
        isTrue,
      );
      expect(find.textContaining('not installed'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Download'), findsNothing);
    });

    testWidgets('cellular opt-in is passed to the Japanese model download', (
      tester,
    ) async {
      final FakeTranslationService svc = FakeTranslationService(
        modelInstalled: false,
      );
      await _pumpTranslate(tester, translationService: svc);
      await _selectJapaneseTarget(tester);

      final Finder cellularSwitch = find.byType(SwitchListTile);
      expect(tester.widget<SwitchListTile>(cellularSwitch).value, isFalse);
      await tester.tap(cellularSwitch);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(cellularSwitch).value, isTrue);

      await tester.tap(find.widgetWithText(FilledButton, 'Download'));
      await tester.pumpAndSettle();

      final request = svc.ensureModelCalls.firstWhere(
        (call) => call.language == 'ja',
      );
      expect(request.allowCellularDownload, isTrue);
    });

    testWidgets('download timeout clears spinner and exposes retry', (
      tester,
    ) async {
      final FakeTranslationService svc = FakeTranslationService(
        modelInstalled: false,
        downloadCompleter: Completer<void>(),
      );
      await _pumpTranslate(tester, translationService: svc);
      await _selectJapaneseTarget(tester);

      await tester.tap(find.widgetWithText(FilledButton, 'Download'));
      await tester.pump(const Duration(minutes: 2));
      await tester.pumpAndSettle();

      expect(find.textContaining('download timed out'), findsOneWidget);
      expect(find.textContaining('TimeoutException'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Retry'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });
}

Future<void> _selectJapaneseTarget(WidgetTester tester) async {
  await _selectTargetLanguage(tester, '日本語', search: 'ja');
}

Future<void> _selectAutoSource(WidgetTester tester) async {
  await tester.tap(
    find.byKey(const ValueKey<String>('language-picker-source')),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Auto-detect').last);
  await tester.pumpAndSettle();
}

Future<void> _selectSourceLanguage(
  WidgetTester tester,
  String name, {
  String? search,
}) async {
  await _selectPickerLanguage(
    tester,
    pickerKey: 'source',
    name: name,
    search: search,
  );
}

Future<void> _selectTargetLanguage(
  WidgetTester tester,
  String name, {
  String? search,
}) async {
  await _selectPickerLanguage(
    tester,
    pickerKey: 'target',
    name: name,
    search: search,
  );
}

Future<void> _selectPickerLanguage(
  WidgetTester tester, {
  required String pickerKey,
  required String name,
  String? search,
}) async {
  await tester.tap(find.byKey(ValueKey<String>('language-picker-$pickerKey')));
  await tester.pumpAndSettle();
  if (search != null) {
    await tester.enterText(
      find.byKey(const ValueKey<String>('language-picker-search')),
      search,
    );
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
}
