/// Widget tests verifying that speaker buttons are present on practice widgets.
///
/// Checks:
///   1. FlashcardWidget shows a volume icon (speaker button) for the foreign word.
///   2. MultipleChoiceWidget shows a volume icon in the question card.
///   3. TypingWidget shows a volume icon in the feedback section after submitting.
///
/// Root cause: the practice widgets had no TTS access — users had no way to hear
/// the pronunciation of words while practicing.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/data/settings_providers.dart';
import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/features/practice/flashcard_widget.dart';
import 'package:lexi_loom/features/practice/multiple_choice_widget.dart';
import 'package:lexi_loom/features/practice/session_item.dart';
import 'package:lexi_loom/features/practice/typing_widget.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';
import 'package:lexi_loom/services/settings_service.dart';
import 'package:lexi_loom/services/tts_provider.dart';
import 'package:lexi_loom/services/tts_service.dart';

// ---------------------------------------------------------------------------
// Minimal TtsService stub — does nothing, always says the voice is available
// ---------------------------------------------------------------------------

class _StubTts implements TtsService {
  @override
  Future<bool> isLanguageAvailable(String langCode) async => true;

  @override
  Future<void> speak(String text, String langCode, {double? rate}) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> setSpeechRate(double rate) async {}

  @override
  Future<void> openVoiceInstallSettings() async {}

  @override
  Future<void> dispose() async {}
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

VocabEntry _entry() => VocabEntry(
  id: 1,
  language: 'de',
  headwordText: 'Hund',
  lemmaId: null,
  englishGloss: 'dog',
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

/// Four entries so MultipleChoiceWidget can build its option list.
List<VocabEntry> _fourEntries() => List.generate(
  4,
  (i) => VocabEntry(
    id: i + 1,
    language: 'de',
    headwordText: 'Word$i',
    lemmaId: null,
    englishGloss: 'gloss$i',
    senseLabel: null,
    categoryName: null,
    addedAt: DateTime(2026, 1, i + 1),
    note: null,
    box: 0,
    streak: 0,
    dueAt: null,
    lastReviewedAt: null,
    masteredAt: null,
  ),
);

Widget _wrap(Widget child) {
  SharedPreferences.setMockInitialValues({});
  return ProviderScope(
    overrides: [
      ttsProvider.overrideWithValue(_StubTts()),
      settingsServiceProvider.overrideWith(
        (ref) async => SettingsService(await SharedPreferences.getInstance()),
      ),
    ],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('FlashcardWidget', () {
    testWidgets('shows a speaker button for the foreign word', (tester) async {
      await tester.pumpWidget(
        _wrap(
          FlashcardWidget(
            entry: _entry(),
            direction: kPracticeDirectionForeignFirst,
            flipped: false,
            onFlip: () {},
            onCorrect: () {},
            onWrong: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.volume_up), findsOneWidget);
    });

    testWidgets('speaker button is still present on the back face', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          FlashcardWidget(
            entry: _entry(),
            direction: kPracticeDirectionForeignFirst,
            flipped: true,
            onFlip: () {},
            onCorrect: () {},
            onWrong: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.volume_up), findsOneWidget);
    });
  });

  group('MultipleChoiceWidget', () {
    testWidgets('shows a speaker button in the question card', (tester) async {
      final entries = _fourEntries();
      final item = SessionItem(entry: entries.first, choiceOptions: entries);

      await tester.pumpWidget(
        _wrap(
          MultipleChoiceWidget(
            item: item,
            direction: kPracticeDirectionForeignFirst,
            onSelect: (_) {},
            onNext: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.volume_up), findsOneWidget);
    });
  });

  group('TypingWidget', () {
    testWidgets('shows a speaker button in the prompt card before submission', (
      tester,
    ) async {
      final item = SessionItem(entry: _entry());

      await tester.pumpWidget(
        _wrap(
          TypingWidget(
            item: item,
            direction: kPracticeDirectionForeignFirst,
            onSubmit: (_) {},
            onNext: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Prompt card speaker is always present.
      expect(find.byIcon(Icons.volume_up), findsOneWidget);
    });

    testWidgets('shows two speaker buttons after submitting an answer', (
      tester,
    ) async {
      SessionItem item = SessionItem(entry: _entry());
      late StateSetter outerSetState;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (ctx, setState) {
            outerSetState = setState;
            return _wrap(
              TypingWidget(
                item: item,
                direction: kPracticeDirectionEnFirst,
                onSubmit: (_) {
                  outerSetState(
                    () => item = item.withAnswer(SessionAnswer.correct),
                  );
                },
                onNext: () {},
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      // One speaker (prompt card) before submission.
      expect(find.byIcon(Icons.volume_up), findsOneWidget);

      // Type an answer and submit.
      await tester.enterText(find.byType(TextField), 'Hund');
      await tester.tap(find.text('Check'));
      await tester.pumpAndSettle();

      // Two speakers: prompt card + feedback reveal.
      expect(find.byIcon(Icons.volume_up), findsNWidgets(2));
    });
  });
}
