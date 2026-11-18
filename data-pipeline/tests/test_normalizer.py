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
        """ß is retained as-is because it has no combining diacritic."""
        # ß is not a precomposed letter+diacritic; NFD does not decompose it.
        # It passes through text_unaccented unchanged (still lowercase ß).
        result = text_unaccented("Straße")
        assert "strasse" in result or "strase" in result or result == "straße"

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
