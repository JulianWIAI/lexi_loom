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
  // Map from precomposed Latin Supplement code points (U+00C0–U+00FF) that
  // have canonical NFD decompositions to their ASCII base letter.
  //
  // This replicates Python's:
  //   unicodedata.normalize('NFD', text)   →  decompose
  //   drop category-Mn characters          →  remove combining marks
  //
  // Characters WITHOUT an NFD decomposition — ß (U+00DF), æ (U+00E6),
  // ø (U+00F8), œ (U+0153) — are intentionally absent from this map so they
  // pass through unchanged, matching the Python behaviour.  Most notably:
  //   text_unaccented("Straße") = "straße"  (ß is preserved, not "ss")
  // See the ß note in [stripAccents] and docs/decisions-app.md.
  static const Map<int, String> _kNfdStrip = <int, String>{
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
    // O variants (U+00D2–U+00D6; U+00D8 Ø has no NFD decomp, omitted)
    0x00D2: 'O', 0x00D3: 'O', 0x00D4: 'O', 0x00D5: 'O', 0x00D6: 'O',
    // U variants (U+00D9–U+00DC)
    0x00D9: 'U', 0x00DA: 'U', 0x00DB: 'U', 0x00DC: 'U',
    // Y with acute
    0x00DD: 'Y',
    // ß (U+00DF) intentionally omitted — no NFD decomposition.
    // Lowercase a variants (U+00E0–U+00E5)
    0x00E0: 'a',
    0x00E1: 'a',
    0x00E2: 'a',
    0x00E3: 'a',
    0x00E4: 'a',
    0x00E5: 'a',
    // æ (U+00E6) intentionally omitted — no NFD decomposition.
    // c with cedilla
    0x00E7: 'c',
    // e variants (U+00E8–U+00EB)
    0x00E8: 'e', 0x00E9: 'e', 0x00EA: 'e', 0x00EB: 'e',
    // i variants (U+00EC–U+00EF)
    0x00EC: 'i', 0x00ED: 'i', 0x00EE: 'i', 0x00EF: 'i',
    // n with tilde
    0x00F1: 'n',
    // o variants (U+00F2–U+00F6; U+00F8 ø omitted — no NFD decomp)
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
  /// Replicates Python [normalizer.text_unaccented]:
  ///   1. Replace precomposed Latin letters+combining-marks with their ASCII
  ///      base letter using [_kNfdStrip] (equivalent to NFD + drop-Mn).
  ///   2. Call [String.toLowerCase] on the result.
  ///
  /// **ß note:** ß (U+00DF) has no canonical NFD decomposition, so it passes
  /// through unchanged.  A query for "strasse" will NOT find a lemma whose
  /// stored [text_unaccented] is "straße" via FTS5 prefix search; "stra" will.
  /// This is a known gap in the Python normaliser (uses lower(), not casefold()).
  /// Documented in docs/decisions-app.md and normalization_cases.csv.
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
