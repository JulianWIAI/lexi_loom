/// Widget tests for the lesson-route entry points (Bug A regression guard).
///
/// Verifies three things:
///   1. [LessonScreen] renders without a [ProviderException] / [UnimplementedError]
///      when the route supplies both [lessonArgsProvider] and [lessonFlowProvider]
///      overrides in a [ProviderScope].
///   2. Tapping the "next" node in [PathWindingView] in guided mode pushes the
///      lesson route and delivers a valid [LessonArgs] via [GoRouterState.extra].
///   3. Tapping a node in free mode (all unlocked) also pushes the lesson route
///      with valid [LessonArgs].
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/data/repositories/path_progress_repository.dart';
import 'package:lexi_loom/features/learn/lesson/lesson_args.dart';
import 'package:lexi_loom/features/learn/lesson/lesson_flow_notifier.dart';
import 'package:lexi_loom/features/learn/lesson/lesson_screen.dart';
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

/// Minimal path: one level, one unit, two lessons (so lesson 2 is locked in
/// guided mode and unlocked in free mode).
LearningPath _buildFixturePath() {
  final words = List.generate(
    10,
    (i) => PathWord(
      lemmaId: i + 1,
      text: 'Word$i',
      pos: 'noun',
      freqRank: i + 1,
      englishGloss: 'meaning $i',
    ),
  );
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
            lessons: [
              PathLesson(index: 0, unitName: 'Body', words: words),
              PathLesson(index: 1, unitName: 'Body', words: words),
            ],
          ),
        ],
      ),
    ],
  );
}

/// Advances time without calling [WidgetTester.pumpAndSettle].
///
/// GoRouter uses continuous animations that cause [pumpAndSettle] to time out.
/// Pumping a fixed number of short frames is equivalent in practice: enough
/// for routing to initialise, without getting caught in an animation loop.
Future<void> _pump(WidgetTester tester) async {
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Pumps [PathWindingView] inside a [GoRouter]-backed [MaterialApp] that
/// captures the last pushed route name and [LessonArgs].
Future<({String? route, LessonArgs? args})> _pumpWindingAndTapNext(
  WidgetTester tester, {
  String pathMode = 'guided',
  Set<LessonKey> completed = const {},
}) async {
  String? capturedRoute;
  LessonArgs? capturedArgs;

  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              width: 360,
              child: PathWindingView(
                path: _buildFixturePath(),
                completedLessons: completed,
                language: 'de',
                pathMode: pathMode,
              ),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/lesson',
        name: kRouteLesson,
        builder: (context, state) {
          capturedRoute = kRouteLesson;
          capturedArgs = state.extra as LessonArgs?;
          return const SizedBox();
        },
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp.router(
        routerConfig: router,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
  await _pump(tester); // let GoRouter finish its initial navigation

  // In guided mode, lesson 1 is "next" (play icon); lesson 2 is locked.
  // In free mode, lesson 1 is "next" (play icon); lesson 2 is "not started".
  // Either way the first play_arrow_rounded icon belongs to an unlocked node.
  await tester.tap(find.byIcon(Icons.play_arrow_rounded).first);
  await _pump(tester); // let GoRouter push the lesson route

  return (route: capturedRoute, args: capturedArgs);
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('Lesson route — Bug A regression guard', () {
    // ── Test 1: LessonScreen renders when both providers are overridden ──────

    testWidgets(
      'LessonScreen builds without ProviderException when route supplies both overrides',
      (tester) async {
        final args = LessonArgs(
          language: 'de',
          level: 1,
          unitKey: 'body',
          unitName: 'Body',
          lessonIndex: 0,
          words: [
            PathWord(
              lemmaId: 1,
              text: 'Hund',
              pos: 'noun',
              freqRank: 1,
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
            child: MaterialApp(
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              home: const LessonScreen(),
            ),
          ),
        );
        await tester.pump();

        // No ProviderException / UnimplementedError must be thrown.
        expect(tester.takeException(), isNull);
        expect(find.byType(LessonScreen), findsOneWidget);
      },
    );

    // ── Test 2: guided mode — node tap passes LessonArgs ────────────────────

    testWidgets(
      'PathWindingView node tap in guided mode pushes lesson route with LessonArgs',
      (tester) async {
        final result = await _pumpWindingAndTapNext(tester, pathMode: 'guided');

        expect(
          result.route,
          kRouteLesson,
          reason: 'Should push the lesson named route',
        );
        expect(
          result.args,
          isA<LessonArgs>(),
          reason: 'Route extra must be a LessonArgs',
        );
        expect(result.args?.language, 'de');
        expect(result.args?.level, 1);
      },
    );

    // ── Test 3: free mode — every node is unlocked and tappable ─────────────

    testWidgets(
      'PathWindingView node tap in free mode pushes lesson route with LessonArgs',
      (tester) async {
        final result = await _pumpWindingAndTapNext(tester, pathMode: 'free');

        expect(
          result.route,
          kRouteLesson,
          reason: 'Free mode must also push the lesson named route',
        );
        expect(result.args, isA<LessonArgs>());
        expect(result.args?.language, 'de');
      },
    );
  });
}
