"""Tests for pipeline/normalizer.py.

Covers text_unaccented() and text_sort() with hand-written expected values
for English, German, and Spanish input strings, plus a parametrized suite
loaded from tests/fixtures/normalizer_cases.csv.

The CSV covers the characters ß, ä, ö, ü, ñ, é and uppercase variants and
is shared with the app test session so the same cases can be reused.
"""

import csv
import pathlib
import pytest
from pipeline.normalizer import text_sort, text_unaccented

# ---------------------------------------------------------------------------
# CSV-driven parametrized tests
# ---------------------------------------------------------------------------

_FIXTURES_DIR = pathlib.Path(__file__).parent / 'fixtures'


def _load_normalizer_cases() -> list[tuple[str, str, str, str]]:
    """Load test cases from normalizer_cases.csv.

    Returns a list of (input, lang, fn, expected) tuples, skipping comment
    lines and blank lines.

    Returns:
        List of (input, lang, fn, expected) tuples.
    """
    cases: list[tuple[str, str, str, str]] = []
    csv_path = _FIXTURES_DIR / 'normalizer_cases.csv'
    with csv_path.open(encoding='utf-8', newline='') as fh:
        reader = csv.DictReader(row for row in fh if not row.startswith('#'))
        for row in reader:
            if not row.get('input'):
                continue
            cases.append((row['input'], row['lang'], row['fn'], row['expected']))
    return cases


@pytest.mark.parametrize('input_text,lang,fn,expected', _load_normalizer_cases())
def test_normalizer_csv_cases(
    input_text: str,
    lang: str,
    fn: str,
    expected: str,
) -> None:
    """Parametrized test driven by tests/fixtures/normalizer_cases.csv.

    Covers ß, ä, ö, ü, ñ, é, uppercase, and multi-character words for both
    text_unaccented() and text_sort().  The same CSV is used by the app test
    session for consistency.
    """
    if fn == 'unaccented':
        result = text_unaccented(input_text)
    elif fn == 'sort':
        result = text_sort(input_text, lang)
    else:
        pytest.fail(f"Unknown fn {fn!r} in CSV")
    assert result == expected, (
        f"normalizer({input_text!r}, lang={lang!r}, fn={fn!r}): "
        f"expected {expected!r}, got {result!r}"
    )


class TestTextUnaccented:
    """Tests for text_unaccented(): diacritic removal and lowercasing."""

    def test_plain_ascii_lowercased(self) -> None:
        """ASCII text is simply lowercased."""
        assert text_unaccented("Hello") == "hello"

    def test_spanish_tilde(self) -> None:
        """Spanish ñ loses its tilde."""
        assert text_unaccented("niño") == "nino"

    def test_french_accent(self) -> None:
        """French accented vowels are stripped to base letters."""
        assert text_unaccented("café") == "cafe"

    def test_german_umlaut_stripped(self) -> None:
        """German umlauts are stripped to base letters (not expanded)."""
        # text_unaccented strips ä→a, ö→o, ü→u (no expansion).
        assert text_unaccented("Schöpfung") == "schopfung"

    def test_german_sharp_s(self) -> None:
        """ß and ẞ are both converted to 'ss' via _NONDECOMPOSABLE_TABLE."""
        # NFD does not decompose ß; _NONDECOMPOSABLE_TABLE substitutes it
        # explicitly so that searching "strasse" finds "Straße" in the FTS index.
        assert text_unaccented("Straße") == "strasse"
        assert text_unaccented("ß") == "ss"
        assert text_unaccented("ẞ") == "ss"

    def test_already_unaccented(self) -> None:
        """Input with no diacritics is returned lowercased unchanged."""
        assert text_unaccented("bank") == "bank"

    def test_uppercase_stripped(self) -> None:
        """Uppercase letters with diacritics are lowercased and stripped."""
        assert text_unaccented("ÜBER") == "uber"

    def test_empty_string(self) -> None:
        """Empty input returns empty output."""
        assert text_unaccented("") == ""


class TestTextSort:
    """Tests for text_sort(): language-specific collation key generation."""

    def test_german_umlaut_expanded(self) -> None:
        """German ä expands to 'ae' in sort key (DIN 5007 Variant 1)."""
        assert text_sort("über", "de") == "ueber"

    def test_german_o_umlaut_expanded(self) -> None:
        """German ö expands to 'oe'."""
        assert text_sort("öl", "de") == "oel"

    def test_german_u_umlaut_expanded(self) -> None:
        """German ü expands to 'ue'."""
        assert text_sort("über", "de") == "ueber"

    def test_german_sharp_s_expanded(self) -> None:
        """German ß expands to 'ss' in sort key."""
        assert text_sort("Straße", "de") == "strasse"

    def test_non_german_no_expansion(self) -> None:
        """For non-German languages, diacritics are stripped without expansion."""
        # Spanish: ñ → n, not 'nn'
        assert text_sort("niño", "es") == "nino"

    def test_english_simple(self) -> None:
        """English sort key is just lowercase."""
        assert text_sort("Bank", "en") == "bank"

    def test_german_uppercase_umlaut(self) -> None:
        """Uppercase German umlauts are lowercased after expansion."""
        assert text_sort("Über", "de") == "ueber"


class TestNonDecomposable:
    """Tests for the _NONDECOMPOSABLE_TABLE substitutions in text_unaccented().

    These characters are absent from NFD output and must be handled explicitly
    so that FTS search works across the ß/ss, ø/o, œ/oe, etc. spelling variants.
    """

    def test_nordic_o_stroke(self) -> None:
        """ø and Ø become 'o'."""
        assert text_unaccented("ø") == "o"
        assert text_unaccented("Ø") == "o"
        assert text_unaccented("Øre") == "ore"

    def test_nordic_ae_ligature(self) -> None:
        """æ and Æ become 'ae'."""
        assert text_unaccented("æ") == "ae"
        assert text_unaccented("Æ") == "ae"

    def test_french_oe_ligature(self) -> None:
        """œ and Œ become 'oe'."""
        assert text_unaccented("œ") == "oe"
        assert text_unaccented("Œ") == "oe"
        assert text_unaccented("cœur") == "coeur"

    def test_polish_l_stroke(self) -> None:
        """ł and Ł become 'l'."""
        assert text_unaccented("ł") == "l"
        assert text_unaccented("Ł") == "l"

    def test_croatian_d_stroke(self) -> None:
        """đ and Đ become 'd'."""
        assert text_unaccented("đ") == "d"
        assert text_unaccented("Đ") == "d"

    def test_sort_delegates_to_unaccented_for_nondecomposable(self) -> None:
        """text_sort delegates to text_unaccented, so nondecomposable map applies."""
        # Non-German lang: text_sort calls text_unaccented directly.
        assert text_sort("cœur", "fr") == "coeur"
        assert text_sort("Øre", "no") == "ore"
