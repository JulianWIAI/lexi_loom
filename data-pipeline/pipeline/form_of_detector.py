"""Form-of entry detector for Wiktextract JSON entries.

A "form-of" entry is one that is primarily a grammatical inflection or variant
reference rather than a substantive definition.  Such entries must not become
lemma rows in the dictionary.

Architecture position: imported by entry_filter.py and build_pack.py.

Detection uses two complementary strategies per sense:
  1. Structural: a sense has 'form-of' in its tag list AND a non-empty form_of
     reference list (populated by the Wiktextract parser when it recognises an
     inflected-form entry).  More reliable for compound phrases like "simple
     past and past participle of win" that do not match any single prefix.
  2. Gloss-prefix: ALL glosses in the sense start with a known form-of marker
     phrase such as "past tense of" or "plural of".

First-sense-primary heuristic: if the first sense passes either check, the
whole entry is treated as form-of.  This handles entries like English "was"
(first sense: form of BE; second sense: colloquial existential-there usage)
where the secondary sense would otherwise prevent detection.

If the first sense is substantive the entry is immediately kept, without
examining remaining senses.
"""

from __future__ import annotations


# Common gloss prefixes that mark a sense as a grammatical form-of reference.
# Prefixes are compared (case-insensitively) against each gloss in a sense.
_FORM_OF_PREFIXES: tuple[str, ...] = (
    "inflection of",
    "plural of",
    "singular of",
    "genitive of",
    "dative of",
    "accusative of",
    "nominative of",
    "past tense of",
    "simple past of",
    "simple past tense of",
    "simple past and past participle of",   # e.g. "won" (simple past and past participle of win)
    "past and past participle of",
    "past participle of",
    "present tense of",
    "third-person",
    "first-person",
    "second-person",
    "feminine of",
    "masculine of",
    "diminutive of",
    "augmentative of",
    "comparative of",
    "superlative of",
    "alternative form of",
    "obsolete form of",
    "archaic form of",
    "misspelling of",
    "eye dialect of",
)


def _is_sense_form_of(sense: dict) -> tuple[bool, str | None]:
    """Return (is_fo, target_lemma_or_None) for a single Wiktextract sense.

    Applies the structural check first (more reliable for entries where
    Wiktextract recognised the inflected form explicitly), then the gloss-prefix
    check as a fallback.  The returned target lemma is lowercased.

    Args:
        sense: One sense dict from a Wiktextract entry's 'senses' list.

    Returns:
        (True, target_lower) if the sense is a form-of reference.
        (False, None) if the sense is a substantive definition.
    """
    sense_tags = sense.get('tags', [])
    form_of_list = sense.get('form_of', [])

    # Structural check: Wiktextract emits 'form-of' in sense tags and
    # populates form_of when it explicitly recognises an inflected form entry.
    if 'form-of' in sense_tags and form_of_list:
        word = form_of_list[0].get('word', '')
        return True, word.lower() if word else None

    # Gloss-prefix check: ALL glosses of this sense must begin with a form-of
    # marker.  Any substantive gloss (even a secondary one) makes the sense
    # non-form-of.
    glosses = sense.get('glosses', [])
    if not glosses:
        return False, None

    for gloss in glosses:
        gl = gloss.strip().lower()
        if not any(gl.startswith(prefix) for prefix in _FORM_OF_PREFIXES):
            return False, None

    # Every gloss in this sense starts with a form-of marker.
    # Try to get the target lemma from the structured form_of list first.
    target: str | None = None
    if form_of_list:
        word = form_of_list[0].get('word', '')
        if word:
            target = word.lower()

    # Fallback: extract the target by taking the token after the last " of "
    # in the first gloss.  Covers entries where Wiktextract did not emit a
    # structured form_of list (e.g. some older Wiktionary entries).
    if not target:
        gl0 = glosses[0].strip().lower()
        of_idx = gl0.rfind(' of ')
        if of_idx != -1:
            rest = gl0[of_idx + 4:].strip().split()
            if rest:
                target = rest[0]

    return True, target


def is_form_of(entry: dict) -> tuple[bool, str | None]:
    """Return (True, target_lemma) if this entry is primarily a form-of reference.

    Uses a first-sense-primary heuristic: if the first sense is a form-of
    reference (structural check or gloss-prefix check), the entry is treated as
    form-of regardless of any subsequent senses.  This handles entries where a
    minor secondary sense — such as a colloquial usage note or a rare homograph
    — would otherwise prevent detection.

    If the first sense is substantive the entry is immediately kept, without
    examining remaining senses.  This keeps the common (non-form-of) path O(1).

    A usable target lemma must be found; if neither the first sense nor any
    subsequent sense yields one, the entry is kept to avoid silently dropping
    an entry we cannot roll frequency up for.

    Args:
        entry: Parsed Wiktextract JSON object for a single dictionary entry.

    Returns:
        (True, target_lemma_lower) if the entry is primarily a form-of reference.
        (False, None) if the first sense is substantive or no target is found.
    """
    senses = entry.get('senses', [])
    if not senses:
        # No senses — treat as substantive to be safe.
        return False, None

    first_is_fo, first_target = _is_sense_form_of(senses[0])
    if not first_is_fo:
        return False, None

    # First sense is form-of.  Accept the entry as form-of and find a target.
    target = first_target
    if target is None:
        # Scan remaining senses for a usable target lemma.
        for sense in senses[1:]:
            _, t = _is_sense_form_of(sense)
            if t:
                target = t
                break

    if target:
        return True, target

    # Could not extract a target lemma — keep the entry rather than dropping
    # it without being able to attribute its frequency.
    return False, None


def is_first_sense_primary(entry: dict) -> bool:
    """Return True if this entry is form-of solely due to the first-sense heuristic.

    An entry is 'first-sense-primary' when is_form_of() returns True AND at
    least one subsequent sense (index 1+) is not a form-of reference.  Used in
    build_pack to track potential secondary-sense coverage loss for the report
    written to pack meta.

    Args:
        entry: Parsed Wiktextract JSON object.

    Returns:
        True if the entry would NOT have been caught by a strict all-senses
        rule but IS caught by the first-sense-primary heuristic.
    """
    senses = entry.get('senses', [])
    if len(senses) <= 1:
        return False
    is_fo, _ = is_form_of(entry)
    if not is_fo:
        return False
    # True when any subsequent sense is substantive (not a form-of reference).
    return any(not _is_sense_form_of(s)[0] for s in senses[1:])
