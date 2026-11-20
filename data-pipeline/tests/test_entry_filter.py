"""Tests for the EntryFilter shared entry-filter module."""
import pytest
from pipeline.entry_filter import EntryFilter


def _make_entry(word: str, pos: str, glosses: list[str], forms: list[str] | None = None) -> dict:
    """Build a minimal Wiktextract-style entry dict for testing."""
    entry = {
        'word': word,
        'pos': pos,
        'senses': [{'glosses': [g]} for g in glosses],
    }
    if forms:
        entry['forms'] = [{'form': f} for f in forms]
    return entry


class TestEntryFilterGlossBased:
    """Rule 1: gloss-based form-of detection."""

    def test_form_of_entry_is_skipped(self):
        ef = EntryFilter()
        entry = _make_entry('schloss', 'verb', ['simple past tense of schließen'])
        ef.ingest(entry)
        skip, target = ef.should_skip(entry)
        assert skip
        assert target == 'schließen'

    def test_real_lemma_is_not_skipped(self):
        ef = EntryFilter()
        entry = _make_entry('Schloss', 'noun', ['A castle or palace.'])
        ef.ingest(entry)
        skip, _ = ef.should_skip(entry)
        assert not skip


class TestEntryFilterFormsListBased:
    """Rule 2: forms-list detection."""

    def test_form_only_word_is_skipped(self):
        """A word that appears only in forms lists is excluded (Rule 2).

        Rule 2 returns (True, None) since the correct winner among potentially
        multiple candidates cannot be determined without frequency data.  The
        actual target is resolved later in build_pack._resolve_fo_winners().
        """
        ef = EntryFilter()
        lemma2 = _make_entry('frei', 'adj', ['Free.'], forms=['freier', 'am_freiesten'])
        ef.ingest(lemma2)
        # 'freier' has no entry in the dump at all → should be skipped
        ghost_entry = _make_entry('freier', 'adj', ['some real gloss'])
        # Do NOT ingest ghost_entry (simulate: freier has no dump entry)
        skip, target = ef.should_skip(ghost_entry)
        assert skip, "'freier' should be skipped: in forms list, no independent entry"
        # target is None for Rule 2; winner resolved later by U score in build_pack
        assert target is None, "Rule 2 returns target=None; winner resolved by build_pack"

    def test_ambiguous_word_keeps_lemma(self):
        """A word that is both a form and an independent headword is kept."""
        ef = EntryFilter()
        lemma = _make_entry('leave', 'verb', ['To go away.'], forms=['left'])
        ef.ingest(lemma)
        # 'left' also has its own independent adj/noun entries
        left_adj = _make_entry('left', 'adj', ['On the left side.'])
        ef.ingest(left_adj)
        skip, _ = ef.should_skip(left_adj)
        assert not skip, "'left' has an independent entry → must not be skipped"

    def test_fo_map_multi_property(self):
        """fo_map_multi exposes multi-valued forms-list entries for frequency rollup.

        Each form maps to a list of candidate lemmas (since multiple lemma entries
        can include the same form in their forms[] list).  The winning target is
        resolved in build_pack._resolve_fo_winners() using U scores.
        """
        ef = EntryFilter()
        lemma = _make_entry('frei', 'adj', ['Free.'], forms=['freier'])
        ef.ingest(lemma)
        fo = ef.fo_map_multi
        # 'freier' has no independent entry → should appear in fo_map_multi
        assert 'freier' in fo
        # Multi-valued: list of candidates containing 'frei'
        assert 'frei' in fo['freier'], f"Expected 'frei' in candidates, got {fo['freier']}"

    def test_fo_map_multi_has_multiple_candidates(self):
        """When two lemmas claim the same form, fo_map_multi lists both candidates."""
        ef = EntryFilter()
        # Two German lemmas both include 'waren' in their forms list.
        ware = _make_entry('Ware', 'noun', ['A commodity.'], forms=['Waren', 'waren'])
        sein = _make_entry('sein', 'verb', ['To be.'], forms=['waren', 'war'])
        ef.ingest(ware)
        ef.ingest(sein)
        fo = ef.fo_map_multi
        assert 'waren' in fo, "'waren' claimed by two lemmas must appear in fo_map_multi"
        assert len(fo['waren']) >= 2, "Both 'ware' and 'sein' must be listed as candidates"
        assert 'ware' in fo['waren'], "'ware' (from Ware.forms) must be a candidate"
        assert 'sein' in fo['waren'], "'sein' (from sein.forms) must be a candidate"
