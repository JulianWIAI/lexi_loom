/// Deterministic Russian Cyrillic-to-Latin transliteration.
///
/// Language packs store a Latin reading only for exact headwords. Free-form
/// text (translator output, history entries, example sentences) has no pack
/// row, so this fallback romanizes it at runtime using a simplified BGN/PCGN
/// scheme, which is the same style the packs use (`безнравственный` ->
/// `beznravstvennyy`).
///
/// Architecture position: core layer — pure functions, no Flutter imports.
library;

/// Letter map for lowercase Russian Cyrillic (soft/hard signs map to '').
const Map<String, String> _kRussianMap = {
  'а': 'a',
  'б': 'b',
  'в': 'v',
  'г': 'g',
  'д': 'd',
  'е': 'e',
  'ё': 'yo',
  'ж': 'zh',
  'з': 'z',
  'и': 'i',
  'й': 'y',
  'к': 'k',
  'л': 'l',
  'м': 'm',
  'н': 'n',
  'о': 'o',
  'п': 'p',
  'р': 'r',
  'с': 's',
  'т': 't',
  'у': 'u',
  'ф': 'f',
  'х': 'kh',
  'ц': 'ts',
  'ч': 'ch',
  'ш': 'sh',
  'щ': 'shch',
  'ъ': '',
  'ы': 'y',
  'ь': '',
  'э': 'e',
  'ю': 'yu',
  'я': 'ya',
};

/// Russian vowels after which BGN/PCGN writes `ye` instead of `e`.
const String _kYeContext = 'аеёиоуыэюяъь';

/// Matches combining marks such as the stress accent U+0301.
final RegExp _kCombiningMarks = RegExp(r'[\u0300-\u036f]');

/// Matches any Cyrillic letter.
final RegExp _kCyrillic = RegExp(r'[\u0400-\u04ff]');

/// Romanizes Russian [text]; characters outside Cyrillic pass through as-is.
///
/// Stress marks are dropped. Initial capitals are preserved ("Привет" ->
/// "Privet"); a fully upper-case word stays upper-case.
String cyrillicToLatin(String text) {
  final String clean = text.replaceAll(_kCombiningMarks, '');
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < clean.length; i++) {
    final String ch = clean[i];
    final String lower = ch.toLowerCase();
    String? latin = _kRussianMap[lower];
    if (latin == null) {
      out.write(ch);
      continue;
    }
    if (lower == 'е') {
      // "ye" at the start of a word and after vowels or signs, else "e".
      final String prev = i == 0 ? '' : clean[i - 1].toLowerCase();
      if (prev.isEmpty || !_isLetter(prev) || _kYeContext.contains(prev)) {
        latin = 'ye';
      }
    }
    if (ch != lower && latin.isNotEmpty) {
      final bool nextUpper =
          i + 1 < clean.length &&
          clean[i + 1] != clean[i + 1].toLowerCase() &&
          _kRussianMap.containsKey(clean[i + 1].toLowerCase());
      final bool prevUpper =
          i > 0 &&
          clean[i - 1] != clean[i - 1].toLowerCase() &&
          _kRussianMap.containsKey(clean[i - 1].toLowerCase());
      latin = (nextUpper || prevUpper)
          ? latin.toUpperCase()
          : latin[0].toUpperCase() + latin.substring(1);
    }
    out.write(latin);
  }
  return out.toString();
}

bool _isLetter(String ch) => ch.toLowerCase() != ch.toUpperCase();

/// Returns a runtime Latin reading for [text] in [langCode], or null.
///
/// Only Russian has a runtime fallback. Returns null when the language is not
/// supported, [text] has no Cyrillic, or the result equals [text].
String? fallbackLatinReading(String text, String langCode) {
  if (langCode != 'ru' || !_kCyrillic.hasMatch(text)) return null;
  final String latin = cyrillicToLatin(text);
  return latin == text ? null : latin;
}
