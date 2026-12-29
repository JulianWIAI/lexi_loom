/// Tests for the Word / Definition display option and the Mixed practice mode.
///
/// Architecture position: test layer.
library;

import 'dart:math' show Random;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/data/settings_providers.dart';
import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/features/practice/flashcard_widget.dart';
import 'package:lexi_loom/features/practice/mixed_mode_planner.dart';
import 'package:lexi_loom/features/practice/session_item.dart';
import 'package:lexi_loom/features/settings/word_display_tile.dart';
import 'package:lexi_loom/features/word_detail/word_meaning.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';
import 'package:lexi_loom/services/settings_service.dart';

VocabEntry _entry(int id, {String gloss = 'hand', String word = 'Hand'}) =>
    VocabEntry(
      id: id,
      language: 'de',
      headwordText: word,
      lemmaId: id,
      englishGloss: gloss,
      senseLabel: null,
      senseDefinition: 'body part at the end of the arm',
      categoryName: null,
      addedAt: DateTime(2026, 1, 15),
      note: null,
      box: 0,
      streak: 0,
      dueAt: null,
      lastReviewedAt: null,
      masteredAt: null,
    );

Future<void> _pumpBack(WidgetTester tester, String mode) async {
  SharedPreferences.setMockInitialValues({kPrefWordDisplay: mode});
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        settingsServiceProvider.overrideWith(
          (ref) async => SettingsService(prefs),
        ),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: FlashcardWidget(
            entry: _entry(1),
            direction: kPracticeDirectionForeignFirst,
            flipped: true,
            onFlip: () {},
            onCorrect: () {},
            onWrong: () {},
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('resolveWordMeaning', () {
    test('pair shows translation and definition', () {
      final m = resolveWordMeaning(
        translation: 'hand',
        definition: 'body part',
        mode: kWordDisplayPair,
      );
      expect(m.primary, 'hand');
      expect(m.secondary, 'body part');
    });

    test('focused shows only the translation', () {
      final m = resolveWordMeaning(
        translation: 'hand',
        definition: 'body part',
        mode: kWordDisplayFocused,
      );
      expect(m.primary, 'hand');
      expect(m.secondary, isNull);
    });

    test('falls back to the definition when the translation is blank', () {
      final m = resolveWordMeaning(
        translation: ' ',
        definition: 'body part',
        mode: kWordDisplayFocused,
      );
      expect(m.primary, 'body part');
      expect(m.secondary, isNull);
    });

    test('identical texts are not repeated', () {
      final m = resolveWordMeaning(
        translation: 'Hand',
        definition: 'hand',
        mode: kWordDisplayPair,
      );
      expect(m.secondary, isNull);
    });
  });

  group('flashcard back face', () {
    testWidgets('pair mode shows the definition', (tester) async {
      await _pumpBack(tester, kWordDisplayPair);
      expect(find.text('body part at the end of the arm'), findsOneWidget);
    });

    testWidgets('focused mode hides the definition', (tester) async {
      await _pumpBack(tester, kWordDisplayFocused);
      expect(find.text('body part at the end of the arm'), findsNothing);
      expect(find.text('hand'), findsWidgets);
    });
  });

  testWidgets('WordDisplayTile reports the chosen mode', (tester) async {
    String? chosen;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: WordDisplayTile(
            current: kWordDisplayPair,
            onChanged: (m) => chosen = m,
          ),
        ),
      ),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('word-display-dropdown')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Word / Definition').last);
    await tester.pumpAndSettle();
    expect(chosen, kWordDisplayFocused);
  });

  test('SettingsService persists the word display mode', () async {
    SharedPreferences.setMockInitialValues({});
    final svc = SettingsService(await SharedPreferences.getInstance());
    expect(svc.getWordDisplay(), kWordDisplayPair);
    await svc.setWordDisplay(kWordDisplayFocused);
    expect(svc.getWordDisplay(), kWordDisplayFocused);
  });

  group('MixedModePlanner', () {
    final List<VocabEntry> pool = List.generate(6, (i) => _entry(i + 1));
    SessionItem item(VocabEntry e, {bool options = true}) => SessionItem(
      entry: e,
      choiceOptions: options ? pool.take(4).toList() : const [],
    );

    test(
      'assigns a concrete mode to every item without back-to-back repeats',
      () {
        final items = List.generate(40, (i) => item(_entry(i + 1)));
        final planned = MixedModePlanner(random: Random(7))
            .plan(items, kPracticeDirectionForeignFirst);
        for (final p in planned) {
          expect(MixedModePlanner.concreteModes, contains(p.mode));
        }
        for (int i = 1; i < planned.length; i++) {
          expect(planned[i].mode, isNot(planned[i - 1].mode));
        }
        expect(planned.map((p) => p.mode).toSet().length, 4);
      },
    );

    test('skips choice without distractors', () {
      final items = List.generate(
        30,
        (i) => item(_entry(i + 1), options: false),
      );
      final planned = MixedModePlanner(random: Random(1))
          .plan(items, kPracticeDirectionForeignFirst);
      expect(planned.map((p) => p.mode), isNot(contains(kPracticeModeChoice)));
    });

    test('skips dictation and en-first typing when data is missing', () {
      final e = _entry(1, gloss: '', word: ' ');
      expect(
        MixedModePlanner.eligibleModes(
          item(e, options: false),
          kPracticeDirectionEnFirst,
        ),
        [kPracticeModeFlashcard],
      );
    });

    test('honours the previous mode across batches', () {
      final planned = MixedModePlanner(random: Random(3)).plan(
        [item(_entry(1))],
        kPracticeDirectionForeignFirst,
        previousMode: kPracticeModeTyping,
      );
      expect(planned.single.mode, isNot(kPracticeModeTyping));
    });
  });
}
