"""Form-of entry detector for Wiktextract JSON entries.

A "form-of" entry is one whose every sense is merely a grammatical inflection or
variant reference (e.g. "past tense of schließen") rather than a substantive
definition.  Such entries must not become lemma rows in the dictionary.

Architecture position: imported by build_pack.py during the dump streaming pass.
"""

from __future__ import annotations

# Common gloss prefixes that mark a sense as a grammatical form-of reference
# rather than a substantive definition.  Prefixes are lowercased for comparison.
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


def is_form_of(entry: dict) -> tuple[bool, str | None]:
    """Return (True, target_lemma) if every sense in this entry is a form-of reference.

    A form-of entry must satisfy both conditions:
      1. At least one sense has a non-empty 'form_of' list.
      2. No sense has a substantive gloss (a gloss is substantive if its lowercased
         text does not start with any string in _FORM_OF_PREFIXES).

    If both conditions hold, the target lemma is taken from the first sense whose
    'form_of' list is non-empty (the 'word' field of the first item in that list).

    Args:
        entry: Parsed Wiktextract JSON object for a single dictionary entry.

    Returns:
        (True, target_lemma_lower) if the entry is purely a form-of reference.
        (False, None) if the entry has any substantive sense or no form_of data.
    """
    senses = entry.get('senses', [])
    if not senses:
        # No senses at all — treat as substantive (keep the entry).
        return False, None

    has_form_of_sense = False
    target_lemma: str | None = None

    for sense in senses:
        glosses = sense.get('glosses', [])
        # A gloss is substantive if it does not start with any form-of prefix.
        for gloss in glosses:
            gloss_lower = gloss.strip().lower()
            if not any(gloss_lower.startswith(prefix) for prefix in _FORM_OF_PREFIXES):
                # Found a substantive gloss — this entry is not purely form-of.
                return False, None

        # Check whether this sense has a form_of list (pointing to the base lemma).
        form_of_list = sense.get('form_of', [])
        if form_of_list:
            has_form_of_sense = True
            if target_lemma is None:
                # Record the target from the first form_of item encountered.
                first_target = form_of_list[0].get('word', '')
                if first_target:
                    target_lemma = first_target.lower()

    if has_form_of_sense and target_lemma:
        return True, target_lemma

    # Fallback: if every gloss was a form-of marker but no 'form_of' list was
    # present in any sense, try to extract the target from the gloss text itself.
    # Pattern: take the last token after "of " in the first form-of gloss.
    # This handles entries where the Wiktextract parser emitted a gloss such as
    # "simple past tense of schließen" without a structured form_of field.
    if not has_form_of_sense and senses:
        # Verify that ALL senses had only form-of glosses (we have not returned
        # False yet, so the loop completed without finding a substantive gloss).
        for sense in senses:
            for gloss in sense.get('glosses', []):
                gloss_lower = gloss.strip().lower()
                # Find the last " of " occurrence and take the remainder as target.
                of_idx = gloss_lower.rfind(' of ')
                if of_idx != -1:
                    candidate = gloss[of_idx + 4:].strip().split()[0] if gloss[of_idx + 4:].strip() else ''
                    if candidate:
                        return True, candidate.lower()

    # Either no form_of list was found, or no usable target word was present.
    return False, None
