/// Pure-Dart Hepburn kana→romaji converter.
///
/// Converts a string of hiragana and/or katakana characters to Hepburn
/// romanisation.  Non-kana characters are passed through unchanged.
///
/// Supported features:
///   - Full hiragana (あ–ん) and katakana (ア–ン) charts.
///   - Digraphs (きゃ → kya, しょ → sho, ちゅ → chu, etc.).
///   - Small っ/ッ (double the following consonant: っか → kka).
///   - ん/ン before b/m/p → "m" (Hepburn rule); elsewhere → "n".
///   - Long-vowel mark ー (katakana prolonged sound mark) → repeat last
///     vowel (oo, uu, aa, etc.).  When the previous vowel is "o" the
///     result is "oo" (not "ō") for ASCII compatibility.
///
/// Architecture position: spike/ layer — not part of the production feature set.
library;

// ---------------------------------------------------------------------------
// Lookup tables
// ---------------------------------------------------------------------------

/// Single-character hiragana → romaji mappings.
const Map<String, String> _hiragana = {
  'あ': 'a', 'い': 'i', 'う': 'u', 'え': 'e', 'お': 'o',
  'か': 'ka', 'き': 'ki', 'く': 'ku', 'け': 'ke', 'こ': 'ko',
  'さ': 'sa', 'し': 'shi', 'す': 'su', 'せ': 'se', 'そ': 'so',
  'た': 'ta', 'ち': 'chi', 'つ': 'tsu', 'て': 'te', 'と': 'to',
  'な': 'na', 'に': 'ni', 'ぬ': 'nu', 'ね': 'ne', 'の': 'no',
  'は': 'ha', 'ひ': 'hi', 'ふ': 'fu', 'へ': 'he', 'ほ': 'ho',
  'ま': 'ma', 'み': 'mi', 'む': 'mu', 'め': 'me', 'も': 'mo',
  'や': 'ya', 'ゆ': 'yu', 'よ': 'yo',
  'ら': 'ra', 'り': 'ri', 'る': 'ru', 'れ': 're', 'ろ': 'ro',
  'わ': 'wa', 'ゐ': 'i', 'ゑ': 'e', 'を': 'wo',
  'ん': 'n',
  'が': 'ga', 'ぎ': 'gi', 'ぐ': 'gu', 'げ': 'ge', 'ご': 'go',
  'ざ': 'za', 'じ': 'ji', 'ず': 'zu', 'ぜ': 'ze', 'ぞ': 'zo',
  'だ': 'da', 'ぢ': 'ji', 'づ': 'zu', 'で': 'de', 'ど': 'do',
  'ば': 'ba', 'び': 'bi', 'ぶ': 'bu', 'べ': 'be', 'ぼ': 'bo',
  'ぱ': 'pa', 'ぴ': 'pi', 'ぷ': 'pu', 'ぺ': 'pe', 'ぽ': 'po',
  // small vowels (standalone or after っ)
  'ぁ': 'a', 'ぃ': 'i', 'ぅ': 'u', 'ぇ': 'e', 'ぉ': 'o',
};

/// Two-character hiragana digraph → romaji mappings.
///
/// Built from combinations of consonant kana + small-ya/yu/yo.
const Map<String, String> _hiraganaDigraph = {
  'きゃ': 'kya',
  'きゅ': 'kyu',
  'きょ': 'kyo',
  'しゃ': 'sha',
  'しゅ': 'shu',
  'しょ': 'sho',
  'ちゃ': 'cha',
  'ちゅ': 'chu',
  'ちょ': 'cho',
  'にゃ': 'nya',
  'にゅ': 'nyu',
  'にょ': 'nyo',
  'ひゃ': 'hya',
  'ひゅ': 'hyu',
  'ひょ': 'hyo',
  'みゃ': 'mya',
  'みゅ': 'myu',
  'みょ': 'myo',
  'りゃ': 'rya',
  'りゅ': 'ryu',
  'りょ': 'ryo',
  'ぎゃ': 'gya',
  'ぎゅ': 'gyu',
  'ぎょ': 'gyo',
  'じゃ': 'ja',
  'じゅ': 'ju',
  'じょ': 'jo',
  'ぢゃ': 'ja',
  'ぢゅ': 'ju',
  'ぢょ': 'jo',
  'びゃ': 'bya',
  'びゅ': 'byu',
  'びょ': 'byo',
  'ぴゃ': 'pya',
  'ぴゅ': 'pyu',
  'ぴょ': 'pyo',
};

/// Katakana equivalents — built by shifting each hiragana code point by +96.
///
/// Unicode lays out katakana at U+30A0–U+30FF, exactly 96 code points above
/// the corresponding hiragana block at U+3040–U+309F.
String _kataToHira(String kata) {
  final StringBuffer buf = StringBuffer();
  for (final int cp in kata.runes) {
    // Katakana small/regular range: U+30A1–U+30F6
    if (cp >= 0x30A1 && cp <= 0x30F6) {
      buf.writeCharCode(cp - 0x60); // shift back to hiragana
    } else {
      buf.writeCharCode(cp);
    }
  }
  return buf.toString();
}

// ---------------------------------------------------------------------------
// Converter
// ---------------------------------------------------------------------------

/// Converts [input] (kana) to Hepburn romaji.
///
/// Non-kana characters are passed through unchanged.  Kanji and other CJK
/// characters are left in place; callers should check the output for
/// non-ASCII characters and show the appropriate UI hint.
String kanaToRomaji(String input) {
  // Normalise katakana → hiragana for a single-pass lookup.
  final String hira = _kataToHira(input);

  // Split into individual Unicode code points as single-character strings.
  // Each kana character is a single code point so rune-based splitting is
  // equivalent to grapheme-cluster splitting for the kana range.
  final List<String> chars = hira.runes.map(String.fromCharCode).toList();
  // Keep the original (pre-normalised) characters for the ー check.
  final List<String> origChars = input.runes.map(String.fromCharCode).toList();

  final StringBuffer result = StringBuffer();
  int i = 0;

  while (i < chars.length) {
    final String c = chars[i];

    // ── Long vowel mark ー (katakana prolonged sound mark, U+30FC) ───────────
    // Not shifted to hiragana by _kataToHira; handle it in the original input.
    if (i < origChars.length && origChars[i] == 'ー') {
      // Repeat the last vowel appended, or emit 'ー' if unknown.
      final String so = result.toString();
      if (so.isNotEmpty) {
        const Set<String> vowels = {'a', 'i', 'u', 'e', 'o'};
        final String last = so[so.length - 1];
        result.write(vowels.contains(last) ? last : 'ー');
      } else {
        result.write('ー');
      }
      i++;
      continue;
    }

    // ── Small っ / ッ (double consonant) ─────────────────────────────────────
    if (c == 'っ') {
      // Peek at the next kana to find the consonant to double.
      if (i + 1 < chars.length) {
        final String next2 = i + 2 < chars.length
            ? (chars[i + 1] + chars[i + 2])
            : '';
        final String? digraph = _hiraganaDigraph[next2];
        final String nextRomaji =
            digraph ?? _hiragana[chars[i + 1]] ?? chars[i + 1];
        if (nextRomaji.isNotEmpty) {
          result.write(nextRomaji[0]); // double the first consonant
        }
      } else {
        // っ at end of string: Hepburn leaves it as a double consonant cue —
        // emit nothing (some styles emit 't' but omitting is more natural).
      }
      i++;
      continue;
    }

    // ── Digraph (e.g. きゃ) ──────────────────────────────────────────────────
    if (i + 1 < chars.length) {
      final String pair = c + chars[i + 1];
      final String? digraph = _hiraganaDigraph[pair];
      if (digraph != null) {
        result.write(digraph);
        i += 2;
        continue;
      }
    }

    // ── ん / ン — assimilates to 'm' before b/m/p ────────────────────────────
    if (c == 'ん') {
      if (i + 1 < chars.length) {
        final String? nextRomaji = _hiragana[chars[i + 1]];
        if (nextRomaji != null &&
            (nextRomaji.startsWith('b') ||
                nextRomaji.startsWith('m') ||
                nextRomaji.startsWith('p'))) {
          result.write('m');
          i++;
          continue;
        }
      }
      result.write('n');
      i++;
      continue;
    }

    // ── Single hiragana character ─────────────────────────────────────────
    final String? romaji = _hiragana[c];
    if (romaji != null) {
      result.write(romaji);
    } else {
      // Pass through kanji, punctuation, ASCII, etc.
      result.write(c);
    }
    i++;
  }

  return result.toString();
}

/// Returns true when [text] contains at least one kanji (CJK Unified Ideograph).
///
/// Used in the spike screen to show "romaji needs the Japanese pack" when the
/// recogniser returned kanji that the converter cannot transliterate.
bool containsKanji(String text) {
  for (final int cp in text.runes) {
    // CJK Unified Ideographs: U+4E00–U+9FFF (and extensions, simplified check)
    if (cp >= 0x4E00 && cp <= 0x9FFF) return true;
    if (cp >= 0x3400 && cp <= 0x4DBF) return true; // Extension A
  }
  return false;
}
