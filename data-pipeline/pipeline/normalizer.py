"""Text normalization utilities for the Lexi Loom data pipeline.

Provides two normalization functions used throughout the pipeline:
  - text_unaccented(): strips diacritics, lowercases — used for FTS search keys
  - text_sort():       generates an A-Z collation key — used for Browse ordering

Both functions are deterministic and idempotent.

Architecture position: imported by build_pack.py and tatoeba_index.py.
"""

import unicodedata


# Characters that Unicode NFD decomposition does NOT split into base+diacritic,
# so they must be substituted explicitly before the NFD step.
# Applied in text_unaccented() so that searching "strasse" finds "Straße",
# "coeur" finds "cœur", "ore" finds "Øre", etc.
# Applied on both the index side (lemma.text_unaccented column) and the query
# side (tatoeba_index tokenization), because text_unaccented() is shared.
_NONDECOMPOSABLE: dict[str, str] = {
    # German sharp s — both casing variants
    'ß': 'ss', 'ẞ': 'ss',
    # Nordic/French letters absent from NFD output
    'ø': 'o',  'Ø': 'o',
    'æ': 'ae', 'Æ': 'ae',
    'œ': 'oe', 'Œ': 'oe',
    # Polish/South-Slavic letters absent from NFD output
    'ł': 'l',  'Ł': 'l',
    'đ': 'd',  'Đ': 'd',
    # Dutch IJ ligature (U+0132/U+0133): NFD does not split these into I+J.
    # Rare in Wiktextract but present in some ISO 8859-1 era data.
    'Ĳ': 'ij', 'ĳ': 'ij',
    # Russian ё/Ё are separate letters in Wiktextract display text.  Search
    # normalization treats them as e because ё/е are commonly interchangeable
    # in Russian text, while the display lemma keeps the source orthography.
    'ё': 'е', 'Ё': 'Е',
}

# Pre-build a translation table (ordinal → str) so it is computed once at
# import time, not on every call to text_unaccented().
_NONDECOMPOSABLE_TABLE = str.maketrans(_NONDECOMPOSABLE)

# German umlaut expansion table for sort-key generation only.
# In standard German dictionary ordering, ä sorts between az and b (not after z),
# achieved by expanding ä → ae before alphabetising.  Applied only in
# text_sort('de'); text_unaccented() strips ä → a via NFD so that a search
# for "a" still matches "ä".  ß is NOT listed here because _NONDECOMPOSABLE
# already converts it to "ss" before text_sort calls text_unaccented().
_DE_SORT_EXPAND: dict[str, str] = {
    'ä': 'ae', 'Ä': 'ae',
    'ö': 'oe', 'Ö': 'oe',
    'ü': 'ue', 'Ü': 'ue',
    'ß': 'ss',  # kept for safety; _NONDECOMPOSABLE handles it in text_unaccented
}


def text_unaccented(text: str) -> str:
    """Return the lowercased, diacritic-stripped form of *text*.

    Algorithm:
    0. Substitute characters that NFD cannot decompose (ß→ss, ø→o, æ→ae,
       œ→oe, ł→l, đ→d, Ĳ/ĳ→ij, and their uppercase variants) via
       _NONDECOMPOSABLE_TABLE.
    1. NFD-decompose the result so that é becomes e + combining-acute.
    2. Drop every code point whose Unicode category is 'Mn' (Non-spacing Mark),
       which covers all combining diacritics produced by step 1.
    3. Lowercase the result.

    This value is stored in ``lemma.text_unaccented`` (FTS5 index column) and
    used by tatoeba_index tokenization (query side), so fixing it here fixes
    both directions simultaneously.

    Args:
        text: Any Unicode string.

    Returns:
        Lowercase string with diacritics stripped and non-decomposable
        characters substituted.

    Examples:
        >>> text_unaccented("Straße")
        'strasse'
        >>> text_unaccented("cœur")
        'coeur'
        >>> text_unaccented("Øre")
        'ore'
        >>> text_unaccented("café")
        'cafe'
        >>> text_unaccented("niño")
        'nino'
    """
    # Step 0: replace characters NFD does not decompose.
    pre = text.translate(_NONDECOMPOSABLE_TABLE)
    # Step 1: NFD decomposition separates base letters from their accents.
    decomposed = unicodedata.normalize('NFD', pre)
    # Step 2: Category 'Mn' = Non-spacing Mark (combining diacritics).
    without_marks = ''.join(ch for ch in decomposed if unicodedata.category(ch) != 'Mn')
    # Step 3: lowercase.
    return without_marks.lower()


def text_sort(text: str, lang_code: str, reading: str | None = None) -> str:
    """Return the collation key used for A-Z ordering in the Browse screen.

    For German (lang_code == 'de'), umlauts are expanded before the standard
    diacritic-stripping so that the Browse list follows the DIN 5007 Variant 1
    convention (ä between az and b, ö between oz and p, ü between uz and v).

    For Chinese and Korean (lang_code == 'zh' or 'ko'), an available native
    reading is used as the canonical sort basis; otherwise the display text is
    the fallback. This keeps Hanja and Han entries beside their pronunciations
    without making sort order depend on the selected display mode.

    For Japanese (lang_code == 'ja'), gojuon order is used: the hiragana
    reading is the sort key (katakana converted to hiragana so loanwords sort
    alongside their native equivalents).  Falls back to the display text when
    no reading is supplied (e.g. for kana-only headwords, the word IS the
    reading).

    For all other languages, delegates directly to text_unaccented().

    Args:
        text:       Display form of the lemma, e.g. "Überzeugung".
        lang_code:  BCP-47 language code, e.g. 'de', 'en', 'es', 'ja'.
        reading:    Native or phonetic reading when available; otherwise None.

    Returns:
        Lowercase string suitable for lexicographic ORDER BY in SQLite.

    Examples:
        >>> text_sort("Überzeugung", "de")
        'uberzeugung'
        >>> text_sort("über", "de")
        'ueber'
        >>> text_sort("árbol", "es")
        'arbol'
        >>> text_sort("食べる", "ja", reading="たべる")
        'たべる'
        >>> text_sort("コーヒー", "ja", reading="コーヒー")
        'こーひー'
    """
    if lang_code == 'de':
        # Expand umlauts character-by-character, then strip remaining diacritics.
        expanded = ''.join(_DE_SORT_EXPAND.get(ch, ch) for ch in text)
        return text_unaccented(expanded)
    if lang_code == 'ja':
        # Gojuon sort: use the hiragana reading so entries with the same
        # pronunciation sort together regardless of kanji vs kana spelling.
        # Katakana is converted to hiragana so loanwords interleave correctly.
        from pipeline.romaji_converter import katakana_to_hiragana  # local import avoids circular dep
        base = reading if reading else text
        return katakana_to_hiragana(base)
    if lang_code in {'zh', 'ko'}:
        # Source-attested Pinyin and Hangeul readings provide canonical order
        # for entries whose display form alone is not phonetically sortable.
        base = reading if reading else text
        if lang_code == 'zh':
            base = base.replace('-', ' ')
        return text_unaccented(base)
    return text_unaccented(text)
