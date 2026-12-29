/// Widget tests for compact learning-path previews and Continue navigation.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:lexi_loom/core/router.dart';
import 'package:lexi_loom/data/pack_manager.dart';
import 'package:lexi_loom/data/pack_manager_provider.dart';
import 'package:lexi_loom/data/repositories/path_progress_repository.dart';
import 'package:lexi_loom/data/settings_providers.dart';
import 'package:lexi_loom/features/learn/lesson/lesson_args.dart';
import 'package:lexi_loom/features/learn/path/learning_path.dart';
import 'package:lexi_loom/features/learn/path/path_lesson.dart';
import 'package:lexi_loom/features/learn/path/path_level.dart';
import 'package:lexi_loom/features/learn/path/path_lesson_node.dart';
import 'package:lexi_loom/features/learn/path/path_repository_provider.dart';
import 'package:lexi_loom/features/learn/path/path_section.dart';
import 'package:lexi_loom/features/learn/path/path_unit.dart';
import 'package:lexi_loom/features/learn/path/path_word.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';

import 'fixtures/db_builder.dart';
import 'fixtures/stub_pack_manager.dart';

LearningPath _buildPath(String language, {int lessonCount = 10}) {
  final List<PathWord> words = List.generate(
    10,
    (int index) => PathWord(
      lemmaId: index + 1,
      text: 'Word$index',
      pos: 'noun',
      freqRank: index + 1,
      englishGloss: 'meaning $index',
    ),
  );
  return LearningPath(
    language: language,
    levels: [
      PathLevel(
        number: 1,
        rankFrom: 1,
        rankTo: 500,
        units: [
          PathUnit(
            key: 'basics',
            name: 'Basics',
            categoryKey: null,
            lessons: [
              for (int index = 0; index < lessonCount; index++)
                PathLesson(index: index, unitName: 'Basics', words: words),
            ],
          ),
        ],
      ),
    ],
  );
}

Future<void> _pumpFrames(WidgetTester tester) async {
  for (int frame = 0; frame < 8; frame++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  testWidgets('Learn path caps the preview and expands all 54 lessons', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final Database baseDb = DbBuilder.buildFromFixture('base');
    final Database packDb = DbBuilder.buildFromFixture('pack_fr');
    addTearDown(baseDb.close);
    addTearDown(packDb.close);
    final PackManager packManager = PackManager.forTest(
      baseDb: baseDb,
      packDbs: {'fr': packDb},
      availableLanguages: const [],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          packManagerProvider.overrideWith(
            () => StubPackManagerNotifier(packManager),
          ),
          learningPathProvider('fr')
              .overrideWith((ref) async => _buildPath('fr', lessonCount: 54)),
          completedLessonsProvider('fr')
              .overrideWith((ref) => Stream.value(const <LessonKey>{})),
          pathModeProvider('fr').overrideWith((ref) async => 'guided'),
        ],
        child: MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ListView(children: [PathSection(language: 'fr')]),
          ),
        ),
      ),
    );
    await _pumpFrames(tester);

    expect(find.byType(PathLessonNode), findsNWidgets(4));
    expect(find.text('Guided'), findsOneWidget);
    expect(find.text('Free'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    expect(find.text('Show all 54 lessons'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Show all 54 lessons'));
    await _pumpFrames(tester);

    expect(find.byType(PathLessonNode), findsNWidgets(54));
    expect(find.text('Show fewer'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey<String>('path-level-header-1')));
    await _pumpFrames(tester);
    expect(find.byType(PathLessonNode), findsNWidgets(4));
  });

  testWidgets('Continue opens the first incomplete lesson directly', (
    tester,
  ) async {
    const LessonKey completedFirstLesson = LessonKey(
      language: 'fr',
      level: 1,
      unitKey: 'basics',
      lessonIndex: 0,
    );
    final Database baseDb = DbBuilder.buildFromFixture('base');
    final Database packDb = DbBuilder.buildFromFixture('pack_fr');
    addTearDown(baseDb.close);
    addTearDown(packDb.close);
    final PackManager packManager = PackManager.forTest(
      baseDb: baseDb,
      packDbs: {'fr': packDb},
      availableLanguages: const [],
    );
    LessonArgs? openedLesson;
    final GoRouter router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: ListView(children: [PathSection(language: 'fr')]),
          ),
        ),
        GoRoute(
          path: '/lesson',
          name: kRouteLesson,
          builder: (context, state) {
            openedLesson = state.extra as LessonArgs?;
            return const Scaffold(body: Text('Lesson opened'));
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          packManagerProvider.overrideWith(
            () => StubPackManagerNotifier(packManager),
          ),
          learningPathProvider('fr')
              .overrideWith((ref) async => _buildPath('fr')),
          completedLessonsProvider('fr')
              .overrideWith((ref) => Stream.value({completedFirstLesson})),
          pathModeProvider('fr').overrideWith((ref) async => 'guided'),
        ],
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
    await _pumpFrames(tester);
    await tester.tap(find.text('Continue'));
    await _pumpFrames(tester);

    expect(find.text('Lesson opened'), findsOneWidget);
    expect(openedLesson?.lessonIndex, 1);
    expect(openedLesson?.level, 1);
  });
}
