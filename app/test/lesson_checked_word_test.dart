/// Tests that checked lesson words enter the saved vocabulary and practice pool.
///
/// Both Guided and Free path preferences use the same lesson route and save
/// behavior.
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lexi_loom/data/repositories/drift_vocab_repository.dart';
import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/data/user_database_provider.dart';
import 'package:lexi_loom/features/learn/lesson/lesson_args.dart';
import 'package:lexi_loom/features/learn/lesson/lesson_flow_notifier.dart';
import 'package:lexi_loom/features/learn/lesson/lesson_screen.dart';
import 'package:lexi_loom/features/learn/path/path_word.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';

void main() {
  for (final String pathMode in ['guided', 'free']) {
    testWidgets('checked word enters trainer in $pathMode path mode', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'path_mode_de': pathMode});
      final UserDatabase db = UserDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final DriftVocabRepository vocab = DriftVocabRepository(db);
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
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            lessonArgsProvider.overrideWithValue(args),
            lessonFlowProvider.overrideWith(LessonFlowNotifier.new),
            vocabRepositoryProvider.overrideWithValue(vocab),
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
      await tester.tap(find.text('Mark as learned'));
      await tester.pumpAndSettle();

      expect(find.text('Learned'), findsOneWidget);
      final List<VocabEntry> saved = await vocab.findByWord('de', 'Hand');
      expect(saved, hasLength(1));
      expect(saved.single.learnedAt, isNotNull);
      expect(saved.single.categoryName, 'Body');

      final int endOfTodayMs = DateTime.now()
          .add(const Duration(days: 1))
          .millisecondsSinceEpoch;
      final List<VocabEntry> trainerEntries = await vocab.findSessionEntries(
        language: 'de',
        cap: 10,
        dueBefore: endOfTodayMs,
      );
      expect(trainerEntries.map((entry) => entry.headwordText), ['Hand']);
    });
  }
}
