"""Entry filter for Wiktextract dump entries.

Provides EntryFilter, the single authority that decides whether a Wiktextract
dump entry should become a lemma row.  Shared by build_base.py and
build_pack.py so that concepts are never created from entries the packs skip.

Two rules are applied:
  Rule 1 (gloss-based): every sense gloss begins with a form-of marker,
          as detected by form_of_detector.is_form_of().
  Rule 2 (forms-list): the word string appears in another entry's 'forms'
          list AND has no independent non-form-of entry of its own.

Usage — two-phase:
  ef = EntryFilter()
  for entry in stream:            # Phase 1: ingest ALL entries
      ef.ingest(entry)
  for entry in stream:            # Phase 2: query
      skip, target = ef.should_skip(entry)
"""
from __future__ import annotations
from pipeline.form_of_detector import is_form_of


class EntryFilter:
    """Two-phase filter that identifies entries to exclude as inflected forms.

    Phase 1 (ingest): call ingest() for every entry in the dump.
    Phase 2 (query):  call should_skip() for each entry to process.

    Both phases must use the same set of entries; typically the dump is
    streamed twice or all entries are buffered between phases.
    """

    def __init__(self) -> None:
        # Mapping from inflected-form string (lower) to its lemma (lower),
        # built from the 'forms' lists of non-form-of entries.
        self._forms_to_lemma: dict[str, str] = {}
        # Word strings that appear as an independent (non-form-of) headword.
        # A word in this set keeps its lemma row even if it also appears in
        # _forms_to_lemma (e.g. 'left' is both a form of 'leave' and an adj).
        self._non_fo_headwords: set[str] = set()

    def ingest(self, entry: dict) -> None:
        """Process one entry during Phase 1 to build internal maps.

        Call for every entry of the target language (the caller filters by
        lang_code before calling).

        Args:
            entry: Parsed Wiktextract JSON dict.
        """
        word = entry.get('word', '').strip()
        if not word:
            return
        word_lower = word.lower()

        is_fo, _ = is_form_of(entry)
        if is_fo:
            # Form-of entries don't contribute their own forms list; they are
            # themselves the inflected form.
            return

        # This entry is a real headword: record it and collect its forms.
        self._non_fo_headwords.add(word_lower)
        for form in entry.get('forms', []):
            form_text = form.get('form', '').strip()
            # Skip multi-word tokens and Wiktextract sentinel strings such as
            # 'no-table-tags'.  Single-token forms only.
            if form_text and ' ' not in form_text and form_text != word:
                fl = form_text.lower()
                if fl not in self._forms_to_lemma:
                    self._forms_to_lemma[fl] = word_lower

    def should_skip(self, entry: dict) -> tuple[bool, str | None]:
        """Return (skip, target_lemma_lower) for one entry during Phase 2.

        Call only after ingesting all entries.

        Returns:
            (True,  target_lower) if the entry is an inflected form.
            (False, None)         if the entry should become a lemma row.
        """
        word = entry.get('word', '').strip()
        if not word:
            return True, None
        word_lower = word.lower()

        # Rule 1: gloss-based detection (every sense is a form-of gloss).
        is_fo, target = is_form_of(entry)
        if is_fo and target:
            return True, target

        # Rule 2: forms-list detection.
        # Exclude only if the word string appears in another entry's forms list
        # AND the word has no independent headword entry of its own.
        if word_lower in self._forms_to_lemma and word_lower not in self._non_fo_headwords:
            return True, self._forms_to_lemma[word_lower]

        return False, None

    @property
    def fo_map(self) -> dict[str, str]:
        """Combined form → target-lemma map for frequency count rollup.

        Merges gloss-based form-of entries (from should_skip calls) with the
        forms-list entries that have no independent headword.  Call after all
        ingest() calls and all should_skip() calls have been completed.
        """
        # Note: gloss-based form-of entries are added by the caller (build_pack)
        # during its own first pass.  This property only surfaces forms-list
        # entries that the caller may have missed.
        return {
            f: lemma
            for f, lemma in self._forms_to_lemma.items()
            if f not in self._non_fo_headwords
        }
