/// Unit tests for [WordSimilarity].
///
/// Covers: known similar pairs, known negative pairs, normalization
/// (case, diacritics, articles), Japanese romaji path, edge cases.
///
/// Architecture position: test layer.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lexi_loom/services/word_similarity.dart';

void main() {
  group('WordSimilarity.compute', () {
    // ── Known similar pairs (Familie/family cluster) ─────────────────────────

    test('family vs familie → high similarity', () {
      final r = WordSimilarity.compute('family', 'Familie');
      expect(r.level, SimilarityLevel.high);
    });

    test('family vs famille → high similarity', () {
      final r = WordSimilarity.compute('family', 'famille');
      expect(r.level, SimilarityLevel.high);
    });

    test('family vs familia → high similarity', () {
      final r = WordSimilarity.compute('family', 'familia');
      expect(r.level, SimilarityLevel.high);
    });

    // ── Negative example (house vs maison) ───────────────────────────────────

    test('house vs maison → no similarity', () {
      final r = WordSimilarity.compute('house', 'maison');
      expect(r.level, SimilarityLevel.none);
    });

    // ── Identical words after normalization ───────────────────────────────────

    test('bank vs Bank → high (case fold)', () {
      final r = WordSimilarity.compute('bank', 'Bank');
      expect(r.level, SimilarityLevel.high);
      expect(r.score, closeTo(1.0, 0.001));
    });

    test('identical strings → high, score 1.0', () {
      final r = WordSimilarity.compute('water', 'water');
      expect(r.level, SimilarityLevel.high);
      expect(r.score, 1.0);
    });

    // ── Diacritic normalization ───────────────────────────────────────────────

    test('Schüler (ü→u) vs schuler → high', () {
      // Schüler normalizes to "schuler"; schuler is already normalized.
      final r = WordSimilarity.compute('Schüler', 'schuler');
      expect(r.level, SimilarityLevel.high);
    });

    test('Straße (ß→ss) vs strasse → high', () {
      final r = WordSimilarity.compute('Straße', 'strasse');
      expect(r.level, SimilarityLevel.high);
    });

    test('café vs cafe → high', () {
      final r = WordSimilarity.compute('café', 'cafe');
      expect(r.level, SimilarityLevel.high);
    });

    // ── Article stripping ─────────────────────────────────────────────────────

    test('die Bank vs banco → maybe (partial overlap after article strip)', () {
      // "die Bank" normalizes to "bank" (article stripped); "banco" stays.
      // Levenshtein("bank","banco") = 2 (k→c, insert o), maxLen = 5,
      // ratio = 0.6 → exactly at kSimilarityThresholdMaybe → "maybe".
      final r = WordSimilarity.compute('die Bank', 'banco');
      expect(r.level, SimilarityLevel.maybe);
    });

    test('le chat vs cat → high after article strip', () {
      // "le chat" → "chat", "cat" → "cat"; dist=1, max=4, ratio=0.75.
      final r = WordSimilarity.compute('le chat', 'cat');
      expect(r.level, SimilarityLevel.high);
    });

    // ── Japanese romaji path ──────────────────────────────────────────────────

    test('romaji provided — uses romaji for comparison', () {
      // "水" display text would score 0; romaji "mizu" vs "water" should be none.
      final r = WordSimilarity.compute(
        '水',
        'water',
        romajiA: 'mizu',
      );
      expect(r.level, SimilarityLevel.none);
    });

    // ── Edge cases ────────────────────────────────────────────────────────────

    test('empty string a → none', () {
      expect(WordSimilarity.compute('', 'hello').level, SimilarityLevel.none);
    });

    test('empty string b → none', () {
      expect(WordSimilarity.compute('hello', '').level, SimilarityLevel.none);
    });

    test('score is in [0, 1]', () {
      final r = WordSimilarity.compute('abcdef', 'xyz');
      expect(r.score, inInclusiveRange(0.0, 1.0));
    });

    // ── SimilarityResult.isSimilar ────────────────────────────────────────────

    test('none.isSimilar is false', () {
      expect(SimilarityResult.none.isSimilar, isFalse);
    });

    test('maybe.isSimilar is true', () {
      expect(SimilarityResult.maybe(0.65).isSimilar, isTrue);
    });

    test('high.isSimilar is true', () {
      expect(SimilarityResult.high(0.9).isSimilar, isTrue);
    });
  });
}
