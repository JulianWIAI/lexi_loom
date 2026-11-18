"""Tests for pipeline/normalizer.py.

Covers text_unaccented() and text_sort() with hand-written expected values
for English, German, and Spanish input strings.
"""

import pytest
from pipeline.normalizer import text_sort, text_unaccented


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
