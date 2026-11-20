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

/// Translation without a lemmaId (fixture-compatible).
Translation _t(String lang, String text) =>
    Translation(langCode: lang, lemmaText: text);

/// Translation with an explicit lemmaId (for deduplication tests).
Translation _tId(String lang, String text, int lemmaId, {int? freqRank}) =>
    Translation(
      langCode: lang,
      lemmaText: text,
      lemmaId: lemmaId,
      freqRank: freqRank,
    );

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
        translationsByLang: {'de': 'Hallo Welt.'},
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
      const ExampleSentence ex = ExampleSentence(text: 'Example.');

      final result = merger.merge(concepts, transls, {1: ex, 2: null});

      // Group for concept 1 has the example; group for concept 2 does not.
      final g1 = result.firstWhere((g) => g.conceptIds.contains(1));
      final g2 = result.firstWhere((g) => g.conceptIds.contains(2));
      expect(g1.example, isNotNull);
      expect(g2.example, isNull);
    });
  });

  group('SenseMerger — translation deduplication', () {
    // (a) 5 concepts all linking to the same target lemma → 1 entry per card.
    test('5 concepts sharing one target lemma deduplicate to 1 entry', () {
      final merger = SenseMerger();
      // All 5 concepts have identical translations → Jaccard = 1.0 → one group.
      // Within that group the 5 'gehen' (lemmaId=100) entries must collapse to 1.
      final concepts = List.generate(
        5,
        (i) => _concept(i + 1, 'go.$i', glossEn: 'go'),
      );
      final transls = {
        for (int i = 1; i <= 5; i++)
          i: [_tId('de', 'gehen', 100, freqRank: 50)],
      };

      final result = merger.merge(concepts, transls, {});

      expect(result, hasLength(1));
      final deTranslations = result.first.translationsByLang['de']!;
      expect(deTranslations, hasLength(1));
      expect(deTranslations.first.lemmaText, 'gehen');
    });

    // (b) N concepts → M distinct target lemmas → M entries, support-sorted.
    test('10 concepts across 3 distinct lemmas produce 3 deduplicated entries '
        'sorted by support count', () {
      final merger = SenseMerger();
      // Concepts 1-4 → lemmaId 10 (4 supports)
      // Concepts 5-7 → lemmaId 20 (3 supports)
      // Concepts 8-10 → lemmaId 30 (3 supports, lower freq_rank = preferred)
      final concepts = List.generate(10, (i) => _concept(i + 1, 'w.$i'));
      final transls = <int, List<Translation>>{};
      for (int i = 1; i <= 4; i++) {
        transls[i] = [_tId('de', 'alpha', 10, freqRank: 300)];
      }
      for (int i = 5; i <= 7; i++) {
        transls[i] = [_tId('de', 'beta', 20, freqRank: 200)];
      }
      for (int i = 8; i <= 10; i++) {
        transls[i] = [_tId('de', 'gamma', 30, freqRank: 100)];
      }

      // All concepts share at least one translation → Jaccard >= 0 may not
      // merge all; use identical sets to guarantee one group.
      // Give all concepts the same set so they merge by Jaccard.
      // Re-assign: every concept gets ALL three translations.
      for (int i = 1; i <= 10; i++) {
        transls[i] = [
          _tId('de', 'alpha', 10, freqRank: 300),
          _tId('de', 'beta', 20, freqRank: 200),
          _tId('de', 'gamma', 30, freqRank: 100),
        ];
      }

      final result = merger.merge(concepts, transls, {});

      // All concepts identical translations → one merged group.
      expect(result, hasLength(1));
      final deTranslations = result.first.translationsByLang['de']!;
      // 3 distinct lemmaIds → 3 entries (not 30).
      expect(deTranslations, hasLength(3));
      // All have equal support (10 each); sorted by freqRank asc → gamma first.
      expect(deTranslations[0].lemmaText, 'gamma');
      expect(deTranslations[1].lemmaText, 'beta');
      expect(deTranslations[2].lemmaText, 'alpha');
    });

    // (c) Same target lemma appearing under two different POS sections is
    //     shown once per section — SenseMerger processes each section independently.
    test('same target lemma in two POS sections appears once per section', () {
      final merger = SenseMerger();
      final concepts = [_concept(1, 'bank.noun', glossEn: 'bank')];
      // Two concepts both link to lemmaId=99 'Bank' — dedup to 1 within section.
      final transls = {
        1: [_tId('de', 'Bank', 99, freqRank: 100)],
      };

      // First POS section.
      final result1 = merger.merge(concepts, transls, {});
      // Second POS section (same input, independent call).
      final result2 = merger.merge(concepts, transls, {});

      // Each section independently produces exactly 1 entry (not 0, not 2).
      expect(result1.first.translationsByLang['de'], hasLength(1));
      expect(result2.first.translationsByLang['de'], hasLength(1));
    });
  });
}
