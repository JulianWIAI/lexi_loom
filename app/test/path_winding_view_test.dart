/// Widget tests for [PathWindingView].
///
/// Coverage:
///   - Renders without layout overflow at textScale 1.0
///   - Renders without layout overflow at textScale 1.3
///   - Renders in dark mode without throwing
///   - Completed node shows a check icon
///   - Next (current) node shows a play icon
///   - Not-started node shows the lesson number text
///   - Trophy renders after each level
///
/// Tests use a hand-crafted five-lesson path (one level, two units, five
/// words total) so they run without any database infrastructure.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/data/repositories/path_progress_repository.dart';
import 'package:lexi_loom/features/learn/path/learning_path.dart';
import 'package:lexi_loom/features/learn/path/path_lesson.dart';
import 'package:lexi_loom/features/learn/path/path_level.dart';
import 'package:lexi_loom/features/learn/path/path_unit.dart';
import 'package:lexi_loom/features/learn/path/path_winding_view.dart';
import 'package:lexi_loom/features/learn/path/path_word.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/// Creates a minimal [PathWord].
PathWord _word(String text, int rank) => PathWord(
  lemmaId: rank,
  text: text,
  pos: 'noun',
  freqRank: rank,
  englishGloss: '$text meaning',
);

/// A path with one level, two units (body / everyday) and five lessons total.
///
/// Units hold exactly 10 words each so there is exactly 1 lesson per unit.
/// A third unit of 30 words produces 3 lessons for a total of 5 lessons.
LearningPath _buildFixturePath() {
  // Unit 1: 10 body words → 1 lesson
  final bodyWords = List.generate(10, (i) => _word('Hand$i', i + 1));
  // Unit 2: 30 everyday words → 3 lessons
  final everydayWords = List.generate(30, (i) => _word('Word$i', i + 11));

  return LearningPath(
    language: 'de',
    levels: [
      PathLevel(
        number: 1,
        rankFrom: 1,
        rankTo: 500,
        units: [
          PathUnit(
            key: 'body',
            name: 'Body',
            categoryKey: 'body',
            lessons: [PathLesson(index: 0, unitName: 'Body', words: bodyWords)],
          ),
          PathUnit(
            key: 'everyday',
            name: 'Everyday words',
            categoryKey: null,
            lessons: [
              PathLesson(
                index: 0,
                unitName: 'Everyday words',
                words: everydayWords.sublist(0, 10),
              ),
              PathLesson(
                index: 1,
                unitName: 'Everyday words',
                words: everydayWords.sublist(10, 20),
              ),
              PathLesson(
                index: 2,
                unitName: 'Everyday words',
                words: everydayWords.sublist(20, 30),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

/// Pumps [PathWindingView] inside a minimal [MaterialApp] with the given
/// [textScaleFactor] and [brightness].
Future<void> _pumpWindingView(
  WidgetTester tester, {
  required LearningPath path,
  Set<LessonKey> completed = const {},
  String language = 'de',
  double textScaleFactor = 1.0,
  Brightness brightness = Brightness.light,
  String pathMode = 'guided',
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: brightness == Brightness.dark
          ? ThemeData.dark(useMaterial3: true)
          : ThemeData.light(useMaterial3: true),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScaleFactor)),
          child: SingleChildScrollView(
            child: SizedBox(
              width: 360, // simulated narrow phone width
              child: PathWindingView(
                path: path,
                completedLessons: completed,
                language: language,
                pathMode: pathMode,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  // Allow animation frames to settle.
  await tester.pump();
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  final LearningPath fixturePath = _buildFixturePath();

  group('PathWindingView', () {
    // ── layout / overflow ──────────────────────────────────────────────────

    testWidgets('T1 — renders without overflow at textScale 1.0', (
      tester,
    ) async {
      await _pumpWindingView(tester, path: fixturePath);
      // A FlutterError for overflow would surface here via takeException.
      expect(tester.takeException(), isNull);
    });

    testWidgets('T2 — renders without overflow at textScale 1.3', (
      tester,
    ) async {
      await _pumpWindingView(tester, path: fixturePath, textScaleFactor: 1.3);
      expect(tester.takeException(), isNull);
    });

    testWidgets('T3 — renders in dark mode without throwing', (tester) async {
      await _pumpWindingView(
        tester,
        path: fixturePath,
        brightness: Brightness.dark,
      );
      expect(tester.takeException(), isNull);
    });

    // ── node states ────────────────────────────────────────────────────────

    testWidgets('T4 — completed lessons show a check icon', (tester) async {
      // Mark the first lesson (body, lesson 0) as complete.
      const LessonKey doneKey = LessonKey(
        language: 'de',
        level: 1,
        unitKey: 'body',
        lessonIndex: 0,
      );
      await _pumpWindingView(tester, path: fixturePath, completed: {doneKey});
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('T5 — next lesson shows a play icon', (tester) async {
      // No lessons completed → first lesson is "next".
      await _pumpWindingView(tester, path: fixturePath);
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    });

    testWidgets('T6 — not-started lessons show their lesson number', (
      tester,
    ) async {
      // Use 'free' mode so no lessons are locked — in guided mode with nothing
      // completed all lessons except the first are locked and show a lock icon
      // instead of their number.  'free' mode disables locking so we can verify
      // that not-started nodes render the number text correctly.
      await _pumpWindingView(tester, path: fixturePath, pathMode: 'free');
      // Find the text widget inside a not-started node showing '2'.
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('T7 — trophy is rendered after the level', (tester) async {
      await _pumpWindingView(tester, path: fixturePath);
      // PathLevelTrophy renders an emoji_events icon.
      expect(
        find.byIcon(Icons.emoji_events_outlined), // unlit trophy
        findsOneWidget,
      );
    });

    testWidgets(
      'T8 — trophy lights up when all lessons in level are complete',
      (tester) async {
        final Set<LessonKey> allDone = {
          const LessonKey(
            language: 'de',
            level: 1,
            unitKey: 'body',
            lessonIndex: 0,
          ),
          const LessonKey(
            language: 'de',
            level: 1,
            unitKey: 'everyday',
            lessonIndex: 0,
          ),
          const LessonKey(
            language: 'de',
            level: 1,
            unitKey: 'everyday',
            lessonIndex: 1,
          ),
          const LessonKey(
            language: 'de',
            level: 1,
            unitKey: 'everyday',
            lessonIndex: 2,
          ),
        };
        await _pumpWindingView(tester, path: fixturePath, completed: allDone);
        // Lit trophy uses emoji_events_rounded (filled).
        expect(find.byIcon(Icons.emoji_events_rounded), findsOneWidget);
      },
    );
  });
}
