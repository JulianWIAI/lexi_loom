/// Tests category headword romanization from SQLite through the shared tile.
///
/// Covers the four added languages and each supported script display mode.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/data/models/headword.dart';
import 'package:lexi_loom/data/repositories/sqlite_category_repository.dart';
import 'package:lexi_loom/features/browse/headword_tile.dart';

import 'fixtures/db_builder.dart';

void main() {
  testWidgets(
    'category headwords render pack romanization in every display mode',
    (tester) async {
      const Map<String, ({String native, String latin})> words = {
        'zh': (native: '你好', latin: 'nǐ hǎo'),
        'ko': (native: '안녕하세요', latin: 'annyeonghaseyo'),
        'vi': (native: 'xin chào', latin: 'xin chao'),
        'ru': (native: 'привет', latin: 'privet'),
      };
      const List<String> modes = [
        kScriptDisplayNative,
        kScriptDisplayLatin,
        kScriptDisplayBoth,
      ];

      for (final MapEntry<String, ({String native, String latin})> entry
          in words.entries) {
        final baseDb = DbBuilder.buildFromFixture('base');
        final packDb = DbBuilder.buildFromFixture('pack_en');
        addTearDown(baseDb.close);
        addTearDown(packDb.close);

        packDb.execute(
          '''
          UPDATE lemma
          SET text = ?, text_sort = ?, text_unaccented = ?, romaji = ?
          WHERE id = 23
          ''',
          [
            entry.value.native,
            entry.value.native,
            entry.value.native,
            entry.value.latin,
          ],
        );

        final SqliteCategoryRepository repository = SqliteCategoryRepository(
          baseDb: baseDb,
          packDb: packDb,
        );
        final List<Headword> headwords = await repository
            .listHeadwordsForCategory(categoryId: 1, coreOnly: false);
        final Headword headword = headwords.firstWhere(
          (word) => word.text == entry.value.native,
        );

        expect(headword.romaji, entry.value.latin);

        for (final String mode in modes) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: HeadwordTile(
                  headword: headword,
                  dictLang: entry.key,
                  scriptDisplayMode: mode,
                  onTap: () {},
                ),
              ),
            ),
          );

          if (mode == kScriptDisplayNative) {
            expect(find.text(entry.value.native), findsOneWidget);
            expect(find.text(entry.value.latin), findsNothing);
          } else if (mode == kScriptDisplayLatin) {
            expect(find.text(entry.value.latin), findsOneWidget);
            expect(find.text(entry.value.native), findsNothing);
          } else {
            expect(find.text(entry.value.native), findsOneWidget);
            expect(find.text(entry.value.latin), findsOneWidget);
          }
        }
      }
    },
  );
}
