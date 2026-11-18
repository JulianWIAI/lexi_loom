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
        """A word that appears only in forms lists is excluded."""
        ef = EntryFilter()
        lemma = _make_entry('weiß', 'adj', ['White.'], forms=['weißen', 'weißer'])
        ef.ingest(lemma)
        form_entry = _make_entry('weißen', 'adj', ['Some gloss.'])
        ef.ingest(form_entry)
        # 'weißen' has no independent non-form-of entry → skip
        # (form_entry has real glosses but is in forms list; it has no entry that
        # passed is_form_of cleanly as a non-fo headword... wait)
        # Actually 'weißen' would go into _non_fo_headwords since is_form_of returns False
        # So Rule 2 would NOT fire here. Rule 2 only fires for words with NO entry at all.
        # Let's test with a word that has NO entry in the dump at all.
        ef2 = EntryFilter()
        lemma2 = _make_entry('frei', 'adj', ['Free.'], forms=['freier', 'am_freiesten'])
        ef2.ingest(lemma2)
        # 'freier' has no entry in the dump at all → should be skipped
        ghost_entry = _make_entry('freier', 'adj', ['some real gloss'])
        # Do NOT ingest ghost_entry (simulate: freier has no dump entry)
        skip, target = ef2.should_skip(ghost_entry)
        assert skip, "'freier' should be skipped: in forms list, no independent entry"
        assert target == 'frei'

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

    def test_fo_map_property(self):
        """fo_map exposes forms-list entries for frequency rollup."""
        ef = EntryFilter()
        lemma = _make_entry('frei', 'adj', ['Free.'], forms=['freier'])
        ef.ingest(lemma)
        fo = ef.fo_map
        # 'freier' has no independent entry → should appear in fo_map
        assert 'freier' in fo
        assert fo['freier'] == 'frei'
