/// Simplified phonetic Arabic-to-Latin transliteration.
///
/// Used by the Translate screen to show a Latin reading below Arabic output
/// when the user selects "Both (Latin below)" mode via [ScriptModePill].
///
/// The scheme is a simplified learner-friendly phonetic mapping (loosely
/// based on ALA-LC without diacritical marks). It is intentionally readable
/// rather than academically precise:
///  - Emphatic consonants (ص ض ط ظ) map to their plain equivalents.
///  - The pharyngeal ع maps to an apostrophe so it is visible but unobtrusive.
///  - Harakat (short vowel marks) are stripped because modern Arabic text,
///    including ML Kit output, almost never includes them.
///  - Shadda (consonant doubling) is stripped; a future improvement could
///    double the preceding Latin letter.
///
/// Architecture position: core layer — pure functions, no Flutter imports.
library;

/// Letter-by-letter map for Arabic Unicode consonants and special characters.
const Map<String, String> _kArabicMap = {
  // Alef variants
  'ا': 'a',  // ا alef
  'آ': 'aa', // آ alef with madda (long ā)
  'أ': 'a',  // أ alef with hamza above
  'إ': 'i',  // إ alef with hamza below
  'ٱ': 'a',  // ٱ alef wasla (liaison alef)
  // Core consonants
  'ب': 'b',   // ب ba
  'ت': 't',   // ت ta
  'ث': 'th',  // ث tha
  'ج': 'j',   // ج jim
  'ح': 'h',   // ح ha (pharyngeal — written same as ه for readability)
  'خ': 'kh',  // خ kha
  'د': 'd',   // د dal
  'ذ': 'dh',  // ذ dhal
  'ر': 'r',   // ر ra
  'ز': 'z',   // ز zain
  'س': 's',   // س sin
  'ش': 'sh',  // ش shin
  'ص': 's',   // ص sad  (emphatic → plain for readability)
  'ض': 'd',   // ض dad  (emphatic → plain)
  'ط': 't',   // ط ta   (emphatic → plain)
  'ظ': 'z',   // ظ dha  (emphatic → plain)
  'ع': '\'',  // ع ain  (pharyngeal voiced fricative — apostrophe marker)
  'غ': 'gh',  // غ ghain
  'ف': 'f',   // ف fa
  'ق': 'q',   // ق qaf
  'ك': 'k',   // ك kaf
  'ل': 'l',   // ل lam
  'م': 'm',   // م mim
  'ن': 'n',   // ن nun
  'ه': 'h',   // ه ha
  'و': 'w',   // و waw (consonant; also long ū when voweled)
  'ي': 'y',   // ي ya  (consonant; also long ī when voweled)
  // Special characters
  'ى': 'a',  // ى alef maqsura (word-final long ā)
  'ة': 'a',  // ة ta marbuta   (feminine suffix, sounds like 'a' in pause)
  'ء': '',   // ء hamza         (glottal stop — omit for readability)
  'ئ': 'y',  // ئ ya with hamza
  'ؤ': 'w',  // ؤ waw with hamza
};

/// Harakat (short vowel diacritics) and other Arabic combining marks.
/// Stripped before processing because they are absent in most modern Arabic
/// text. The ranges cover: Arabic sign sallallahou (U+0610-U+061A), tanwin
/// and vowel marks (U+064B-U+065F), superscript alef (U+0670), and Quranic
/// annotation marks (U+06D6-U+06ED).
final RegExp _kHarakat = RegExp(
  r'[ؐ-ًؚ-ٰٟۖ-ۜ۟-۪ۤۧۨ-ۭ]',
);

/// Matches any character from the core Arabic Unicode block.
final RegExp _kArabicScript = RegExp(r'[؀-ۿ]');

/// Transliterates Arabic [text] to a phonetic Latin representation.
///
/// Non-Arabic characters (spaces, punctuation, Latin, digits) pass through
/// unchanged. Arabic-Indic digits (٠١٢…٩) pass through unchanged so numbers
/// remain readable. Harakat are stripped before the mapping step.
///
/// Example: "مَرْحَبًا" → "mrhba"  (harakat stripped; vowels inferred absent)
String arabicToLatin(String text) {
  final String clean = text.replaceAll(_kHarakat, '');
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < clean.length; i++) {
    final String ch = clean[i];
    final String? mapped = _kArabicMap[ch];
    if (mapped != null) {
      out.write(mapped);
    } else {
      // Non-Arabic characters pass through (spaces, Latin, punctuation, digits).
      out.write(ch);
    }
  }
  return out.toString();
}

/// Returns a runtime Latin reading for Arabic [text], or null.
///
/// Returns null when [langCode] is not 'ar', [text] contains no Arabic
/// characters, or the transliteration equals the original (no Arabic present).
String? arabicFallbackLatin(String text, String langCode) {
  if (langCode != 'ar' || !_kArabicScript.hasMatch(text)) return null;
  final String latin = arabicToLatin(text);
  return latin == text ? null : latin;
}
