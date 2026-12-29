/// Tests for TTS infrastructure: FakeTtsService, SpeakerButton widget,
/// and speech-rate settings persistence.
///
/// [FakeTtsService] records every call so tests can assert that [speak] was
/// called with the correct text and language, and that [isLanguageAvailable]
/// can be pre-configured to return false for negative-path tests.
///
/// Architecture position: test layer — exercises services/tts_service.dart,
/// features/word_detail/speaker_button.dart and data/settings_providers.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/data/models/example_sentence.dart';
import 'package:lexi_loom/data/models/sense_group.dart';
import 'package:lexi_loom/data/models/translation.dart';
import 'package:lexi_loom/data/settings_providers.dart';
import 'package:lexi_loom/features/word_detail/example_tile.dart';
import 'package:lexi_loom/features/word_detail/language_card.dart';
import 'package:lexi_loom/features/word_detail/speaker_button.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';
import 'package:lexi_loom/services/settings_service.dart';
import 'package:lexi_loom/services/tts_provider.dart';
import 'package:lexi_loom/services/tts_service.dart';

// ── Fake TTS service ──────────────────────────────────────────────────────────

/// In-memory [TtsService] for tests.
///
/// Records every [speak] call so tests can verify what text and language were
/// requested. [availableLanguages] controls [isLanguageAvailable] responses.
class FakeTtsService implements TtsService {
  /// Languages for which [isLanguageAvailable] returns true.
  final Set<String> availableLanguages;

  /// Ordered list of calls made to [speak]: each entry is `'$text|$langCode'`.
  final List<String> speakCalls = [];

  /// Whether [stop] was called.
  bool stopCalled = false;

  /// The last speech rate set via [setSpeechRate].
  double? lastRate;

  FakeTtsService({Set<String>? availableLanguages})
    : availableLanguages = availableLanguages ?? {'en', 'de', 'es'};

  @override
  Future<void> speak(String text, String langCode, {double? rate}) async {
    speakCalls.add('$text|$langCode');
  }

  @override
  Future<void> stop() async {
    stopCalled = true;
  }

  @override
  Future<bool> isLanguageAvailable(String langCode) async =>
      availableLanguages.contains(langCode);

  @override
  Future<void> setSpeechRate(double rate) async {
    lastRate = rate;
  }

  @override
  Future<void> openVoiceInstallSettings() async {}

  @override
  Future<void> dispose() async {}
}

// ── Helpers ───────────────────────────────────────────────────────────────────

/// Wraps [widget] in a [ProviderScope] that injects [fake] in place of the
/// real [TtsService], and provides a localisation scaffold.
Widget _makeHarness(Widget widget, FakeTtsService fake) {
  return ProviderScope(
    overrides: [ttsProvider.overrideWithValue(fake)],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: widget),
    ),
  );
}

// ── Tests ─────────────────────────────────────────────────────────────────────

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // ── FakeTtsService unit tests ───────────────────────────────────────────────

  group('FakeTtsService', () {
    test('speak records call', () async {
      final fake = FakeTtsService();
      await fake.speak('hello', 'en');
      expect(fake.speakCalls, ['hello|en']);
    });

    test('isLanguageAvailable returns true for configured lang', () async {
      final fake = FakeTtsService(availableLanguages: {'de'});
      expect(await fake.isLanguageAvailable('de'), isTrue);
      expect(await fake.isLanguageAvailable('ja'), isFalse);
    });

    test('stop sets stopCalled', () async {
      final fake = FakeTtsService();
      await fake.stop();
      expect(fake.stopCalled, isTrue);
    });
  });

  // ── SpeakerButton widget tests ──────────────────────────────────────────────

  group('SpeakerButton', () {
    testWidgets('calls speak when tapped and language is available', (
      tester,
    ) async {
      final fake = FakeTtsService(availableLanguages: {'en'});

      await tester.pumpWidget(
        _makeHarness(const SpeakerButton(text: 'bank', langCode: 'en'), fake),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.volume_up));
      // Drain async isLanguageAvailable + speak futures.
      await tester.pumpAndSettle();

      expect(fake.speakCalls, ['bank|en']);
    });

    testWidgets('shows SnackBar when language not available', (tester) async {
      final fake = FakeTtsService(availableLanguages: {});

      await tester.pumpWidget(
        _makeHarness(const SpeakerButton(text: 'Hund', langCode: 'de'), fake),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.volume_up));
      await tester.pumpAndSettle();

      // Speak should not have been called.
      expect(fake.speakCalls, isEmpty);
      // A SnackBar should be visible.
      expect(find.byType(SnackBar), findsOneWidget);
    });

    testWidgets('semanticsLabel sets tooltip', (tester) async {
      final fake = FakeTtsService();

      await tester.pumpWidget(
        _makeHarness(
          const SpeakerButton(
            text: 'hello',
            langCode: 'en',
            semanticsLabel: 'Speak headword',
          ),
          fake,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('Speak headword'), findsOneWidget);
    });
  });

  // ── ExampleTile TTS tests ───────────────────────────────────────────────────

  group('ExampleTile', () {
    testWidgets('translation line has its own speaker in card lang', (
      tester,
    ) async {
      final fake = FakeTtsService(availableLanguages: {'en', 'de'});
      final sentence = ExampleSentence(
        text: 'The bank is closed.',
        translationsByLang: const {'de': 'Die Bank ist geschlossen.'},
      );

      await tester.pumpWidget(
        _makeHarness(
          ExampleTile(sentence: sentence, langCode: 'de', dictLang: 'en'),
          fake,
        ),
      );
      await tester.pumpAndSettle();

      // Two speaker buttons: sentence (en) + translation (de).
      expect(find.byType(SpeakerButton), findsNWidgets(2));

      // Tap the translation speaker (second button).
      await tester.tap(find.byType(SpeakerButton).at(1));
      await tester.pumpAndSettle();

      // The translation must be spoken in the card language, not dictLang.
      expect(fake.speakCalls, contains('Die Bank ist geschlossen.|de'));
      expect(fake.speakCalls, isNot(contains('Die Bank ist geschlossen.|en')));
      expect(find.text('Example · EN'), findsOneWidget);
      expect(find.text('Translation · DE'), findsOneWidget);
    });

    testWidgets('sentence speaker uses dict lang', (tester) async {
      final fake = FakeTtsService(availableLanguages: {'en', 'de'});
      final sentence = ExampleSentence(
        text: 'The bank is closed.',
        translationsByLang: const {'de': 'Die Bank ist geschlossen.'},
      );

      await tester.pumpWidget(
        _makeHarness(
          ExampleTile(sentence: sentence, langCode: 'de', dictLang: 'en'),
          fake,
        ),
      );
      await tester.pumpAndSettle();

      // Tap the sentence speaker (first button).
      await tester.tap(find.byType(SpeakerButton).at(0));
      await tester.pumpAndSettle();

      expect(fake.speakCalls, contains('The bank is closed.|en'));
    });

    testWidgets('no translation row when translationsByLang is empty', (
      tester,
    ) async {
      final fake = FakeTtsService(availableLanguages: {'en'});
      final sentence = ExampleSentence(
        text: 'The bank is closed.',
        translationsByLang: const {},
      );

      await tester.pumpWidget(
        _makeHarness(
          ExampleTile(sentence: sentence, langCode: 'de', dictLang: 'en'),
          fake,
        ),
      );
      await tester.pumpAndSettle();

      // Only the sentence speaker — no translation row.
      expect(find.byType(SpeakerButton), findsOneWidget);
    });
  });

  // ── LanguageCard per-translation TTS tests ──────────────────────────────────

  group('LanguageCard translations', () {
    testWidgets('each translation has its own speaker button', (tester) async {
      final fake = FakeTtsService(availableLanguages: {'de'});
      final senseGroup = SenseGroup(
        conceptIds: const {1},
        label: 'financial institution',
        englishHeadwords: const ['bank'],
        translationsByLang: const {
          'de': [
            Translation(langCode: 'de', lemmaText: 'Bank'),
            Translation(langCode: 'de', lemmaText: 'Kreditinstitut'),
          ],
        },
      );

      await tester.pumpWidget(
        _makeHarness(
          LanguageCard(langCode: 'de', senseGroup: senseGroup, dictLang: 'en'),
          fake,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SpeakerButton), findsNWidgets(2));

      await tester.tap(find.byType(SpeakerButton).at(0));
      await tester.pumpAndSettle();
      expect(fake.speakCalls, contains('Bank|de'));

      await tester.tap(find.byType(SpeakerButton).at(1));
      await tester.pumpAndSettle();
      expect(fake.speakCalls, contains('Kreditinstitut|de'));
    });

    testWidgets('single translation has one speaker button', (tester) async {
      final fake = FakeTtsService(availableLanguages: {'de'});
      final senseGroup = SenseGroup(
        conceptIds: const {2},
        label: 'river bank',
        englishHeadwords: const ['bank'],
        translationsByLang: const {
          'de': [Translation(langCode: 'de', lemmaText: 'Ufer')],
        },
      );

      await tester.pumpWidget(
        _makeHarness(
          LanguageCard(langCode: 'de', senseGroup: senseGroup, dictLang: 'en'),
          fake,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SpeakerButton), findsOneWidget);

      await tester.tap(find.byType(SpeakerButton));
      await tester.pumpAndSettle();
      expect(fake.speakCalls, ['Ufer|de']);
    });
  });

  // ── Speech rate settings persistence ───────────────────────────────────────

  group('speechRateProvider', () {
    test('defaults to kSpeechRateDefault', () async {
      final container = ProviderContainer(
        overrides: [
          settingsServiceProvider.overrideWith(
            (ref) async =>
                SettingsService(await SharedPreferences.getInstance()),
          ),
        ],
      );
      addTearDown(container.dispose);

      final double rate = await container.read(speechRateProvider.future);
      expect(rate, kSpeechRateDefault);
    });

    test('set persists and rebuilds', () async {
      final container = ProviderContainer(
        overrides: [
          settingsServiceProvider.overrideWith(
            (ref) async =>
                SettingsService(await SharedPreferences.getInstance()),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(speechRateProvider.notifier).set(0.3);
      final double rate = await container.read(speechRateProvider.future);
      expect(rate, 0.3);
    });

    test('set clamps to kSpeechRateMin..kSpeechRateMax', () async {
      final container = ProviderContainer(
        overrides: [
          settingsServiceProvider.overrideWith(
            (ref) async =>
                SettingsService(await SharedPreferences.getInstance()),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(speechRateProvider.notifier).set(5.0);
      expect(await container.read(speechRateProvider.future), kSpeechRateMax);

      await container.read(speechRateProvider.notifier).set(-1.0);
      expect(await container.read(speechRateProvider.future), kSpeechRateMin);
    });
  });
}
