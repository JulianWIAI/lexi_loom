/// Accessibility and animation tests for [FlashcardWidget].
///
/// Covers:
///   - Text-scale 2.0 overflow safety on front and back faces.
///   - Reduce-motion flag: correct and wrong answers fire immediately (no
///     animation delay) when [MediaQueryData.disableAnimations] is true.
///   - Normal mode: wrong answer triggers a shake animation before firing
///     [onWrong], verifiable by checking the callback state mid-animation.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/features/practice/flashcard_widget.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';

// ── Fixture ───────────────────────────────────────────────────────────────────

/// Returns a minimal [VocabEntry] suitable for flashcard tests.
VocabEntry _entry() => VocabEntry(
  id: 1,
  language: 'de',
  headwordText: 'Hand',
  lemmaId: 42,
  englishGloss: 'hand',
  senseLabel: 'Body',
  senseDefinition: 'body part at the end of the arm',
  categoryName: 'Body',
  addedAt: DateTime(2026, 1, 15),
  note: null,
  box: 0,
  streak: 0,
  dueAt: null,
  lastReviewedAt: null,
  masteredAt: null,
);

// ── Pump helper ───────────────────────────────────────────────────────────────

/// Pumps a [FlashcardWidget] inside a localised [MaterialApp].
///
/// [flipped] controls whether the back face is shown immediately (skipping
/// the flip animation), which is the simplest way to show action buttons in
/// tests.  [disableAnimations] sets [MediaQueryData.disableAnimations].
Future<void> _pumpFlashcard(
  WidgetTester tester, {
  bool flipped = false,
  bool disableAnimations = false,
  VoidCallback? onCorrect,
  VoidCallback? onWrong,
  VoidCallback? onFlip,
  TextScaler? textScaler,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      child: MediaQuery(
        data: MediaQueryData(
          disableAnimations: disableAnimations,
          textScaler: textScaler ?? TextScaler.noScaling,
        ),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FlashcardWidget(
              entry: _entry(),
              direction: kPracticeDirectionForeignFirst,
              flipped: flipped,
              onFlip: onFlip ?? () {},
              onCorrect: onCorrect ?? () {},
              onWrong: onWrong ?? () {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

// ── Tests ─────────────────────────────────────────────────────────────────────

void main() {
  group('FlashcardWidget accessibility and animations', () {
    testWidgets('textScale 2.0 — front face renders without overflow', (
      tester,
    ) async {
      await _pumpFlashcard(tester, textScaler: const TextScaler.linear(2.0));
      // No RenderFlex overflow exception should be thrown.
      expect(tester.takeException(), isNull);
    });

    testWidgets('textScale 2.0 — back face renders without overflow', (
      tester,
    ) async {
      await _pumpFlashcard(
        tester,
        flipped: true,
        textScaler: const TextScaler.linear(2.0),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'reduce-motion: correct answer fires immediately without animation',
      (tester) async {
        bool onCorrectCalled = false;

        // Start with the back face already showing so the action buttons are
        // visible without having to tap "Tap to reveal" first.
        await _pumpFlashcard(
          tester,
          flipped: true,
          disableAnimations: true,
          onCorrect: () => onCorrectCalled = true,
        );

        await tester.tap(find.text('Got it'));
        // A single frame is enough — reduce-motion skips the slide animation so
        // the callback fires synchronously within [_handleCorrect].
        await tester.pump();

        expect(onCorrectCalled, isTrue);
      },
    );

    testWidgets(
      'reduce-motion: wrong answer fires immediately without animation',
      (tester) async {
        bool onWrongCalled = false;

        await _pumpFlashcard(
          tester,
          flipped: true,
          disableAnimations: true,
          onWrong: () => onWrongCalled = true,
        );

        await tester.tap(find.text('Again'));
        // Reduce-motion skips the shake animation; callback fires immediately.
        await tester.pump();

        expect(onWrongCalled, isTrue);
      },
    );

    testWidgets('normal mode: wrong answer plays shake then fires onWrong', (
      tester,
    ) async {
      bool onWrongCalled = false;

      // No disableAnimations — shake animation runs at full duration (~300 ms).
      await _pumpFlashcard(
        tester,
        flipped: true,
        onWrong: () => onWrongCalled = true,
      );

      await tester.tap(find.text('Again'));
      // Advance one frame: the animation controller has started but the
      // 300 ms shake is not yet complete.
      await tester.pump();
      // The callback must NOT have fired yet — animation still in progress.
      expect(onWrongCalled, isFalse);

      // Advance past the 300 ms shake duration, then settle.
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      // The shake is done; [onWrong] should have been called.
      expect(onWrongCalled, isTrue);
    });
  });
}
