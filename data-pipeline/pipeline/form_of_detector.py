"""Form-of entry detector for Wiktextract JSON entries.

A "form-of" entry is one whose EVERY sense is a grammatical inflection or
variant reference rather than a substantive definition.  Such entries must not
become lemma rows in the dictionary.

Architecture position: imported by entry_filter.py and build_pack.py.

Detection uses two complementary strategies per sense:
  1. Structural: a sense has 'form-of' in its tag list AND a non-empty form_of
     reference list (populated by the Wiktextract parser when it recognises an
     inflected-form entry).  More reliable for compound phrases like "simple
     past and past participle of win" that do not match any single prefix.
  2. Gloss-prefix: ALL glosses in the sense start with a known form-of marker
     phrase such as "past tense of" or "plural of".

All-senses rule: an entry is treated as form-of ONLY when EVERY one of its
senses passes either check.  If even one sense is substantive the entry is kept
as a lemma row.  This prevents incorrectly dropping entries like "people"
(sense[0] = "plural of person", senses[1-6] = substantive definitions) or
Spanish pronouns that have both a form-of sense and an independent meaning.

is_first_sense_primary() is retained for reporting: it identifies entries where
the old first-sense heuristic would have dropped an entry that the new rule
correctly keeps (entries with a form-of first sense but at least one substantive
subsequent sense).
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
    "simple subjunctive of",
    "past subjunctive of",
    "imperfect of",
    "conditional of",
    "imperative of",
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
        target: str | None = word.lower() if word else None
        if target:
            # Strip trailing punctuation that sometimes appears in Wiktextract
            # target words (e.g. "schließen." → "schließen").
            target = target.rstrip('.,:;!?')
            # Reject targets that are empty after stripping or still contain a
            # period (e.g. abbreviation artifacts like "v.t." are not real lemmas).
            if not target or '.' in target:
                target = None
        return True, target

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
    gloss_target: str | None = None
    if form_of_list:
        word = form_of_list[0].get('word', '')
        if word:
            gloss_target = word.lower()
            # Strip trailing punctuation that sometimes appears in Wiktextract
            # target words (e.g. "schließen." → "schließen").
            gloss_target = gloss_target.rstrip('.,:;!?')
            # Reject targets that are empty after stripping or still contain a
            # period (e.g. abbreviation artifacts like "v.t." are not real lemmas).
            if not gloss_target or '.' in gloss_target:
                gloss_target = None

    # Fallback: extract the target by taking the token after the last " of "
    # in the first gloss.  Covers entries where Wiktextract did not emit a
    # structured form_of list (e.g. some older Wiktionary entries).
    if not gloss_target:
        gl0 = glosses[0].strip().lower()
        of_idx = gl0.rfind(' of ')
        if of_idx != -1:
            rest = gl0[of_idx + 4:].strip().split()
            if rest:
                gloss_target = rest[0]
                # Strip trailing punctuation from gloss-extracted target too.
                gloss_target = gloss_target.rstrip('.,:;!?')
                if not gloss_target or '.' in gloss_target:
                    gloss_target = None

    return True, gloss_target


def is_form_of(entry: dict) -> tuple[bool, str | None]:
    """Return (True, target_lemma) if EVERY sense of this entry is a form-of reference.

    All-senses rule: if even one sense is substantive (not a form-of reference),
    the entry is treated as a real lemma and kept.  This prevents incorrectly
    dropping entries like "people" (sense[0] = "plural of person" but senses
    1-6 are substantive definitions) or Spanish pronouns with mixed senses.

    The returned target lemma is taken from the FIRST sense that provides one.
    If no target lemma can be extracted from any sense, the entry is kept rather
    than silently dropped without being able to attribute its frequency.

    Args:
        entry: Parsed Wiktextract JSON object for a single dictionary entry.

    Returns:
        (True, target_lemma_lower) if every sense is a form-of reference and a
        target could be found.
        (False, None) if any sense is substantive, or if no target was found.
    """
    senses = entry.get('senses', [])
    if not senses:
        # No senses — treat as substantive to be safe.
        return False, None

    # Check every sense; bail out as soon as a substantive one is found.
    first_target: str | None = None
    for sense in senses:
        is_fo, target = _is_sense_form_of(sense)
        if not is_fo:
            # At least one substantive sense — keep the entry as a lemma.
            return False, None
        # Capture the target from the first sense that provides one.
        if first_target is None and target:
            first_target = target

    # Every sense is form-of.  Return with the first available target.
    if first_target:
        return True, first_target

    # Could not extract a target lemma — keep the entry rather than dropping
    # it without being able to attribute its frequency.
    return False, None


def is_first_sense_primary(entry: dict) -> bool:
    """Return True when the first sense is form-of but a later sense is substantive.

    Under the new all-senses rule, is_form_of() returns False for such entries
    (they are kept as lemmas).  This function identifies entries that the OLD
    first-sense-primary heuristic would have incorrectly dropped — now used only
    for reporting and diagnostics, not for filtering decisions.

    An entry matches when:
    - sense[0] is a form-of reference (structural or gloss-prefix), AND
    - at least one of sense[1+] is NOT a form-of reference (is substantive).

    Args:
        entry: Parsed Wiktextract JSON object.

    Returns:
        True if the entry has a form-of first sense AND at least one substantive
        subsequent sense (i.e. the old rule would have dropped it but the new
        all-senses rule correctly keeps it).
    """
    senses = entry.get('senses', [])
    if len(senses) <= 1:
        return False
    # Check whether the first sense is form-of directly (not via is_form_of,
    # which now uses the all-senses rule and would return False for these entries).
    first_is_fo, _ = _is_sense_form_of(senses[0])
    if not first_is_fo:
        return False
    # True when any subsequent sense is substantive (not a form-of reference).
    # These are exactly the entries the old rule would have dropped incorrectly.
    return any(not _is_sense_form_of(s)[0] for s in senses[1:])
