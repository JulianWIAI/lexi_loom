/// Accent-insensitive word comparator for the vocabulary typing mode.
///
/// Normalises both strings (lowercase, diacritics stripped) before comparing.
/// Returns [TypingResult.correct] for an exact normalised match,
/// [TypingResult.close] when the Levenshtein distance is exactly 1 (one typo),
/// and [TypingResult.wrong] otherwise.
///
/// Architecture position: services layer — consumed by [TypingWidget] in
/// features/practice and tested independently.
library;

// ---------------------------------------------------------------------------
// Result enum
// ---------------------------------------------------------------------------

/// The outcome of comparing a typed answer to the expected word.
enum TypingResult {
  /// Exact match after normalisation.
  correct,

  /// One edit operation away (single typo or missing/extra diacritic).
  close,

  /// Two or more edits away.
  wrong,
}

// ---------------------------------------------------------------------------
// TypingComparator
// ---------------------------------------------------------------------------

/// Pure-Dart comparator; has no state, all methods are static for convenience.
class TypingComparator {
  const TypingComparator._();

  /// Compares [typed] against [expected].
  ///
  /// Both strings are normalised before comparison:
  ///   1. Trimmed of leading/trailing whitespace.
  ///   2. Lowercased.
  ///   3. Diacritics stripped via a simple ASCII-folding map (covers all
  ///      Latin-script languages in CLAUDE.md §2).
  ///
  /// Returns [TypingResult.correct] for an exact normalised match,
  /// [TypingResult.close] for Levenshtein distance = 1, [TypingResult.wrong]
  /// for distance ≥ 2.
  static TypingResult compare(String typed, String expected) {
    final String a = _normalise(typed);
    final String b = _normalise(expected);
    if (a == b) return TypingResult.correct;
    final int dist = _levenshtein(a, b);
    return dist == 1 ? TypingResult.close : TypingResult.wrong;
  }

  /// Compares [typed] against each string in [accepted] and returns the best
  /// result.
  ///
  /// Used in foreign-first typing mode where [englishGloss] may contain
  /// several headwords joined with ' / ' (e.g. 'hand / arm').  The caller
  /// should split the gloss on ' / ' and pass the parts as [accepted].
  ///
  /// Evaluation order:
  ///   1. Any [TypingResult.correct] match → return [TypingResult.correct] immediately.
  ///   2. Best non-correct result across all alternatives (may be [close] or [wrong]).
  ///
  /// Returns [TypingResult.wrong] when [accepted] is empty.
  static TypingResult compareAny(String typed, List<String> accepted) {
    if (accepted.isEmpty) return TypingResult.wrong;
    TypingResult best = TypingResult.wrong;
    for (final String a in accepted) {
      final TypingResult r = compare(typed, a);
      if (r == TypingResult.correct) return r;
      if (r == TypingResult.close) best = TypingResult.close;
    }
    return best;
  }

  /// Normalises a word for comparison: trim → lowercase → strip diacritics.
  static String normalise(String word) => _normalise(word);

  // ── Private helpers ───────────────────────────────────────────────────────

  static String _normalise(String s) =>
      _stripDiacritics(s.trim().toLowerCase());

  /// ASCII-folding map covering all diacritics in the app's six Latin-script
  /// languages (de, fr, es, nl, it, en).
  static const Map<String, String> _foldMap = {
    'à': 'a',
    'á': 'a',
    'â': 'a',
    'ã': 'a',
    'ä': 'a',
    'å': 'a',
    'æ': 'ae',
    'ç': 'c',
    'è': 'e',
    'é': 'e',
    'ê': 'e',
    'ë': 'e',
    'ì': 'i',
    'í': 'i',
    'î': 'i',
    'ï': 'i',
    'ñ': 'n',
    'ò': 'o',
    'ó': 'o',
    'ô': 'o',
    'õ': 'o',
    'ö': 'o',
    'ø': 'o',
    'œ': 'oe',
    'ß': 'ss',
    'ù': 'u',
    'ú': 'u',
    'û': 'u',
    'ü': 'u',
    'ý': 'y',
    'ÿ': 'y',
  };

  static String _stripDiacritics(String s) {
    final StringBuffer buf = StringBuffer();
    for (final int rune in s.runes) {
      final String ch = String.fromCharCode(rune);
      buf.write(_foldMap[ch] ?? ch);
    }
    return buf.toString();
  }

  /// Classic iterative Levenshtein distance (Wagner–Fischer algorithm).
  ///
  /// Uses two rolling rows instead of the full matrix to stay O(min(m,n))
  /// in memory.  Short-circuits at distance 2 since we only distinguish 0,
  /// 1, and ≥ 2.
  static int _levenshtein(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;

    // Keep the shorter string in [b] so the row allocation is minimal.
    if (a.length < b.length) {
      final String tmp = a;
      a = b;
      b = tmp;
    }

    final int m = a.length;
    final int n = b.length;
    List<int> prev = List<int>.generate(n + 1, (i) => i);
    List<int> curr = List<int>.filled(n + 1, 0);

    for (int i = 1; i <= m; i++) {
      curr[0] = i;
      for (int j = 1; j <= n; j++) {
        final int cost = a[i - 1] == b[j - 1] ? 0 : 1;
        curr[j] = [
          curr[j - 1] + 1, // insertion
          prev[j] + 1, // deletion
          prev[j - 1] + cost, // substitution
        ].reduce((x, y) => x < y ? x : y);
      }
      // Early exit: entire row is already ≥ 2.
      if (curr.every((v) => v >= 2)) return 2;
      final List<int> tmp = prev;
      prev = curr;
      curr = tmp;
    }
    return prev[n];
  }
}
