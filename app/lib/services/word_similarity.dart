/// Pure Dart word-similarity scorer used by the compare-mode similarity highlight.
///
/// Computes a normalized Levenshtein-ratio between two words after normalizing
/// both (lowercase, common diacritics stripped to base letter, leading articles
/// removed).  Returns a [SimilarityResult] that the compare grid uses to tint
/// cells and show a "looks similar" icon.
///
/// This measures spelling/visual similarity only — not etymology or meaning.
/// The UI must label results "looks similar" and never claim shared origin.
///
/// Architecture position: services layer — pure Dart, no Flutter or Riverpod
/// imports; has its own unit tests in test/word_similarity_test.dart.
library;

import 'dart:math' show min;

import '../core/constants.dart'
    show kSimilarityThresholdHigh, kSimilarityThresholdMaybe;

// ── Public types ──────────────────────────────────────────────────────────────

/// Level of visual similarity between two words.
enum SimilarityLevel {
  /// No significant visual similarity (ratio below [kSimilarityThresholdMaybe]).
  none,

  /// Possibly similar (ratio between [kSimilarityThresholdMaybe] and
  /// [kSimilarityThresholdHigh]).
  maybe,

  /// Clearly similar (ratio at or above [kSimilarityThresholdHigh]).
  high,
}

/// Result returned by [WordSimilarity.compute].
class SimilarityResult {
  const SimilarityResult._(this.level, this.score);

  /// The two words show no meaningful visual similarity.
  static const SimilarityResult none = SimilarityResult._(
    SimilarityLevel.none,
    0.0,
  );

  /// Creates a "maybe similar" result with [score] in [0, 1].
  factory SimilarityResult.maybe(double score) =>
      SimilarityResult._(SimilarityLevel.maybe, score);

  /// Creates a "high similarity" result with [score] in [0, 1].
  factory SimilarityResult.high(double score) =>
      SimilarityResult._(SimilarityLevel.high, score);

  /// The similarity level (none / maybe / high).
  final SimilarityLevel level;

  /// Normalized Levenshtein ratio in [0, 1].  1.0 = identical after normalization.
  final double score;

  /// Whether any similarity highlight should be shown for this result.
  bool get isSimilar => level != SimilarityLevel.none;

  @override
  String toString() => 'SimilarityResult($level, ${score.toStringAsFixed(2)})';
}

// ── Scorer ────────────────────────────────────────────────────────────────────

/// Computes visual word similarity for the compare-mode highlight feature.
///
/// All methods are static; this class is a namespace, not a service.
abstract final class WordSimilarity {
  WordSimilarity._();

  /// Returns a [SimilarityResult] between [a] and [b].
  ///
  /// Pass [romajiA] / [romajiB] for Japanese words: when present, the romaji
  /// string is used instead of the display text so kana/kanji comparisons are
  /// more meaningful.  Pass null for all other languages.
  ///
  /// Normalizes both words before comparing:
  ///   1. Use romaji when provided (Japanese).
  ///   2. Lowercase.
  ///   3. Strip common diacritics to base letters (ä→a, é→e, ß→ss, …).
  ///   4. Remove common leading definite articles (der, die, das, le, la, el, …).
  ///
  /// Returns [SimilarityResult.none] when either word is empty after normalization.
  static SimilarityResult compute(
    String a,
    String b, {
    String? romajiA,
    String? romajiB,
  }) {
    // Use romaji for Japanese; fall back to display text for all other scripts.
    final String normA = _normalize(romajiA ?? a);
    final String normB = _normalize(romajiB ?? b);

    if (normA.isEmpty || normB.isEmpty) return SimilarityResult.none;
    if (normA == normB) return SimilarityResult.high(1.0);

    final double ratio = _levenshteinRatio(normA, normB);

    if (ratio >= kSimilarityThresholdHigh) return SimilarityResult.high(ratio);
    if (ratio >= kSimilarityThresholdMaybe) {
      return SimilarityResult.maybe(ratio);
    }
    return SimilarityResult.none;
  }

  // ── Normalization ───────────────────────────────────────────────────────────

  // Leading definite articles stripped before comparison (lowercase, with
  // trailing space or apostrophe boundary).
  static const List<String> _articles = [
    "l'", // French/Italian before vowel (must be first — no space boundary)
    'der ', 'die ', 'das ', // German
    'le ', 'la ', 'les ', // French
    'el ', 'la ', 'los ', 'las ', // Spanish
    'de ', 'het ', // Dutch
    'il ', 'lo ', 'gli ', 'i ', // Italian
    'the ', 'a ', 'an ', // English
  ];

  /// Normalizes [s] for similarity comparison.
  static String _normalize(String s) {
    s = s.toLowerCase().trim();

    // Map diacritics to base letters used across our supported Latin-script
    // languages (German, French, Spanish, Dutch, Italian, English).
    s = s
        .replaceAll('ä', 'a')
        .replaceAll('ö', 'o')
        .replaceAll('ü', 'u')
        .replaceAll('ß', 'ss')
        .replaceAll('à', 'a')
        .replaceAll('â', 'a')
        .replaceAll('æ', 'ae')
        .replaceAll('é', 'e')
        .replaceAll('è', 'e')
        .replaceAll('ê', 'e')
        .replaceAll('ë', 'e')
        .replaceAll('ï', 'i')
        .replaceAll('î', 'i')
        .replaceAll('ô', 'o')
        .replaceAll('œ', 'oe')
        .replaceAll('ù', 'u')
        .replaceAll('û', 'u')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u')
        .replaceAll('ç', 'c')
        .replaceAll('ñ', 'n')
        .replaceAll('á', 'a')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o');

    // Strip a leading article if present.  Articles are tried longest-first
    // implicitly by the order above (l' before le/la which are 3 chars with
    // space vs 2 without).  Only the first match is removed.
    for (final String art in _articles) {
      if (s.startsWith(art)) {
        s = s.substring(art.length);
        break;
      }
    }

    return s.trim();
  }

  // ── Levenshtein distance ────────────────────────────────────────────────────

  /// Normalized ratio: 1 − distance / max(len(a), len(b)).
  static double _levenshteinRatio(String a, String b) {
    final int dist = _levenshtein(a, b);
    final int maxLen = a.length > b.length ? a.length : b.length;
    return 1.0 - dist / maxLen;
  }

  /// Standard Levenshtein (edit) distance between [a] and [b].
  ///
  /// Uses O(m·n) dynamic-programming; acceptable for short dictionary words.
  static int _levenshtein(String a, String b) {
    final int m = a.length;
    final int n = b.length;
    // dp[i][j] = minimum edit distance between a[0..i-1] and b[0..j-1].
    final List<List<int>> dp = List.generate(
      m + 1,
      (int i) => List<int>.filled(n + 1, 0),
    );
    for (int i = 0; i <= m; i++) {
      dp[i][0] = i;
    }
    for (int j = 0; j <= n; j++) {
      dp[0][j] = j;
    }

    for (int i = 1; i <= m; i++) {
      for (int j = 1; j <= n; j++) {
        if (a[i - 1] == b[j - 1]) {
          dp[i][j] = dp[i - 1][j - 1];
        } else {
          dp[i][j] = 1 + min(dp[i - 1][j], min(dp[i][j - 1], dp[i - 1][j - 1]));
        }
      }
    }
    return dp[m][n];
  }
}
