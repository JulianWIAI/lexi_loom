/// Widget test for immediate, count-aware category save feedback.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lexi_loom/data/category_headwords_provider.dart';
import 'package:lexi_loom/data/models/headword.dart';
import 'package:lexi_loom/features/categories/category_detail_args.dart';
import 'package:lexi_loom/features/categories/category_detail_screen.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';

import 'fixtures/fake_user_repositories.dart';

void main() {
  testWidgets('category add action confirms the saved word count', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final FakeVocabListRepository lists = FakeVocabListRepository();
    const List<Headword> words = [
      Headword(
        text: 'Katze',
        textSort: 'katze',
        isCore: true,
        posList: ['noun'],
        freqRank: 100,
      ),
      Headword(
        text: 'Hund',
        textSort: 'hund',
        isCore: true,
        posList: ['noun'],
        freqRank: 101,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          vocabListRepositoryTestOverride(lists),
          categoryHeadwordsProvider.overrideWith((ref, args) async => words),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const CategoryDetailScreen(
            args: CategoryDetailArgs(
              categoryId: 7,
              categoryName: 'Animals',
              dictLang: 'de',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Save category as study list'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Added 2 words to “Animals”'), findsOneWidget);
  });
}
