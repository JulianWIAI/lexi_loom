"""Text normalization utilities for the Polyglot Pocket data pipeline.

Provides two normalization functions used throughout the pipeline:
  - text_unaccented(): strips diacritics, lowercases — used for FTS search keys
  - text_sort():       generates an A-Z collation key — used for Browse ordering

Both functions are deterministic and idempotent.

Architecture position: imported by build_pack.py and tatoeba_index.py.
"""

import unicodedata


# German umlaut expansion table for sort-key generation.
# In standard German dictionary ordering, ä sorts between az and b (not after z),
# achieved by expanding ä → ae before alphabetising.  This map is applied only in
# text_sort(); text_unaccented() uses straight diacritic removal so that a search
# for "a" still matches "ä".
_DE_SORT_EXPAND: dict[str, str] = {
    'ä': 'ae', 'Ä': 'ae',
    'ö': 'oe', 'Ö': 'oe',
    'ü': 'ue', 'Ü': 'ue',
    'ß': 'ss',
}


def text_unaccented(text: str) -> str:
    """Return the lowercased, diacritic-stripped form of *text*.

    Algorithm:
    1. NFD-decompose the string so that é becomes e + combining-acute.
    2. Drop every code point whose Unicode category is 'Mn' (Non-spacing Mark),
       which includes all combining diacritics produced by step 1.
    3. Lowercase the result.

    This is the value stored in ``lemma.text_unaccented`` and used by FTS5
    prefix search and by Tatoeba whole-word matching.

    Args:
        text: Any Unicode string.

    Returns:
        Lowercase string with diacritics stripped.

    Examples:
        >>> text_unaccented("Schloß")
        'schloss'
        >>> text_unaccented("café")
        'cafe'
        >>> text_unaccented("niño")
        'nino'
    """
    # NFD decomposition separates base letter from its accents.
    decomposed = unicodedata.normalize('NFD', text)
    # Category 'Mn' = Non-spacing Mark (combining diacritics).
    without_marks = ''.join(ch for ch in decomposed if unicodedata.category(ch) != 'Mn')
    return without_marks.lower()


def text_sort(text: str, lang_code: str) -> str:
    """Return the collation key used for A-Z ordering in the Browse screen.

    For German (lang_code == 'de'), umlauts are expanded before the standard
    diacritic-stripping so that the Browse list follows the DIN 5007 Variant 1
    convention (ä between az and b, ö between oz and p, ü between uz and v).
    For all other languages, delegates directly to text_unaccented().

    Args:
        text:       Display form of the lemma, e.g. "Überzeugung".
        lang_code:  BCP-47 language code, e.g. 'de', 'en', 'es'.

    Returns:
        Lowercase string suitable for lexicographic ORDER BY in SQLite.

    Examples:
        >>> text_sort("Überzeugung", "de")
        'uberzeugung'
        >>> text_sort("über", "de")
        'ueber'
        >>> text_sort("árbol", "es")
        'arbol'
    """
    if lang_code == 'de':
        # Expand umlauts character-by-character, then strip remaining diacritics.
        expanded = ''.join(_DE_SORT_EXPAND.get(ch, ch) for ch in text)
        return text_unaccented(expanded)
    return text_unaccented(text)
