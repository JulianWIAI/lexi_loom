/// Widget tests for category framing and lesson disclosure in path tile view.
///
/// Verifies category color identity, Guided/Free locking, transparent
/// expansion and narrow-screen stability at the supported 1.6 text scale.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/features/learn/path/path_lesson.dart';
import 'package:lexi_loom/features/learn/path/path_lesson_tile.dart';
import 'package:lexi_loom/features/learn/path/path_unit.dart';
import 'package:lexi_loom/features/learn/path/path_unit_tile.dart';
import 'package:lexi_loom/features/learn/path/path_word.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';

/// Builds a unit with [lessonCount] lessons for a single category.
PathUnit _unit(String key, String name, int lessonCount) => PathUnit(
  key: key,
  name: name,
  categoryKey: key,
  lessons: [
    for (int index = 0; index < lessonCount; index++)
      PathLesson(
        index: index,
        unitName: name,
        words: const [
          PathWord(
            lemmaId: 1,
            text: 'word',
            pos: 'noun',
            freqRank: 1,
            englishGloss: 'meaning',
          ),
        ],
      ),
  ],
);

/// Pumps one or more unit cards with localization and narrow-phone metrics.
Future<void> _pumpUnit(
  WidgetTester tester,
  List<PathUnitTile> children, {
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: ListView(children: children),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('category tiles use distinct accents and level framing', (
    tester,
  ) async {
    await _pumpUnit(tester, [
      PathUnitTile(
        unit: _unit('animals', 'Animals', 1),
        level: 1,
        language: 'de',
        completedLessons: const {},
        pathMode: 'free',
      ),
      PathUnitTile(
        unit: _unit('clothing', 'Clothing & Fashion', 1),
        level: 1,
        language: 'de',
        completedLessons: const {},
        pathMode: 'free',
      ),
    ]);

    expect(find.text('First Steps — Animals'), findsOneWidget);
    expect(find.text('First Steps — Clothing & Fashion'), findsOneWidget);
    final List<Card> cards = tester
        .widgetList<Card>(find.byType(Card))
        .toList();
    expect(cards, hasLength(2));
    expect(cards[0].color, isNot(cards[1].color));
    expect(tester.takeException(), isNull);
  });

  testWidgets('tile view caps six lessons and expands all ten', (tester) async {
    final PathUnit unit = _unit('body', 'Body', 10);
    await _pumpUnit(tester, [
      PathUnitTile(
        unit: unit,
        level: 1,
        language: 'de',
        completedLessons: const {},
        pathMode: 'free',
      ),
    ], textScale: 1.6);

    expect(find.byType(PathLessonTile), findsNWidgets(6));
    expect(find.text('Show all 10 lessons'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Show all 10 lessons'));
    await tester.pump();

    expect(find.byType(PathLessonTile), findsNWidgets(10));
    expect(find.text('Show fewer'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Guided locks future tiles while Free opens them', (
    tester,
  ) async {
    final PathUnit unit = _unit('emotions', 'Emotions & Mind', 4);

    await _pumpUnit(tester, [
      PathUnitTile(
        unit: unit,
        level: 1,
        language: 'de',
        completedLessons: const {},
        pathMode: 'guided',
      ),
    ]);
    expect(find.byIcon(Icons.lock_outline), findsNWidgets(3));

    await _pumpUnit(tester, [
      PathUnitTile(
        unit: unit,
        level: 1,
        language: 'de',
        completedLessons: const {},
        pathMode: 'free',
      ),
    ]);
    expect(find.byIcon(Icons.lock_outline), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
