/// arabic_to_latin.dart
///
/// Runtime conversion of Arabic script to simplified Latin transliteration.
/// Used in the Translate screen to display a pronunciation hint below Arabic
/// output — the same subtitle slot that shows romaji below Japanese kana.
///
/// Scheme: simplified phonetic ASCII, optimised for learner readability rather
/// than scholarly precision.  Emphatic consonants (ص ض ط ظ) are reduced to
/// their plain equivalents; ayn (ع) and hamza (ء) are written as an
/// apostrophe and stripped when word-initial (they look confusing to learners).
/// When harakat (short-vowel diacritics) are absent — the common case for
/// ML Kit output — the result is a consonantal skeleton with long vowels
/// indicated by repeated letters (آ → aa).
///
/// Architecture: core layer — pure Dart, no external dependencies, no side
/// effects.  Consumed by the translate feature at runtime.
library;

// ── Unicode code points for diacritics ───────────────────────────────────────

const int _shadda = 0x0651; // gemination mark — doubles the consonant
const int _sukun = 0x0652; // silence mark — no vowel follows
const int _fatha = 0x064E; // short a
const int _kasra = 0x0650; // short i
const int _damma = 0x064F; // short u
const int _tanwinFath = 0x064B; // -an ending
const int _tanwinKasr = 0x064D; // -in ending
const int _tanwinDamm = 0x064C; // -un ending

// ── Sun letters ───────────────────────────────────────────────────────────────
//
// When the definite article ال precedes a sun letter, the lam (ل) assimilates
// to that letter in pronunciation: الشمس = ash-shams, not al-shams.
const Set<String> _sunLetters = {
  'ت', 'ث', 'د', 'ذ', 'ر', 'ز', 'س', 'ش', 'ص', 'ض', 'ط', 'ظ', 'ل', 'ن',
};

// ── Core letter map ───────────────────────────────────────────────────────────
//
// Each Arabic letter maps to its closest simplified phonetic ASCII equivalent.
// Several distinct Arabic letters share the same Latin output because ASCII
// does not have enough characters for all Arabic phonemes (e.g. ح and ه both
// map to h; ص maps to s).  This is a deliberate simplification for learners.
const Map<String, String> _letters = {
  'ا': 'a', // alef
  'أ': 'a', // alef + hamza above
  'إ': 'i', // alef + hamza below
  'آ': 'aa', // alef madda (long a)
  'ب': 'b',
  'ت': 't',
  'ث': 'th',
  'ج': 'j',
  'ح': 'h', // pharyngeal fricative — simplified to h
  'خ': 'kh',
  'د': 'd',
  'ذ': 'dh',
  'ر': 'r',
  'ز': 'z',
  'س': 's',
  'ش': 'sh',
  'ص': 's', // emphatic s — simplified
  'ض': 'd', // emphatic d — simplified
  'ط': 't', // emphatic t — simplified
  'ظ': 'dh', // emphatic dh — simplified
  'ع': "'", // ayn — no ASCII equivalent; apostrophe as conventional marker
  'غ': 'gh',
  'ف': 'f',
  'ق': 'q',
  'ك': 'k',
  'ل': 'l',
  'م': 'm',
  'ن': 'n',
  'ه': 'h',
  'و': 'w', // waw (consonant); also encodes long u — ambiguous without diacritics
  'ي': 'y', // ya (consonant); also encodes long i — ambiguous without diacritics
  'ة': 'a', // ta marbuta (word-final feminine marker, pronounced as -a)
  'ى': 'a', // alef maqsura (word-final long a)
  'ء': "'", // standalone hamza
  'ؤ': "'", // hamza on waw
  'ئ': "'", // hamza on ya
  'ـ': '', // kashida / tatweel — cosmetic stretcher, no phonetic value
  // Arabic Presentation Forms — lam-alef ligatures encoded as single code points
  'ﻻ': 'la', // lam-alef isolated
  'ﻼ': 'la', // lam-alef final
  'ﻷ': 'la', // lam-alef with hamza above isolated
  'ﻸ': 'la', // lam-alef with hamza above final
  'ﻹ': 'li', // lam-alef with hamza below isolated
  'ﻺ': 'li', // lam-alef with hamza below final
  '﻽': 'laa', // lam-alef madda isolated
  '﻾': 'laa', // lam-alef madda final
};

// ── Public API ────────────────────────────────────────────────────────────────

/// Converts Arabic script text to a simplified phonetic Latin transliteration.
///
/// [input] is typically unvocalized ML Kit output (no harakat).  Returns an
/// empty string when [input] is empty or contains no recognisable Arabic.
/// Preserves spaces, punctuation (converting Arabic forms to Latin equivalents),
/// and ASCII digits; converts Arabic-Indic numerals (٠–٩) to ASCII (0–9).
///
/// Note: without diacritics, و and ي are always rendered as w/y even when they
/// phonetically represent the long vowels uu/ii.  This is an inherent limitation
/// of unvocalized Arabic script and is accepted for this learner-hint use-case.
String arabicToLatin(String input) {
  if (input.isEmpty) return '';

  final List<int> runes = input.runes.toList();
  final StringBuffer buf = StringBuffer();
  int i = 0;

  while (i < runes.length) {
    final int cp = runes[i];
    final String ch = String.fromCharCode(cp);

    // ── Definite article ال with sun-letter assimilation ─────────────────
    // Detect alef (ا) + lam (ل) at the start of a word or string.
    // Skip any intervening shadda on the lam before peeking at the
    // following letter to decide moon vs. sun assimilation.
    if (ch == 'ا' && i + 1 < runes.length) {
      final String nextCh = String.fromCharCode(runes[i + 1]);
      if (nextCh == 'ل') {
        int j = i + 2;
        // Skip over shadda that some encoders place on the lam.
        while (j < runes.length && runes[j] == _shadda) { j++; }
        final String? letterAfterLam =
            j < runes.length ? String.fromCharCode(runes[j]) : null;

        if (_sunLetters.contains(letterAfterLam)) {
          // Sun-letter assimilation: ال + sun-letter → a + doubled consonant.
          // The letter at j is emitted on the next iteration (and again due to
          // the implicit gemination), so we just write 'a' and skip ال here.
          buf.write('a');
          i = j; // skip ا and ل (and any shadda)
          continue;
        } else {
          // Moon-letter: regular al-.
          buf.write('al-');
          i = j; // skip ا and ل
          continue;
        }
      }
    }

    // ── Diacritics (harakat) ──────────────────────────────────────────────
    if (cp == _fatha) {
      buf.write('a');
      i++;
      continue;
    }
    if (cp == _kasra) {
      buf.write('i');
      i++;
      continue;
    }
    if (cp == _damma) {
      buf.write('u');
      i++;
      continue;
    }
    if (cp == _sukun) {
      // Sukun marks a bare consonant — no vowel appended.
      i++;
      continue;
    }
    if (cp == _tanwinFath) {
      buf.write('an');
      i++;
      continue;
    }
    if (cp == _tanwinKasr) {
      buf.write('in');
      i++;
      continue;
    }
    if (cp == _tanwinDamm) {
      buf.write('un');
      i++;
      continue;
    }

    // ── Shadda (gemination) ───────────────────────────────────────────────
    // Shadda doubles the consonant it modifies.  In Unicode, shadda typically
    // follows the base letter it marks.  We duplicate the last Latin letter
    // already written to the buffer.
    if (cp == _shadda) {
      final String soFar = buf.toString();
      if (soFar.isNotEmpty) {
        // Walk back to find the last Latin letter.
        int k = soFar.length - 1;
        while (k >= 0 && !_isLatinLetter(soFar.codeUnitAt(k))) { k--; }
        if (k >= 0) buf.write(soFar[k]);
      }
      i++;
      continue;
    }

    // ── Arabic-Indic numerals (٠١٢٣٤٥٦٧٨٩ → 0–9) ───────────────────────
    // These occupy U+0660–U+0669 as a contiguous block.
    if (cp >= 0x0660 && cp <= 0x0669) {
      buf.write(cp - 0x0660);
      i++;
      continue;
    }

    // ── Core letter map ───────────────────────────────────────────────────
    final String? mapped = _letters[ch];
    if (mapped != null) {
      buf.write(mapped);
      i++;
      continue;
    }

    // ── Arabic punctuation → Latin equivalents ────────────────────────────
    if (ch == '،') {
      buf.write(',');
    } else if (ch == '؟') {
      buf.write('?');
    } else if (ch == '؛') {
      buf.write(';');
    } else {
      // Pass through spaces, ASCII, and anything else unmapped (e.g. emoji).
      buf.write(ch);
    }
    i++;
  }

  return _clean(buf.toString());
}

// ── Internal helpers ──────────────────────────────────────────────────────────

/// Returns true when the code unit [cu] is an ASCII Latin letter (a–z, A–Z).
bool _isLatinLetter(int cu) =>
    (cu >= 0x61 && cu <= 0x7A) || (cu >= 0x41 && cu <= 0x5A);

/// Cleans up the raw transliteration string.
///
/// - Strips a word-initial apostrophe (ayn/hamza at the very start of a word
///   is confusing for learners with no Arabic background).
/// - Collapses runs of apostrophes to a single one.
/// - Collapses accidental double hyphens from article detection.
/// - Trims surrounding whitespace.
String _clean(String s) {
  // Remove apostrophe at word boundaries (start of string or after a space).
  String out = s.replaceAll(RegExp(r"(^|\s)'"), r'$1');
  // Collapse multiple apostrophes.
  out = out.replaceAll(RegExp(r"'+"), "'");
  // Collapse double hyphens that can appear if article detection misfires.
  out = out.replaceAll(RegExp(r'-{2,}'), '-');
  // Strip a trailing hyphen left over from an isolated article word.
  out = out.replaceAll(RegExp(r'-(\s|$)'), r' $1');
  return out.trim();
}
