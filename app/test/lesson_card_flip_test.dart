/// Widget tests for the structured lesson vocabulary card.
///
/// Verifies that tapping a card reveals its meaning and that advancing starts
/// the next card on its headword side.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/features/learn/lesson/lesson_args.dart';
import 'package:lexi_loom/features/learn/lesson/lesson_flow_notifier.dart';
import 'package:lexi_loom/features/learn/lesson/lesson_screen.dart';
import 'package:lexi_loom/features/learn/path/path_word.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';

void main() {
  testWidgets(
    'lesson card flips to meaning and the next card starts front-side',
    (tester) async {
      final LessonArgs args = LessonArgs(
        language: 'de',
        level: 1,
        unitKey: 'basics',
        unitName: 'Basics',
        lessonIndex: 0,
        words: const [
          PathWord(
            lemmaId: 1,
            text: 'Hand',
            pos: 'noun',
            freqRank: 1,
            englishGloss: 'hand',
            categoryName: 'Body',
          ),
          PathWord(
            lemmaId: 2,
            text: 'Haus',
            pos: 'noun',
            freqRank: 2,
            englishGloss: 'house',
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            lessonArgsProvider.overrideWithValue(args),
            lessonFlowProvider.overrideWith(LessonFlowNotifier.new),
          ],
          child: const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: LessonScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('Hand'), findsOneWidget);
      expect(find.text('hand'), findsNothing);
      expect(find.text('Tap card to flip'), findsOneWidget);

      await tester.tap(find.byType(Card).first);
      await tester.pumpAndSettle();

      expect(find.text('hand'), findsOneWidget);
      expect(find.text('Body'), findsOneWidget);
      // Default Word + Definition mode keeps the word on the meaning side.
      expect(find.byKey(const ValueKey('lesson-pair-word')), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Next'));
      await tester.pumpAndSettle();

      expect(find.text('2 / 2'), findsOneWidget);
      expect(find.text('Haus'), findsOneWidget);
      expect(find.text('house'), findsNothing);
    },
  );

  testWidgets('Japanese lesson face follows the display setting', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      kPrefScriptDisplay: kScriptDisplayBoth,
    });
    final LessonArgs args = LessonArgs(
      language: 'ja',
      level: 1,
      unitKey: 'basics',
      unitName: 'Basics',
      lessonIndex: 0,
      words: const [
        PathWord(
          lemmaId: 1,
          text: '猫',
          pos: 'noun',
          freqRank: 1,
          reading: 'ねこ',
          englishGloss: 'cat',
          categoryName: 'Animals',
        ),
        PathWord(
          lemmaId: 2,
          text: '犬',
          pos: 'noun',
          freqRank: 2,
          reading: 'いぬ',
          englishGloss: 'dog',
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          lessonArgsProvider.overrideWithValue(args),
          lessonFlowProvider.overrideWith(LessonFlowNotifier.new),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: LessonScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('猫'), findsOneWidget);
    expect(find.text('neko'), findsOneWidget);
    expect(find.text('ねこ'), findsNothing);

    await tester.tap(find.byType(Card).first);
    await tester.pumpAndSettle();

    expect(find.text('cat'), findsOneWidget);
    expect(find.text('Animals'), findsOneWidget);
    expect(find.byKey(const ValueKey('lesson-pair-word')), findsOneWidget);
  });

  testWidgets('focused display mode shows only the meaning on the back', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      kPrefWordDisplay: kWordDisplayFocused,
    });
    final LessonArgs args = LessonArgs(
      language: 'de',
      level: 1,
      unitKey: 'basics',
      unitName: 'Basics',
      lessonIndex: 0,
      words: const [
        PathWord(
          lemmaId: 1,
          text: 'Hand',
          pos: 'noun',
          freqRank: 1,
          englishGloss: 'body part at the end of the arm',
          translation: 'hand',
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          lessonArgsProvider.overrideWithValue(args),
          lessonFlowProvider.overrideWith(LessonFlowNotifier.new),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: LessonScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Card).first);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('lesson-meaning-primary')),
      findsOneWidget,
    );
    expect(find.text('hand'), findsOneWidget);
    expect(find.byKey(const ValueKey('lesson-pair-word')), findsNothing);
    expect(
      find.byKey(const ValueKey('lesson-meaning-secondary')),
      findsNothing,
    );
  });

  testWidgets('pair display mode shows translation and definition', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final LessonArgs args = LessonArgs(
      language: 'de',
      level: 1,
      unitKey: 'basics',
      unitName: 'Basics',
      lessonIndex: 0,
      words: const [
        PathWord(
          lemmaId: 1,
          text: 'Hand',
          pos: 'noun',
          freqRank: 1,
          englishGloss: 'body part at the end of the arm',
          translation: 'hand',
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          lessonArgsProvider.overrideWithValue(args),
          lessonFlowProvider.overrideWith(LessonFlowNotifier.new),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: LessonScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Card).first);
    await tester.pumpAndSettle();

    expect(find.text('hand'), findsOneWidget);
    expect(find.text('body part at the end of the arm'), findsOneWidget);
  });
}
