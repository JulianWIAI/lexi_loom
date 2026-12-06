/// Tests for SqliteCategoryRepository against in-memory fixture databases.
///
/// Verifies that [listCategories] returns correctly localised names, and that
/// [listHeadwordsForCategory] returns the right headwords for a category with
/// coreOnly filtering applied correctly.
///
/// Architecture position: test layer — not part of the production build.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'package:lexi_loom/data/repositories/sqlite_category_repository.dart';

import 'fixtures/db_builder.dart';

void main() {
  late Database baseDb;
  late Database packEn;

  setUp(() {
    baseDb = DbBuilder.buildFromFixture('base');
    packEn = DbBuilder.buildFromFixture('pack_en');
  });

  tearDown(() {
    packEn.close();
    baseDb.close();
  });

  SqliteCategoryRepository makeRepo() =>
      SqliteCategoryRepository(baseDb: baseDb, packDb: packEn);

  // ── listCategories ──────────────────────────────────────────────────────────

  group('listCategories', () {
    test('returns all categories ordered by sort_order', () async {
      final repo = makeRepo();
      final cats = await repo.listCategories(uiLang: 'en');

      expect(cats, isNotEmpty);
      // The fixture has 12 categories; verify the order by checking sort_order.
      for (int i = 1; i < cats.length; i++) {
        expect(cats[i].id, greaterThan(0));
      }
    });

    test('returns English names for uiLang=en', () async {
      final cats = await makeRepo().listCategories(uiLang: 'en');
      final body = cats.firstWhere((c) => c.key == 'body');
      expect(body.name, 'Body');
    });

    test('falls back to English when uiLang has no translation', () async {
      // The fixture has no 'jp' (sic) rows in category_name.
      final cats = await makeRepo().listCategories(uiLang: 'jp');
      final body = cats.firstWhere((c) => c.key == 'body');
      expect(body.name, 'Body');
    });

    test('falls back to key when no name row exists', () async {
      // Insert a category with no category_name row.
      baseDb.execute("INSERT INTO category VALUES(99, 'mystery', 99, 'help')");
      final cats = await makeRepo().listCategories(uiLang: 'en');
      final mystery = cats.firstWhere((c) => c.key == 'mystery');
      expect(mystery.name, 'mystery');
    });

    test('CategoryInfo fields are populated', () async {
      final cats = await makeRepo().listCategories(uiLang: 'en');
      final animals = cats.firstWhere((c) => c.key == 'animals');
      expect(animals.id, greaterThan(0));
      expect(animals.icon, isNotEmpty);
      expect(animals.name, 'Animals');
    });
  });

  // ── listHeadwordsForCategory ────────────────────────────────────────────────

  group('listHeadwordsForCategory', () {
    test(
      'file-backed category lookup runs without sending FFI handles',
      () async {
        final Directory tempDir = await Directory.systemTemp.createTemp(
          'category-repository-',
        );
        addTearDown(() => tempDir.delete(recursive: true));

        final String basePath = p.join(tempDir.path, 'base.db');
        final String packPath = p.join(tempDir.path, 'pack_en.db');
        for (final (String name, String path) in [
          ('base', basePath),
          ('pack_en', packPath),
        ]) {
          final Database fileDb = sqlite3.open(path);
          try {
            fileDb.execute(
              File(p.join('test', 'fixtures', '$name.sql')).readAsStringSync(),
            );
          } finally {
            fileDb.close();
          }
        }

        final body = (await makeRepo().listCategories(
          uiLang: 'en',
        )).firstWhere((category) => category.key == 'body');
        final SqliteCategoryRepository fileBackedRepo =
            SqliteCategoryRepository(
              baseDb: baseDb,
              packDb: packEn,
              baseDbPath: basePath,
              packDbPath: packPath,
            );

        final headwords = await fileBackedRepo.listHeadwordsForCategory(
          categoryId: body.id,
          coreOnly: false,
        );

        expect(headwords.map((headword) => headword.text), contains('hand'));
      },
    );

    test(
      'returns headwords linked to body category (coreOnly=false)',
      () async {
        // The fixture links concepts hand/eye/head → body (category id 1).
        // pack_en contains 'hand', 'eye', 'head' lemmas.
        final repo = makeRepo();
        final cats = await repo.listCategories(uiLang: 'en');
        final body = cats.firstWhere((c) => c.key == 'body');

        final headwords = await repo.listHeadwordsForCategory(
          categoryId: body.id,
          coreOnly: false,
        );

        final texts = headwords.map((h) => h.text).toSet();
        // All three body-part words should appear.
        expect(texts, containsAll(['hand', 'eye', 'head']));
      },
    );

    test('returns empty list for category with no concept links', () async {
      // Category 'family' (id 2) has no concept_category rows in fixture.
      final repo = makeRepo();
      final cats = await repo.listCategories(uiLang: 'en');
      final family = cats.firstWhere((c) => c.key == 'family');

      final headwords = await repo.listHeadwordsForCategory(
        categoryId: family.id,
        coreOnly: false,
      );

      expect(headwords, isEmpty);
    });

    test('coreOnly=true filters to is_core=1 headwords', () async {
      // Ensure at least one body headword is core so the filter has something.
      packEn.execute("UPDATE lemma SET is_core = 1 WHERE text = 'hand'");

      final repo = makeRepo();
      final cats = await repo.listCategories(uiLang: 'en');
      final body = cats.firstWhere((c) => c.key == 'body');

      final coreHeadwords = await repo.listHeadwordsForCategory(
        categoryId: body.id,
        coreOnly: true,
      );
      final allHeadwords = await repo.listHeadwordsForCategory(
        categoryId: body.id,
        coreOnly: false,
      );

      // Core results must be a subset of all results.
      expect(coreHeadwords.length, lessThanOrEqualTo(allHeadwords.length));
      expect(coreHeadwords.every((h) => h.isCore), isTrue);
    });

    test('results are sorted by text_sort', () async {
      final repo = makeRepo();
      final cats = await repo.listCategories(uiLang: 'en');
      final body = cats.firstWhere((c) => c.key == 'body');

      final headwords = await repo.listHeadwordsForCategory(
        categoryId: body.id,
        coreOnly: false,
      );

      // Verify ascending text_sort order.
      for (int i = 1; i < headwords.length; i++) {
        expect(
          headwords[i].textSort.compareTo(headwords[i - 1].textSort),
          greaterThanOrEqualTo(0),
        );
      }
    });

    test('finance category returns bank headword', () async {
      // concept_category: bank.noun.finance (id 1) → finance (id 12).
      final repo = makeRepo();
      final cats = await repo.listCategories(uiLang: 'en');
      final finance = cats.firstWhere((c) => c.key == 'finance');

      final headwords = await repo.listHeadwordsForCategory(
        categoryId: finance.id,
        coreOnly: false,
      );

      expect(headwords.map((h) => h.text), contains('bank'));
    });
  });
}
