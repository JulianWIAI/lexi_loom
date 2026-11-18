/// Unit tests for [SenseMerger].
///
/// All tests are pure Dart — no database access.  Concept, translation and
/// example objects are built inline so the tests are fast and deterministic.
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/data/models/concept_info.dart';
import 'package:lexi_loom/data/models/example_sentence.dart';
import 'package:lexi_loom/data/models/translation.dart';
import 'package:lexi_loom/data/repositories/sense_merger.dart';

// ── Helpers ──────────────────────────────────────────────────────────────────

ConceptInfo _concept(int id, String key, {String? glossEn}) =>
    ConceptInfo(id: id, stableKey: key, glossEn: glossEn, pos: null);

Translation _t(String lang, String text) =>
    Translation(langCode: lang, lemmaText: text);

void main() {
  group('SenseMerger — no translations', () {
    test('empty concept list returns empty groups', () {
      final merger = SenseMerger();
      final result = merger.merge([], {}, {});
      expect(result, isEmpty);
    });

    test('single concept with no translations → no-translation group', () {
      final merger = SenseMerger();
      final concepts = [_concept(1, 'foo.noun', glossEn: 'foo')];
      final result = merger.merge(concepts, {}, {});

      expect(result, hasLength(1));
      expect(result.first.isNoTranslation, isTrue);
      expect(result.first.conceptIds, {1});
    });

    test('all concepts without translations → one no-translation group', () {
      final merger = SenseMerger();
      final concepts = [
        _concept(1, 'a.noun', glossEn: 'a'),
        _concept(2, 'b.noun', glossEn: 'b'),
      ];
      final result = merger.merge(concepts, {}, {});

      expect(result, hasLength(1));
      expect(result.first.isNoTranslation, isTrue);
      expect(result.first.conceptIds, {1, 2});
    });
  });

  group('SenseMerger — distinct translations → separate groups', () {
    test('two concepts with no shared translations produce two groups', () {
      final merger = SenseMerger();
      final concepts = [
        _concept(1, 'bank.finance', glossEn: 'financial institution'),
        _concept(2, 'bank.river', glossEn: 'river bank'),
      ];
      final transls = {
        1: [_t('de', 'Bank'), _t('es', 'banco')],
        2: [_t('de', 'Ufer'), _t('es', 'orilla')],
      };

      final result = merger.merge(concepts, transls, {});

      // Jaccard({de:bank, es:banco}, {de:ufer, es:orilla}) = 0/4 = 0 < 0.6
      expect(result, hasLength(2));
      expect(result.every((g) => !g.isNoTranslation), isTrue);
      expect(result.map((g) => g.conceptIds), [
        {1},
        {2},
      ]);
    });

    test('group labels contain up to 3 English glosses', () {
      final merger = SenseMerger();
      final concepts = [
        _concept(1, 'a', glossEn: 'gloss A'),
        _concept(2, 'b', glossEn: 'gloss B'),
        _concept(3, 'c', glossEn: 'gloss C'),
        _concept(4, 'd', glossEn: 'gloss D'),
      ];
      // All have translations in separate langs → all separate groups.
      final transls = {
        1: [_t('de', 'alpha')],
        2: [_t('de', 'beta')],
        3: [_t('de', 'gamma')],
        4: [_t('de', 'delta')],
      };

      final result = merger.merge(concepts, transls, {});

      // 4 separate groups; each label is a single gloss.
      expect(result, hasLength(4));
      expect(result[0].label, 'gloss A');
    });
  });

  group('SenseMerger — identical translations → merged group', () {
    test('two concepts with identical translations merge into one group', () {
      final merger = SenseMerger();
      final concepts = [
        _concept(1, 'syn1', glossEn: 'first'),
        _concept(2, 'syn2', glossEn: 'second'),
      ];
      // Both map to the exact same German and Spanish words.
      final transls = {
        1: [_t('de', 'gleich'), _t('es', 'igual')],
        2: [_t('de', 'gleich'), _t('es', 'igual')],
      };

      final result = merger.merge(concepts, transls, {});

      // Jaccard = 2/2 = 1.0 >= 0.6 → merged.
      expect(result, hasLength(1));
      expect(result.first.conceptIds, {1, 2});
      expect(result.first.isNoTranslation, isFalse);
    });

    test('merged group label contains up to 3 glosses joined with comma', () {
      final merger = SenseMerger();
      final concepts = [
        _concept(1, 'x', glossEn: 'first'),
        _concept(2, 'y', glossEn: 'second'),
        _concept(3, 'z', glossEn: 'third'),
      ];
      final transls = {
        1: [_t('de', 'wort')],
        2: [_t('de', 'wort')],
        3: [_t('de', 'wort')],
      };

      final result = merger.merge(concepts, transls, {});

      expect(result, hasLength(1));
      expect(result.first.label, contains('first'));
      expect(result.first.label, contains('second'));
      expect(result.first.label, contains('third'));
    });
  });

  group('SenseMerger — mixed translated and untranslated', () {
    test('untranslated concept goes to no-translation group at the end', () {
      final merger = SenseMerger();
      final concepts = [
        _concept(1, 'known', glossEn: 'known'),
        _concept(2, 'unknown', glossEn: 'unknown'),
      ];
      final transls = {
        1: [_t('de', 'bekannt')],
        // concept 2 has no translations
      };

      final result = merger.merge(concepts, transls, {});

      expect(result, hasLength(2));
      expect(result.first.isNoTranslation, isFalse);
      expect(result.first.conceptIds, {1});
      expect(result.last.isNoTranslation, isTrue);
      expect(result.last.conceptIds, {2});
    });

    test('no-translation group label is "No direct translation"', () {
      final merger = SenseMerger();
      final concepts = [_concept(1, 'nope')];
      final result = merger.merge(concepts, {}, {});

      expect(result.single.label, 'No direct translation');
    });
  });

  group('SenseMerger — example assignment', () {
    test('example for a concept appears in its group', () {
      final merger = SenseMerger();
      final concepts = [_concept(1, 'a', glossEn: 'a')];
      final transls = {
        1: [_t('de', 'alpha')],
      };
      const ExampleSentence ex = ExampleSentence(
        text: 'Hello world.',
        translationText: 'Hallo Welt.',
      );

      final result = merger.merge(concepts, transls, {1: ex});

      expect(result.single.example, isNotNull);
      expect(result.single.example!.text, 'Hello world.');
    });

    test('example for one concept does not appear in another group', () {
      final merger = SenseMerger();
      final concepts = [
        _concept(1, 'a', glossEn: 'a'),
        _concept(2, 'b', glossEn: 'b'),
      ];
      final transls = {
        1: [_t('de', 'alpha')],
        2: [_t('de', 'beta')],
      };
      const ExampleSentence ex = ExampleSentence(
        text: 'Example.',
        translationText: null,
      );

      final result = merger.merge(concepts, transls, {1: ex, 2: null});

      // Group for concept 1 has the example; group for concept 2 does not.
      final g1 = result.firstWhere((g) => g.conceptIds.contains(1));
      final g2 = result.firstWhere((g) => g.conceptIds.contains(2));
      expect(g1.example, isNotNull);
      expect(g2.example, isNull);
    });
  });
}
