/// Widget test for the lesson-to-list name field with the software keyboard open.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/features/learn/path/path_lesson.dart';
import 'package:lexi_loom/features/learn/path/path_unit.dart';
import 'package:lexi_loom/features/learn/path/path_unit_tile.dart';
import 'package:lexi_loom/features/learn/path/path_word.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';

import 'fixtures/fake_user_repositories.dart';

void main() {
  testWidgets('lesson-to-list input and save action stay above keyboard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [...fakeVocabListRepoOverrides()],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: PathUnitTile(
              unit: PathUnit(
                key: 'basics',
                name: 'Basics',
                lessons: [
                  PathLesson(
                    index: 0,
                    unitName: 'Basics',
                    words: const [
                      PathWord(
                        lemmaId: 1,
                        text: 'hello',
                        pos: 'noun',
                        freqRank: 1,
                        englishGloss: 'greeting',
                      ),
                    ],
                  ),
                ],
              ),
              level: 1,
              language: 'en',
              completedLessons: const {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.takeException(),
      isNull,
      reason: 'Path tile must render before opening the save sheet.',
    );
    await tester.tap(find.byTooltip('Save unit as study list'));
    await tester.pumpAndSettle();
    expect(
      tester.takeException(),
      isNull,
      reason: 'Save sheet must render before the keyboard opens.',
    );

    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();

    final double keyboardTop = 480 - 280;
    final Rect inputRect = tester.getRect(find.byType(TextField));
    final Rect saveButtonRect = tester.getRect(
      find.widgetWithText(FilledButton, 'Save'),
    );
    expect(inputRect.top, greaterThanOrEqualTo(0));
    expect(inputRect.bottom, lessThanOrEqualTo(keyboardTop));
    expect(saveButtonRect.bottom, lessThanOrEqualTo(keyboardTop));
    expect(
      tester.widget<TextField>(find.byType(TextField)).focusNode?.hasFocus,
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });
}
