"""Tests for pipeline/form_of_detector.py.

Verifies that is_form_of() correctly identifies form-of entries using:
  - structural sense tags ('form-of' in sense.tags + non-empty form_of list)
  - gloss-prefix matching (including the new compound phrases)
  - first-sense-primary heuristic (entry is form-of when first sense is)

Also verifies that is_first_sense_primary() correctly identifies entries
caught by the heuristic but not by the strict all-senses rule.
"""

import pytest
from pipeline.form_of_detector import is_form_of, is_first_sense_primary


# ---------------------------------------------------------------------------
# Basic gloss-prefix detection (pre-existing behaviour)
# ---------------------------------------------------------------------------

def test_form_of_entry_gloss_prefix() -> None:
    """Entry with a 'past tense of' gloss and form_of list is detected.

    A sense whose gloss starts with a known form-of prefix AND whose form_of
    list contains the base lemma must yield (True, 'schliessen').
    """
    entry = {
        'word': 'schloss',
        'pos': 'verb',
        'senses': [
            {
                'glosses': ['past tense of schließen'],
                'form_of': [{'word': 'schließen'}],
            }
        ],
    }
    result = is_form_of(entry)
    assert result == (True, 'schließen'), f"Got {result!r}"


def test_non_form_of_entry() -> None:
    """Entry with a substantive first gloss is not form-of."""
    entry = {
        'word': 'run',
        'pos': 'verb',
        'senses': [
            {
                'glosses': ['To move swiftly on foot.'],
                'form_of': [],
            }
        ],
    }
    assert is_form_of(entry) == (False, None)


def test_plural_of_entry() -> None:
    """'plural of' prefix is recognised as a form-of gloss."""
    entry = {
        'word': 'banks',
        'pos': 'noun',
        'senses': [
            {
                'glosses': ['plural of bank'],
                'form_of': [{'word': 'bank'}],
            }
        ],
    }
    is_fo, target = is_form_of(entry)
    assert is_fo is True
    assert target == 'bank'


def test_no_senses_entry() -> None:
    """Entry with no senses at all is treated as substantive (kept)."""
    entry = {'word': 'xyz', 'pos': 'noun', 'senses': []}
    assert is_form_of(entry) == (False, None)


# ---------------------------------------------------------------------------
# New prefix: "simple past and past participle of"
# ---------------------------------------------------------------------------

def test_simple_past_and_past_participle_prefix() -> None:
    """'simple past and past participle of' is recognised as a form-of gloss.

    'won' has this exact gloss in Wiktextract.  The old prefix set only had
    'simple past of' and 'past participle of' (separately), missing this
    compound phrase when it appears without structural sense tags.
    """
    entry = {
        'word': 'won',
        'pos': 'verb',
        'senses': [
            {
                'glosses': ['simple past and past participle of win'],
                'form_of': [{'word': 'win'}],
            }
        ],
    }
    is_fo, target = is_form_of(entry)
    assert is_fo is True
    assert target == 'win'


# ---------------------------------------------------------------------------
# Structural sense-tag check ('form-of' in sense.tags + non-empty form_of)
# ---------------------------------------------------------------------------

def test_won_structural_form_of() -> None:
    """'won' detected via structural sense tags even with compound gloss.

    Real Wiktextract entry for 'won [verb]': sense-tags contain 'form-of' and
    form_of=[{word:'win'}].  The gloss "simple past and past participle of win"
    also matches the new prefix, but the structural check fires first.
    """
    entry = {
        'word': 'won',
        'pos': 'verb',
        'senses': [
            {
                'glosses': ['simple past and past participle of win'],
                'tags': ['form-of'],
                'form_of': [{'word': 'win'}],
            }
        ],
    }
    is_fo, target = is_form_of(entry)
    assert is_fo is True
    assert target == 'win'


def test_structural_check_requires_both_tag_and_form_of_list() -> None:
    """Structural check fires only when BOTH conditions hold.

    Having 'form-of' in sense tags without a form_of list must not trigger
    the structural check; the gloss-prefix path is used instead.
    """
    # 'form-of' tag present but form_of list is empty → gloss path used
    entry = {
        'word': 'schloss',
        'pos': 'verb',
        'senses': [
            {
                'glosses': ['simple past tense of schließen'],
                'tags': ['form-of'],
                'form_of': [],  # empty
            }
        ],
    }
    is_fo, target = is_form_of(entry)
    # Gloss prefix 'simple past tense of' still matches → still detected
    assert is_fo is True
    assert target == 'schließen'


# ---------------------------------------------------------------------------
# First-sense-primary heuristic
# ---------------------------------------------------------------------------

def test_was_kept_as_lemma_under_all_senses_rule() -> None:
    """'was' is kept as a lemma because it has a substantive secondary sense.

    Real structure: sense 0 has structural form-of fields (form_of=[{be}],
    tags=['form-of']); sense 1 is a real colloquial usage note with no form_of.
    All-senses rule: entry is form-of ONLY when every sense is form-of.
    'was' has a substantive sense 1, so is_form_of returns (False, None).
    is_first_sense_primary() correctly identifies it as a first-sense-primary
    pattern (for reporting), but that does not affect filter decisions.
    """
    entry = {
        'word': 'was',
        'pos': 'verb',
        'senses': [
            {
                'glosses': ['simple past tense of be'],
                'tags': ['form-of'],
                'form_of': [{'word': 'be'}],
            },
            {
                'glosses': ['Used in phrases with existential there.'],
                'tags': ['colloquial'],
                'form_of': [],
            },
        ],
    }
    is_fo, target = is_form_of(entry)
    assert is_fo is False, "all-senses rule keeps 'was' because sense 1 is substantive"
    assert target is None


def test_left_verb_kept_as_lemma_under_all_senses_rule() -> None:
    """'left [verb]' is kept as a lemma because it has a substantive secondary sense.

    Sense 0 matches a gloss-prefix form-of marker; sense 1 is a real adjective
    definition.  Under the all-senses rule the entry is NOT form-of.
    """
    entry = {
        'word': 'left',
        'pos': 'verb',
        'senses': [
            {
                # Matches 'simple past of' prefix
                'glosses': ['simple past of leave'],
                'form_of': [{'word': 'leave'}],
            },
            {
                'glosses': ['Remaining after others have been removed.'],
                'form_of': [],
            },
        ],
    }
    is_fo, target = is_form_of(entry)
    # Substantive sense 1 → entry is kept as a lemma
    assert is_fo is False
    assert target is None


def test_first_sense_substantive_keeps_entry() -> None:
    """When the first sense is substantive the entry is immediately kept.

    Subsequent senses (even if they are form-of) are not examined.
    This keeps the common (non-form-of) path O(1).
    """
    entry = {
        'word': 'found',
        'pos': 'verb',
        'senses': [
            {
                'glosses': ['To establish (a business, institution, etc.).'],
                'form_of': [],
            },
            {
                # This sense is form-of but the first is substantive → kept
                'glosses': ['simple past and past participle of find'],
                'tags': ['form-of'],
                'form_of': [{'word': 'find'}],
            },
        ],
    }
    assert is_form_of(entry) == (False, None)


# ---------------------------------------------------------------------------
# Real-word entries that must NOT be detected as form-of
# ---------------------------------------------------------------------------

def test_got_real_entry_not_form_of() -> None:
    """'got' with a real independent sense (Manglish 'have') is not form-of.

    The real dump entry for 'got [verb]' has an independent sense meaning
    'have' used in Manglish/Singapore English.  It must not be skipped.
    """
    entry = {
        'word': 'got',
        'pos': 'verb',
        'senses': [
            {
                'glosses': ['(Manglish, Singapore English) To have; to possess.'],
                'form_of': [],
            }
        ],
    }
    assert is_form_of(entry) == (False, None)


def test_left_adj_not_form_of() -> None:
    """'left [adj]' entry (independent direction adjective) is not form-of."""
    entry = {
        'word': 'left',
        'pos': 'adj',
        'senses': [
            {
                'glosses': ['On the left side of the body.'],
                'form_of': [],
            }
        ],
    }
    assert is_form_of(entry) == (False, None)


def test_saw_noun_not_form_of() -> None:
    """'saw [noun]' entry (a cutting tool) is not form-of."""
    entry = {
        'word': 'saw',
        'pos': 'noun',
        'senses': [
            {
                'glosses': ['A tool with a toothed blade used for cutting.'],
                'form_of': [],
            }
        ],
    }
    assert is_form_of(entry) == (False, None)


def test_found_establish_not_form_of() -> None:
    """'found [verb]' entry meaning 'to establish' is not form-of."""
    entry = {
        'word': 'found',
        'pos': 'verb',
        'senses': [
            {
                'glosses': ['To establish; to set up.'],
                'form_of': [],
            }
        ],
    }
    assert is_form_of(entry) == (False, None)


def test_can_modal_not_form_of() -> None:
    """'can [verb]' (modal auxiliary) is not form-of."""
    entry = {
        'word': 'can',
        'pos': 'verb',
        'senses': [
            {
                'glosses': ['To be able to.'],
                'form_of': [],
            }
        ],
    }
    assert is_form_of(entry) == (False, None)


def test_will_modal_not_form_of() -> None:
    """'will [verb]' (modal auxiliary) is not form-of."""
    entry = {
        'word': 'will',
        'pos': 'verb',
        'senses': [
            {
                'glosses': ['Used to express a future action or state.'],
                'form_of': [],
            }
        ],
    }
    assert is_form_of(entry) == (False, None)


def test_dicho_adj_not_form_of() -> None:
    """'dicho [adj]' (Spanish 'said, aforementioned') is not form-of."""
    entry = {
        'word': 'dicho',
        'pos': 'adj',
        'senses': [
            {
                'glosses': ['Said; aforementioned.'],
                'form_of': [],
            }
        ],
    }
    assert is_form_of(entry) == (False, None)


# ---------------------------------------------------------------------------
# Fallback: gloss-text target extraction when form_of list is absent/empty
# ---------------------------------------------------------------------------

def test_form_of_without_form_of_list_uses_gloss_fallback() -> None:
    """When form_of list is absent, the target is extracted from the gloss text.

    'past tense of schließen' → target extracted as 'schließen' via
    the rfind(' of ') fallback even when form_of is not populated.
    """
    entry = {
        'word': 'schloss',
        'pos': 'verb',
        'senses': [
            {
                'glosses': ['past tense of schließen'],
                # No form_of list at all
            }
        ],
    }
    is_fo, target = is_form_of(entry)
    assert is_fo is True
    assert target == 'schließen'


def test_form_of_with_malformed_form_of_item_uses_gloss_fallback() -> None:
    """form_of item without 'word' key falls back to gloss-text extraction."""
    entry = {
        'word': 'schloss',
        'pos': 'verb',
        'senses': [
            {
                'glosses': ['past tense of schließen'],
                'form_of': [{}],  # present but malformed — no 'word' key
            }
        ],
    }
    is_fo, target = is_form_of(entry)
    assert is_fo is True
    assert target == 'schließen', (
        f"Fallback must extract 'schließen' from gloss; got {target!r}"
    )


# ---------------------------------------------------------------------------
# is_first_sense_primary
# ---------------------------------------------------------------------------

def test_is_first_sense_primary_true_when_secondary_substantive() -> None:
    """is_first_sense_primary returns True for 'was'-like entries.

    The entry has a form-of first sense and a substantive second sense.
    is_form_of() returns False (all-senses rule keeps the entry as a lemma),
    but is_first_sense_primary returns True because the FIRST sense IS form-of
    while at least one subsequent sense is substantive.  Used for reporting only.
    """
    entry = {
        'word': 'was',
        'pos': 'verb',
        'senses': [
            {
                'glosses': ['simple past tense of be'],
                'tags': ['form-of'],
                'form_of': [{'word': 'be'}],
            },
            {
                'glosses': ['Used in phrases with existential there.'],
                'tags': ['colloquial'],
                'form_of': [],
            },
        ],
    }
    assert is_first_sense_primary(entry) is True


def test_is_first_sense_primary_false_when_all_form_of() -> None:
    """is_first_sense_primary returns False when every sense is form-of.

    All senses are form-of references, so the entry would be caught even by
    the strict all-senses rule.  is_first_sense_primary must return False.
    """
    entry = {
        'word': 'schloss',
        'pos': 'verb',
        'senses': [
            {
                'glosses': ['simple past of schließen'],
                'form_of': [{'word': 'schließen'}],
            }
        ],
    }
    assert is_first_sense_primary(entry) is False


def test_is_first_sense_primary_false_when_not_form_of() -> None:
    """is_first_sense_primary returns False when entry is not form-of at all."""
    entry = {
        'word': 'run',
        'pos': 'verb',
        'senses': [
            {'glosses': ['To move swiftly on foot.'], 'form_of': []},
            {'glosses': ['A sequence of consecutive hits.'], 'form_of': []},
        ],
    }
    assert is_first_sense_primary(entry) is False
