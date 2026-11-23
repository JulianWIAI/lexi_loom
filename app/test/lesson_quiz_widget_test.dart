/// Widget tests for answer feedback and progression in the lesson quiz.
///
/// The fixture starts directly in a ten-question quiz so the tests can focus
/// on the answer flow and short-device layout.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/features/learn/lesson/lesson_args.dart';
import 'package:lexi_loom/features/learn/lesson/lesson_flow_notifier.dart';
import 'package:lexi_loom/features/learn/lesson/lesson_flow_state.dart';
import 'package:lexi_loom/features/learn/lesson/lesson_screen.dart';
import 'package:lexi_loom/features/learn/path/path_word.dart';
import 'package:lexi_loom/features/practice/session_item.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';

/// Returns a basic vocabulary entry with the supplied prompt gloss.
VocabEntry _entry(int id, String gloss) => VocabEntry(
  id: id,
  language: 'de',
  headwordText: 'Wort$id',
  lemmaId: id,
  englishGloss: gloss,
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

/// Supplies a fixed quiz state while using the production answer transitions.
class _QuizFixtureNotifier extends LessonFlowNotifier {
  /// Creates the notifier with [initialState] as its initial quiz.
  _QuizFixtureNotifier(this.initialState);

  /// The state shown before the first widget interaction.
  final LessonFlowState initialState;

  @override
  LessonFlowState build() => initialState;
}

/// Pumps a ten-item [LessonScreen] with the first question in choice mode.
Future<({ProviderContainer container, List<VocabEntry> entries})> _pumpQuiz(
  WidgetTester tester,
) async {
  final String longGloss = List.filled(
    30,
    'This is a detailed definition with examples and explanatory context.',
  ).join(' ');
  final List<VocabEntry> entries = List.generate(
    10,
    (index) => _entry(index + 1, index == 0 ? longGloss : 'meaning $index'),
  );
  final List<PathWord> words = [
    for (final VocabEntry entry in entries)
      PathWord(
        lemmaId: entry.id,
        text: entry.headwordText,
        pos: 'noun',
        freqRank: entry.id,
        englishGloss: entry.englishGloss,
      ),
  ];
  final LessonArgs args = LessonArgs(
    language: 'de',
    level: 1,
    unitKey: 'basics',
    unitName: 'Basics',
    lessonIndex: 0,
    words: words,
  );
  final LessonQuizzing initialState = LessonQuizzing(
    queue: [
      SessionItem(
        entry: entries.first,
        choiceOptions: entries.take(4).toList(),
      ),
      ...entries.skip(1).map((entry) => SessionItem(entry: entry)),
    ],
    masteredCount: 0,
    totalWords: entries.length,
  );
  final ProviderContainer container = ProviderContainer(
    overrides: [
      lessonArgsProvider.overrideWithValue(args),
      lessonFlowProvider.overrideWith(() => _QuizFixtureNotifier(initialState)),
    ],
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: LessonScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (container: container, entries: entries);
}

void main() {
  testWidgets('long multiple-choice prompt scrolls and advances to 1 / 10', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() async => tester.binding.setSurfaceSize(null));
    final fixture = await _pumpQuiz(tester);
    addTearDown(fixture.container.dispose);

    expect(find.text('0 / 10'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final VocabEntry correct = fixture.entries.first;
    await tester.ensureVisible(
      find.widgetWithText(OutlinedButton, correct.headwordText),
    );
    await tester.tap(find.widgetWithText(OutlinedButton, correct.headwordText));
    await tester.pumpAndSettle();

    expect(find.text('Next'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    expect(find.text('1 / 10'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wrong multiple-choice answer can advance to the next question', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() async => tester.binding.setSurfaceSize(null));
    final fixture = await _pumpQuiz(tester);
    addTearDown(fixture.container.dispose);

    final VocabEntry wrong = fixture.entries[1];
    await tester.ensureVisible(
      find.widgetWithText(OutlinedButton, wrong.headwordText),
    );
    await tester.tap(find.widgetWithText(OutlinedButton, wrong.headwordText));
    await tester.pumpAndSettle();

    expect(find.text('Next'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    expect(find.text('0 / 10'), findsOneWidget);
    expect(find.text('meaning 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
