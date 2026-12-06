"""Kana-to-romaji conversion for Japanese entries in the data pipeline.

Wraps pykakasi to produce Hepburn romanization from hiragana/katakana strings.
Used by build_pack.py when a Japanese entry has a kana reading but no
pre-computed romanization form in the Wiktextract data.

Architecture position: imported by build_pack.py (Japanese pack only).
"""

from __future__ import annotations

import unicodedata

import pykakasi as _pykakasi_module

# Instantiate once at module level to avoid per-call overhead; pykakasi.kakasi()
# is stateless after initialization.
_kks = _pykakasi_module.kakasi()

# Unicode ranges for hiragana and katakana (excluding the rare combining marks
# at the ends of each block which we do not expect in Wiktextract data).
_HIRAGANA_START: int = 0x3041  # ぁ (small a)
_HIRAGANA_END: int = 0x3096    # ゖ
_KATAKANA_START: int = 0x30A1  # ァ (small A)
_KATAKANA_END: int = 0x30F6    # ヶ
# Katakana middle dot, prolonged sound mark, and iteration marks are allowed
# in kana strings (e.g. コーヒー for coffee, ヽ ヾ iteration marks).
_KANA_EXTRA: frozenset[int] = frozenset({
    0x30FB,  # ・ katakana middle dot
    0x30FC,  # ー prolonged sound mark
    0x3005,  # 々 ideographic iteration mark (not kana but common in readings)
    0x309D,  # ゝ hiragana iteration mark
    0x309E,  # ゞ hiragana voiced iteration mark
    0x30FD,  # ヽ katakana iteration mark
    0x30FE,  # ヾ katakana voiced iteration mark
})


def is_kana(text: str) -> bool:
    """Return True if *text* consists entirely of kana characters.

    Accepts hiragana, katakana, the prolonged sound mark (ー), middle dot (・),
    and iteration marks.  Rejects kanji, Latin, digits, and mixed strings.

    Args:
        text: Any Unicode string.

    Returns:
        True when every character is a kana character (or allowed kana
        punctuation), False otherwise or for empty strings.

    Examples:
        >>> is_kana('ありがとう')
        True
        >>> is_kana('コーヒー')
        True
        >>> is_kana('食べる')
        False
        >>> is_kana('')
        False
    """
    if not text:
        return False
    for ch in text:
        cp = ord(ch)
        if (_HIRAGANA_START <= cp <= _HIRAGANA_END
                or _KATAKANA_START <= cp <= _KATAKANA_END
                or cp in _KANA_EXTRA):
            continue
        return False
    return True


def katakana_to_hiragana(text: str) -> str:
    """Convert katakana characters in *text* to their hiragana equivalents.

    Non-katakana characters are passed through unchanged.  Used to produce
    a uniform hiragana sort key so katakana entries sort alongside their
    hiragana equivalents in gojuon order rather than after all hiragana.

    The conversion is a simple codepoint offset: katakana U+30A1–U+30F6
    minus 0x60 gives hiragana U+3041–U+3096.

    Args:
        text: Unicode string potentially containing katakana.

    Returns:
        String with all katakana converted to hiragana; other characters
        unchanged.

    Examples:
        >>> katakana_to_hiragana('コーヒー')
        'こーひー'
        >>> katakana_to_hiragana('ありがとう')
        'ありがとう'
    """
    result: list[str] = []
    for ch in text:
        cp = ord(ch)
        if _KATAKANA_START <= cp <= _KATAKANA_END:
            result.append(chr(cp - 0x60))
        else:
            result.append(ch)
    return ''.join(result)


def kana_to_romaji(kana: str) -> str | None:
    """Return the Hepburn romanization of a kana string.

    Uses pykakasi for the conversion.  Handles hiragana, katakana, and mixed
    kana/kanji strings (kanji are also converted via pykakasi's internal
    morphological analysis).

    Args:
        kana: A kana string such as 'たべる' or 'コーヒー'.  May also contain
              kanji — pykakasi handles mixed input.

    Returns:
        Hepburn romanization string (e.g. 'taberu', 'koohii'), or None if the
        input is empty or pykakasi returns no usable output.

    Examples:
        >>> kana_to_romaji('たべる')
        'taberu'
        >>> kana_to_romaji('コーヒー')
        'koohii'
        >>> kana_to_romaji('ありがとう')
        'arigatou'
        >>> kana_to_romaji('')
        None
    """
    if not kana:
        return None
    try:
        items = _kks.convert(kana)
        romaji = ''.join(item.get('hepburn', '') for item in items)
        return romaji if romaji else None
    except Exception:
        return None


def extract_reading(entry: dict) -> str | None:
    """Extract the kana reading from a Wiktextract Japanese entry.

    Search order:
    1. ``sounds[].other`` — the kana string Wiktextract stores there
       (the documented ``kana`` key is usually empty; ``other`` holds the
       kana form for most Japanese entries).
    2. ``forms[]`` tagged ``'reading'`` or ``'hiragana'``.
    3. The entry's own word string when it is entirely kana.

    Args:
        entry: Parsed Wiktextract JSON dict for a Japanese entry.

    Returns:
        Hiragana string, or None if no reading is found.

    Examples:
        Entry for 食べる with sounds[0].other='たべる' returns 'たべる'.
    """
    # Priority 1: sounds[].other (most common location in Wiktextract JA data).
    for sound in entry.get('sounds', []):
        other = sound.get('other', '')
        if other and is_kana(other):
            return other

    # Priority 2: forms[] tagged as reading or hiragana.
    for form in entry.get('forms', []):
        tags = form.get('tags', [])
        if any(t in tags for t in ('reading', 'hiragana')):
            form_text = form.get('form', '')
            if form_text and is_kana(form_text):
                return form_text

    # Priority 3: the word itself is kana.
    word = entry.get('word', '')
    if word and is_kana(word):
        return word

    return None


def extract_romaji(entry: dict, reading: str | None = None) -> str | None:
    """Extract or derive the Hepburn romaji for a Wiktextract Japanese entry.

    Search order:
    1. ``forms[]`` tagged ``'romanization'`` — pre-computed Hepburn form.
    2. Convert *reading* via pykakasi (when a reading was found).

    Args:
        entry:   Parsed Wiktextract JSON dict for a Japanese entry.
        reading: Kana reading already extracted by extract_reading(), used as
                 fallback for pykakasi conversion.

    Returns:
        Hepburn romaji string, or None if neither source is available.

    Examples:
        Entry for 大きい with forms[0]={'form':'ōkii','tags':['romanization']}
        returns 'ōkii' (the Wiktextract value is used as-is).
    """
    # Priority 1: pre-computed romanization in forms list.
    for form in entry.get('forms', []):
        tags = form.get('tags', [])
        if 'romanization' in tags:
            romaji = form.get('form', '').strip()
            if romaji:
                return romaji

    # Priority 2: generate from kana reading via pykakasi.
    if reading:
        return kana_to_romaji(reading)

    return None
