/// Text normalisation utilities for the Lexi Loom Flutter app.
///
/// Provides [TextUtils.stripAccents] and [TextUtils.sortKey], which replicate
/// the Python pipeline functions [text_unaccented] and [text_sort] defined in
/// data-pipeline/pipeline/normalizer.py.  Results are intentionally identical
/// so that FTS5 queries built in the app match the values stored by the
/// pipeline at build time.
///
/// Also provides [TextUtils.fts5PrefixQuery], which escapes a normalised token
/// and appends the FTS5 prefix operator (*).
///
/// Architecture position: core utilities — imported by repositories and tests.
library;

/// Pure static text utilities; not instantiable.
abstract final class TextUtils {
  // Map from precomposed code points to their ASCII base string.
  //
  // Two categories are handled together:
  //   1. Characters WITH canonical NFD decompositions (U+00C0–U+00FF range):
  //      equivalent to NFD-normalise + drop combining marks (category Mn).
  //   2. Characters WITHOUT an NFD decomposition that require explicit
  //      multi-letter substitution (P1 fix, mirroring Python's
  //      _NONDECOMPOSABLE_TABLE in normalizer.py):
  //        ß/ẞ → ss,  ø/Ø → o,  æ/Æ → ae,  œ/Œ → oe,  ł/Ł → l,  đ/Đ → d
  //
  // The final .toLowerCase() call in [stripAccents] makes case of the
  // replacement strings irrelevant; lowercase is used throughout for clarity.
  static const Map<int, String> _kNfdStrip = <int, String>{
    // ── Non-decomposable substitutions (P1 fix) ──────────────────────────────
    0x00DF: 'ss', // ß  → ss
    0x1E9E: 'ss', // ẞ  → ss  (capital sharp s, U+1E9E)
    0x00D8: 'o', // Ø  → o
    0x00F8: 'o', // ø  → o
    0x00C6: 'ae', // Æ  → ae
    0x00E6: 'ae', // æ  → ae
    0x0152: 'oe', // Œ  → oe
    0x0153: 'oe', // œ  → oe
    0x0141: 'l', // Ł  → l
    0x0142: 'l', // ł  → l
    0x0110: 'd', // Đ  → d
    0x0111: 'd', // đ  → d
    // ── NFD-decomposable Latin Supplement (U+00C0–U+00FF) ────────────────────
    // Uppercase A variants (U+00C0–U+00C5)
    0x00C0: 'A',
    0x00C1: 'A',
    0x00C2: 'A',
    0x00C3: 'A',
    0x00C4: 'A',
    0x00C5: 'A',
    // C with cedilla
    0x00C7: 'C',
    // E variants (U+00C8–U+00CB)
    0x00C8: 'E', 0x00C9: 'E', 0x00CA: 'E', 0x00CB: 'E',
    // I variants (U+00CC–U+00CF)
    0x00CC: 'I', 0x00CD: 'I', 0x00CE: 'I', 0x00CF: 'I',
    // N with tilde
    0x00D1: 'N',
    // O variants (U+00D2–U+00D6; Ø U+00D8 handled above)
    0x00D2: 'O', 0x00D3: 'O', 0x00D4: 'O', 0x00D5: 'O', 0x00D6: 'O',
    // U variants (U+00D9–U+00DC)
    0x00D9: 'U', 0x00DA: 'U', 0x00DB: 'U', 0x00DC: 'U',
    // Y with acute
    0x00DD: 'Y',
    // Lowercase a variants (U+00E0–U+00E5)
    0x00E0: 'a',
    0x00E1: 'a',
    0x00E2: 'a',
    0x00E3: 'a',
    0x00E4: 'a',
    0x00E5: 'a',
    // æ U+00E6 handled above in non-decomposable section
    // c with cedilla
    0x00E7: 'c',
    // e variants (U+00E8–U+00EB)
    0x00E8: 'e', 0x00E9: 'e', 0x00EA: 'e', 0x00EB: 'e',
    // i variants (U+00EC–U+00EF)
    0x00EC: 'i', 0x00ED: 'i', 0x00EE: 'i', 0x00EF: 'i',
    // n with tilde
    0x00F1: 'n',
    // o variants (U+00F2–U+00F6; ø U+00F8 handled above)
    0x00F2: 'o', 0x00F3: 'o', 0x00F4: 'o', 0x00F5: 'o', 0x00F6: 'o',
    // u variants (U+00F9–U+00FC)
    0x00F9: 'u', 0x00FA: 'u', 0x00FB: 'u', 0x00FC: 'u',
    // y with acute / y with diaeresis
    0x00FD: 'y', 0x00FF: 'y',
  };

  // German umlaut / ß expansion for sort-key generation.
  // Applied character-by-character BEFORE [stripAccents] so that the resulting
  // plain-ASCII string sorts in DIN 5007 Variant 1 order (ä between az and b,
  // etc.).  Mirrors the _DE_SORT_EXPAND dict in normalizer.py.
  static const Map<int, String> _kDeSortExpand = <int, String>{
    0x00E4: 'ae', 0x00C4: 'ae', // ä, Ä
    0x00F6: 'oe', 0x00D6: 'oe', // ö, Ö
    0x00FC: 'ue', 0x00DC: 'ue', // ü, Ü
    0x00DF: 'ss', //              ß
  };

  /// Returns the lowercased, diacritic-stripped form of [text].
  ///
  /// Replicates Python [normalizer.text_unaccented] after the P1 fix:
  ///   1. Apply [_kNfdStrip]: NFD-decomposable characters map to their ASCII
  ///      base letter; non-decomposable characters (ß, æ, ø, œ, ł, đ …) map
  ///      to their conventional ASCII equivalents (ss, ae, o, oe, l, d …).
  ///   2. Call [String.toLowerCase] on the result.
  ///
  /// A search for "strasse" now finds "Straße" via FTS5 prefix matching
  /// because both sides normalise to "strasse".
  static String stripAccents(String text) {
    final StringBuffer buf = StringBuffer();
    for (final int cp in text.runes) {
      buf.write(_kNfdStrip[cp] ?? String.fromCharCode(cp));
    }
    return buf.toString().toLowerCase();
  }

  /// Returns the A-Z collation key for [text] in the given [langCode].
  ///
  /// For German (`'de'`), umlauts are first expanded (ä→ae, ö→oe, ü→ue,
  /// ß→ss) and then [stripAccents] is applied to handle any remaining
  /// diacritics.  For all other languages delegates directly to [stripAccents].
  ///
  /// Replicates Python [normalizer.text_sort].
  static String sortKey(String text, String langCode) {
    if (langCode == 'de') {
      final StringBuffer expanded = StringBuffer();
      for (final int cp in text.runes) {
        expanded.write(_kDeSortExpand[cp] ?? String.fromCharCode(cp));
      }
      return stripAccents(expanded.toString());
    }
    return stripAccents(text);
  }

  /// Builds an FTS5 MATCH expression term from a raw user query string.
  ///
  /// Strips accents from [rawQuery] via [stripAccents], wraps the result in
  /// double-quotes (escaping internal quotes as `""`), and appends `*` for
  /// prefix matching.  Returns an empty string when [rawQuery] is blank after
  /// trimming.
  ///
  /// The caller constructs the full column-filter expression, e.g.:
  /// ```dart
  /// final String term = TextUtils.fts5PrefixQuery('bän');
  /// db.select(
  ///   'SELECT rowid FROM lemma_fts WHERE text_unaccented MATCH ?',
  ///   [term],
  /// );
  /// // Runs: … WHERE text_unaccented MATCH '"ban"*'
  /// ```
  static String fts5PrefixQuery(String rawQuery) {
    final String normalized = stripAccents(rawQuery.trim());
    if (normalized.isEmpty) return '';
    // FTS5 phrase literal: internal double-quotes are escaped by doubling them.
    return '"${normalized.replaceAll('"', '""')}"*';
  }
}
