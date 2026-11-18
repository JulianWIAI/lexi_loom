"""Tests for pipeline/form_of_detector.py.

Verifies that is_form_of() correctly identifies pure inflection entries,
rejects entries with substantive glosses, and handles mixed entries.
"""

import pytest
from pipeline.form_of_detector import is_form_of


def test_form_of_entry() -> None:
    """Entry with one sense having form_of=[{'word':'schließen'}] is detected.

    A sense whose only gloss starts with 'past tense of' and whose form_of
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
    assert result == (True, 'schließen'), (
        f"Expected (True, 'schließen') but got {result!r}"
    )


def test_non_form_of_entry() -> None:
    """Entry with a substantive gloss is not detected as form-of.

    A sense whose gloss is a real definition (not a form-of prefix) must
    yield (False, None) even if the word could be an inflected form.
    """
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
    result = is_form_of(entry)
    assert result == (False, None), (
        f"Expected (False, None) but got {result!r}"
    )


def test_mixed_entry() -> None:
    """Entry where one sense is form-of and one is substantive yields (False, None).

    If any sense has a gloss that does not start with a form-of prefix the
    whole entry is treated as substantive and must not be excluded.
    """
    entry = {
        'word': 'left',
        'pos': 'verb',
        'senses': [
            {
                'glosses': ['simple past of leave'],
                'form_of': [{'word': 'leave'}],
            },
            {
                'glosses': ['Remaining after others have been removed.'],
                'form_of': [],
            },
        ],
    }
    result = is_form_of(entry)
    assert result == (False, None), (
        f"Mixed entry must not be excluded; got {result!r}"
    )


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
    """Entry with no senses at all is treated as substantive (not form-of)."""
    entry = {'word': 'xyz', 'pos': 'noun', 'senses': []}
    result = is_form_of(entry)
    assert result == (False, None)


def test_form_of_without_word_field() -> None:
    """form_of list item with no 'word' key does not cause a crash.

    If the target word cannot be extracted the entry is treated as substantive.
    """
    entry = {
        'word': 'schloss',
        'pos': 'verb',
        'senses': [
            {
                'glosses': ['past tense of schließen'],
                'form_of': [{}],  # no 'word' field
            }
        ],
    }
    result = is_form_of(entry)
    # Cannot determine target, so treated as non-form-of.
    assert result == (False, None)
