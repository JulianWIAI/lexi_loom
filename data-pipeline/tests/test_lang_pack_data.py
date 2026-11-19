"""Real-data tests for language-specific normalizer behaviour and pipeline rules.

Verifies that:
  - French special characters (œ, ç, ligatures) are normalised correctly
  - 'aujourd'hui' (apostrophe in the middle) is NOT excluded by Rule A1
  - Dutch ij passes through text_unaccented unchanged
  - Dutch 'opslaan' is not misidentified as a form-of
  - Italian accented vowels and elision words are normalised correctly
  - Italian elision fragments (l', d', etc.) are excluded by Rule A1,
    but full words like 'uomo' are not

None of these tests require pre-built .db files; they test pure functions only.

Architecture position: unit tests for pipeline/normalizer.py and
pipeline/build_pack.py helpers.
"""

from __future__ import annotations

import pytest

from pipeline.normalizer import text_unaccented, text_sort
from pipeline.build_pack import _compute_apostrophe_exclusions
from pipeline.form_of_detector import is_form_of


# ---------------------------------------------------------------------------
# French normalizer
# ---------------------------------------------------------------------------


class TestFrenchNormalizer:
    """text_unaccented must handle French special characters correctly."""

    def test_oe_ligature(self) -> None:
        """œ in 'cœur' maps to 'oe', so FTS query 'coeur' finds the word."""
        assert text_unaccented("cœur") == "coeur"

    def test_oe_ligature_uppercase(self) -> None:
        """Œ (uppercase ligature) also maps to 'oe'."""
        assert text_unaccented("Œil") == "oeil"

    def test_cedilla_stripped(self) -> None:
        """ç loses its cedilla to become 'c'."""
        assert text_unaccented("garçon") == "garcon"
        assert text_unaccented("façade") == "facade"

    def test_e_acute_stripped(self) -> None:
        """é loses its accent."""
        assert text_unaccented("été") == "ete"

    def test_e_grave_stripped(self) -> None:
        """è loses its grave accent."""
        assert text_unaccented("père") == "pere"

    def test_e_circumflex_stripped(self) -> None:
        """ê loses its circumflex."""
        assert text_unaccented("forêt") == "foret"

    def test_sort_key_french(self) -> None:
        """French sort key is the same as text_unaccented (no expansion rules)."""
        assert text_sort("cœur", "fr") == "coeur"
        assert text_sort("garçon", "fr") == "garcon"


# ---------------------------------------------------------------------------
# 'aujourd'hui' — internal apostrophe must NOT be an apostrophe exclusion
# ---------------------------------------------------------------------------


class TestAujourdhuiApostrophe:
    """'aujourd'hui' has an apostrophe in the middle, not at start or end.

    Rule A1 in build_pack.py excludes headwords whose TEXT starts or ends
    with an apostrophe (contractions like l', d', 's).  'aujourd'hui' must
    not be caught by that rule.
    """

    def test_apostrophe_in_middle_not_excluded(self) -> None:
        """'aujourd'hui' is not excluded by _compute_apostrophe_exclusions."""
        # Minimal synthetic entry simulating what build_pack receives.
        fake_entry = {'word': "aujourd'hui", 'pos': 'adv', 'senses': []}
        result = _compute_apostrophe_exclusions([(fake_entry, 0)])
        assert "aujourd'hui" not in result, (
            "'aujourd'hui' should not be excluded by Rule A1 (apostrophe in middle)"
        )

    def test_apostrophe_in_middle_unicode_apostrophe(self) -> None:
        """Same test with Unicode right-single-quotation mark (U+2019), which
        Wiktextract sometimes uses as an apostrophe."""
        fake_entry = {'word': "aujourd’hui", 'pos': 'adv', 'senses': []}
        result = _compute_apostrophe_exclusions([(fake_entry, 0)])
        assert "aujourd’hui" not in result

    def test_elision_clitic_is_excluded(self) -> None:
        """Elision fragments like "l'" and "d'" ARE excluded (apostrophe at end)."""
        entries = [
            ({"word": "l'", "pos": "art", "senses": []}, 0),
            ({"word": "d'", "pos": "prep", "senses": []}, 0),
            ({"word": "'s", "pos": "particle", "senses": []}, 0),
        ]
        result = _compute_apostrophe_exclusions(entries)
        assert "l'" in result
        assert "d'" in result
        assert "'s" in result

    def test_full_word_not_excluded(self) -> None:
        """Normal words without leading/trailing apostrophes are not excluded."""
        entries = [
            ({"word": "maison", "pos": "noun", "senses": []}, 0),
            ({"word": "aujourd'hui", "pos": "adv", "senses": []}, 0),
        ]
        result = _compute_apostrophe_exclusions(entries)
        assert "maison" not in result
        assert "aujourd'hui" not in result


# ---------------------------------------------------------------------------
# Dutch normalizer
# ---------------------------------------------------------------------------


class TestDutchNormalizer:
    """Dutch ij digraph must pass through text_unaccented without change.

    Dutch ij is two separate Unicode code points (U+0069 + U+006A) and not
    a ligature, so text_unaccented must not alter it.  IJ (ij-uppercase as a
    single U+0132 character) may appear in some sources; it should map to 'ij'.
    """

    def test_ij_digraph_unchanged(self) -> None:
        """'ij' (two plain ASCII letters) passes through text_unaccented unchanged."""
        assert text_unaccented("rijden") == "rijden"
        assert text_unaccented("ijs") == "ijs"
        assert text_unaccented("bijzonder") == "bijzonder"

    def test_ij_uppercase_digraph_lowercased(self) -> None:
        """'IJ' (two ASCII letters, uppercase) is lowercased to 'ij'."""
        assert text_unaccented("IJsberg") == "ijsberg"

    def test_ij_ligature_unicode(self) -> None:
        """U+0132 (IJ ligature) maps to 'ij' via NFD + lowercase."""
        # U+0132 decomposes under NFD to I+J (U+0049 + U+004A) → lowercased 'ij'.
        assert text_unaccented("Ĳsberg") == "ijsberg"

    def test_dutch_diacritics_stripped(self) -> None:
        """Dutch trema (ë, ï, ü, ä, ö) is stripped to the base letter."""
        assert text_unaccented("naïef") == "naief"
        assert text_unaccented("zoëven") == "zoeven"

    def test_sort_key_dutch(self) -> None:
        """Dutch sort key is text_unaccented (no special expansion for ij)."""
        assert text_sort("rijden", "nl") == "rijden"
        assert text_sort("IJsberg", "nl") == "ijsberg"


# ---------------------------------------------------------------------------
# Dutch separable verb: 'opslaan' must not be a form-of
# ---------------------------------------------------------------------------


class TestDutchSeparableVerb:
    """'opslaan' (to save) is a full lemma, not a form-of another verb.

    Separable verbs in Dutch look like a prefix + base verb, but Wiktextract
    marks them as independent headwords.  The form-of detector must not flag
    them as inflected forms.
    """

    def test_opslaan_not_form_of(self) -> None:
        """'opslaan' with a real sense is not classified as a form-of entry."""
        entry = {
            'word': 'opslaan',
            'lang_code': 'nl',
            'pos': 'verb',
            'senses': [{'glosses': ['to save (a file)', 'to store']}],
        }
        # is_form_of returns (bool, target_lemma_or_None)
        result, _target = is_form_of(entry)
        assert not result, "'opslaan' should not be detected as a form-of entry"

    def test_aangeslagen_as_form_of(self) -> None:
        """Past-participle entry with explicit form_of tag IS a form-of."""
        entry = {
            'word': 'aangeslagen',
            'lang_code': 'nl',
            'pos': 'verb',
            'senses': [
                {
                    'glosses': ['past participle of aanslaan'],
                    'form_of': [{'word': 'aanslaan'}],
                }
            ],
        }
        result, _target = is_form_of(entry)
        assert result, (
            "'aangeslagen' with an explicit form_of tag should be detected as form-of"
        )


# ---------------------------------------------------------------------------
# Italian normalizer
# ---------------------------------------------------------------------------


class TestItalianNormalizer:
    """text_unaccented strips Italian accented vowels."""

    def test_a_grave(self) -> None:
        """à becomes 'a'."""
        assert text_unaccented("già") == "gia"
        assert text_unaccented("là") == "la"

    def test_e_acute(self) -> None:
        """é becomes 'e'."""
        assert text_unaccented("perché") == "perche"
        assert text_unaccented("poiché") == "poiche"

    def test_e_grave(self) -> None:
        """è becomes 'e'."""
        assert text_unaccented("è") == "e"
        assert text_unaccented("caffè") == "caffe"

    def test_i_acute(self) -> None:
        """í becomes 'i'."""
        assert text_unaccented("così") == "cosi"

    def test_o_grave(self) -> None:
        """ò becomes 'o'."""
        assert text_unaccented("però") == "pero"

    def test_u_grave(self) -> None:
        """ù becomes 'u'."""
        assert text_unaccented("più") == "piu"
        assert text_unaccented("virtù") == "virtu"

    def test_sort_key_italian(self) -> None:
        """Italian sort key is text_unaccented (no expansion rules)."""
        assert text_sort("già", "it") == "gia"
        assert text_sort("perché", "it") == "perche"


# ---------------------------------------------------------------------------
# Italian elision — l' excluded, 'uomo' not excluded
# ---------------------------------------------------------------------------


class TestItalianElision:
    """Italian elision fragments (l', dell', etc.) must be excluded by Rule A1.

    Full words that follow an elided article in speech (e.g. 'uomo') are
    independent headwords and must not be excluded.
    """

    def test_elision_fragment_excluded(self) -> None:
        """'l'' ends with an apostrophe → excluded by Rule A1."""
        entries = [
            ({"word": "l'", "pos": "art", "senses": []}, 0),
            ({"word": "dell'", "pos": "prep", "senses": []}, 0),
            ({"word": "un'", "pos": "art", "senses": []}, 0),
        ]
        result = _compute_apostrophe_exclusions(entries)
        assert "l'" in result
        assert "dell'" in result
        assert "un'" in result

    def test_uomo_not_excluded(self) -> None:
        """'uomo' is a full headword with no leading/trailing apostrophe."""
        entries = [
            ({"word": "uomo", "pos": "noun", "senses": []}, 0),
            ({"word": "amore", "pos": "noun", "senses": []}, 0),
        ]
        result = _compute_apostrophe_exclusions(entries)
        assert "uomo" not in result
        assert "amore" not in result
