"""Tests for core selection logic, form-of exclusion, and core exclusion rules.

Covers:
  - Core headword selection per headword (all rows marked)
  - Form-of entries excluded from core
  - _recompute_freq_ranks frequency rollup
  - Rule A1: apostrophe-text exclusions from core
  - Rule A2: restricted-register exclusions from core
  - Manual exclusion helper (_load_core_exclusions)

Uses in-memory SQLite databases and minimal fixture data so no raw files
or real pipeline runs are required.

Architecture position: tests for pipeline/build_pack.py helpers.

Uses in-memory SQLite databases and minimal fixture data so no raw files
or real pipeline runs are required.

Architecture position: tests for pipeline/build_pack.py helpers.
"""

from __future__ import annotations

import sqlite3
import pytest

import tempfile
import pathlib

from pipeline.db_schema import create_pack_db
from pipeline.build_pack import (
    _CONTENT_POS, CORE_SIZE, _flush_lc,
    _compute_apostrophe_exclusions,
    _compute_restricted_headwords,
    _load_core_exclusions,
)


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

def _make_pack(conn: sqlite3.Connection) -> None:
    """Apply the pack schema to *conn*."""
    create_pack_db(conn)


def _insert_lemma(
    conn: sqlite3.Connection,
    text: str,
    pos: str,
    freq_rank: int | None,
) -> int:
    """Insert one lemma row and return its id."""
    cur = conn.execute(
        """INSERT INTO lemma(text, text_sort, text_unaccented, pos, freq_rank, is_core)
           VALUES (?, ?, ?, ?, ?, 0)""",
        (text, text.lower(), text.lower(), pos, freq_rank),
    )
    return cur.lastrowid


def _insert_concept(conn: sqlite3.Connection, stable_key: str, pos: str) -> int:
    """Insert a minimal concept row and return its id (into an in-memory DB)."""
    cur = conn.execute(
        "INSERT INTO concept(stable_key, gloss_en, pos) VALUES (?, ?, ?)",
        (stable_key, f"gloss for {stable_key}", pos),
    )
    return cur.lastrowid


def _mark_core_per_headword(
    pack_conn: sqlite3.Connection,
    core_size: int,
    excluded: set[str] | None = None,
) -> None:
    """Run the is_core update logic from build_pack against pack_conn.

    Replicates the SQL from run_build_pack step 5 without the full pipeline.
    Optionally accepts an *excluded* set of lowercase headword strings that
    must not be selected as core (mirrors the core_excl temp table).

    Args:
        pack_conn: In-memory SQLite connection with the pack schema applied.
        core_size: Maximum number of distinct headwords to mark as core.
        excluded:  Optional set of lowercase headword strings to exclude.
    """
    # Create the exclusion temp table mirroring the production code.
    pack_conn.execute(
        "CREATE TEMP TABLE IF NOT EXISTS core_excl(hw TEXT PRIMARY KEY)"
    )
    if excluded:
        pack_conn.executemany(
            "INSERT OR IGNORE INTO core_excl VALUES (?)",
            [(w,) for w in excluded],
        )

    pos_placeholders = ','.join('?' * len(_CONTENT_POS))
    content_pos_list = list(_CONTENT_POS)
    pack_conn.execute(
        f"""UPDATE lemma SET is_core = 1
            WHERE lower(text) IN (
                WITH core_headwords AS (
                    SELECT lower(l.text) AS hw
                    FROM lemma l
                    JOIN lemma_concept lc ON lc.lemma_id = l.id
                    WHERE l.pos IN ({pos_placeholders})
                      AND l.freq_rank IS NOT NULL
                      AND lower(l.text) NOT IN (SELECT hw FROM core_excl)
                    GROUP BY lower(l.text)
                    ORDER BY MIN(l.freq_rank) ASC
                    LIMIT {core_size}
                )
                SELECT hw FROM core_headwords
            )""",
        content_pos_list,
    )
    pack_conn.commit()


# ---------------------------------------------------------------------------
# Tests
# ---------------------------------------------------------------------------

class TestCoreSelectionPerHeadword:
    """is_core must be set for every row of a qualifying headword, not just one."""

    def test_all_rows_of_core_headword_are_marked(self) -> None:
        """All rows of the top-ranked headword receive is_core = 1.

        Fixture: "run" has 5 rows (noun + verb × 2 each at freq_rank=1).
        A second word "table" has freq_rank=2.  With core_size=1 only "run"
        qualifies.  All 5 "run" rows must be marked, plus 0 "table" rows.
        """
        conn = sqlite3.connect(":memory:")
        _make_pack(conn)

        # Insert a concept for the in-memory concept reference.
        # lemma_concept references concept.id, but concept is in base.db.
        # For the test we bypass FK checks (no PRAGMA foreign_keys = ON here).
        concept_noun = 1
        concept_verb = 2

        # Insert 5 rows for "run": 2 noun + 2 verb + 1 extra noun, all freq_rank=1.
        run_noun1 = _insert_lemma(conn, 'run', 'noun', 1)
        run_noun2 = _insert_lemma(conn, 'run', 'noun', 1)
        run_verb1 = _insert_lemma(conn, 'run', 'verb', 1)
        run_verb2 = _insert_lemma(conn, 'run', 'verb', 1)
        run_noun3 = _insert_lemma(conn, 'run', 'noun', 1)

        # "table" gets freq_rank=2.
        table_id = _insert_lemma(conn, 'table', 'noun', 2)

        # Connect lemmas to concept IDs (bypassing FK).
        lc_rows = [
            (run_noun1, concept_noun, 1),
            (run_noun2, concept_noun, 1),
            (run_verb1, concept_verb, 1),
            (run_verb2, concept_verb, 1),
            (run_noun3, concept_noun, 1),
            (table_id, concept_noun, 1),
        ]
        _flush_lc(conn.cursor(), lc_rows)
        conn.commit()

        # Mark core with size=1 (only the best headword qualifies).
        _mark_core_per_headword(conn, core_size=1)

        # All 5 "run" rows must be is_core=1.
        run_core_rows = conn.execute(
            "SELECT COUNT(*) FROM lemma WHERE lower(text) = 'run' AND is_core = 1"
        ).fetchone()[0]
        assert run_core_rows == 5, f"Expected 5, got {run_core_rows}"

        # "table" must not be core.
        table_core = conn.execute(
            "SELECT is_core FROM lemma WHERE id = ?", (table_id,)
        ).fetchone()[0]
        assert table_core == 0

        # Exactly 1 distinct headword is core.
        distinct_core_hw = conn.execute(
            "SELECT COUNT(DISTINCT lower(text)) FROM lemma WHERE is_core = 1"
        ).fetchone()[0]
        assert distinct_core_hw == 1

        conn.close()

    def test_headword_outside_top_n_not_core(self) -> None:
        """A word ranked beyond core_size=1 must have is_core = 0."""
        conn = sqlite3.connect(":memory:")
        _make_pack(conn)

        concept_id = 10
        word_a = _insert_lemma(conn, 'alpha', 'noun', 1)
        word_b = _insert_lemma(conn, 'beta', 'noun', 3001)

        _flush_lc(conn.cursor(), [(word_a, concept_id, 1), (word_b, concept_id, 1)])
        conn.commit()

        _mark_core_per_headword(conn, core_size=1)

        alpha_core = conn.execute(
            "SELECT is_core FROM lemma WHERE id = ?", (word_a,)
        ).fetchone()[0]
        beta_core = conn.execute(
            "SELECT is_core FROM lemma WHERE id = ?", (word_b,)
        ).fetchone()[0]

        assert alpha_core == 1
        assert beta_core == 0

        conn.close()


class TestFormOfExcludedFromCore:
    """Form-of entries must not appear as lemma rows and therefore not in core."""

    def test_form_of_entry_not_created(self) -> None:
        """is_form_of correctly returns True for a pure inflection entry.

        This test verifies the detector at the unit level; the integration
        with build_pack is verified by the absence of form-of rows in the pack.
        """
        from pipeline.form_of_detector import is_form_of

        # Typical German past-tense entry.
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
        is_fo, target = is_form_of(entry)
        assert is_fo is True
        assert target == 'schließen'

    def test_non_form_of_entry_created(self) -> None:
        """is_form_of returns False for a substantive entry.

        A substantive entry must pass through and be inserted as a lemma row.
        """
        from pipeline.form_of_detector import is_form_of

        entry = {
            'word': 'Schloss',
            'pos': 'noun',
            'senses': [
                {
                    'glosses': ['A castle or palace.'],
                    'form_of': [],
                }
            ],
        }
        is_fo, target = is_form_of(entry)
        assert is_fo is False
        assert target is None


class TestFreqRegressionFix:
    """Tests for the freq_rank pop regression (Phase 0C round 2 fix).

    Before the fix, _recompute_freq_ranks deleted a word from the frequency
    dict whenever it appeared in form_of_map, even if the same word string
    also had a real lemma entry of a different POS.  These tests verify that
    the lemma_words guard prevents that.
    """

    def test_banco_keeps_freq_when_also_noun(self):
        """A word that is both a form-of (verb) and a real noun keeps its rank.

        Under R1 modified: banco is in lemma_words (independent noun entry exists).
        U(bancar) = raw_count(bancar) = 100 (no unambiguous forms credit it).
        Threshold = FREQ_ROLLUP_MIN_OWN_SHARE * banco_count = 0.10 * 32,880 = 3,288.
        100 < 3,288 → bancar does NOT receive banco's frequency credit.
        Result: banco rank 1 (retains own 32,880), bancar rank 2 (retains own 100).
        """
        from pipeline.build_pack import _recompute_freq_ranks
        # 'banco' appears as a form-of 'bancar' (verb) but also as a noun.
        raw_freq = {'banco': (1103, 32880), 'bancar': (5000, 100)}
        form_of_map = {'banco': 'bancar'}   # verb entry detected as form-of
        lemma_words = {'banco'}              # noun entry survived the form-of check
        result = _recompute_freq_ranks(raw_freq, form_of_map, lemma_words)
        assert 'banco' in result, "'banco' must keep its freq_rank when it is also a noun"
        # U(bancar) = 100 < 10% of banco's 32,880 = 3,288 → no credit transfer.
        assert result['banco'] == 1, "banco keeps its full count and is ranked 1"
        assert result['bancar'] == 2, "bancar's U(100) < 10% of banco(32880), so no credit"

    def test_english_zero_affected_explained(self):
        """An English ambiguous word (adj + verb-form-of) keeps its rank.

        This documents WHY English showed 0 affected words in the Phase 0C
        diagnosis: virtually every high-frequency English word that appears as
        an inflected form (e.g. 'left' for 'leave') also has its own independent
        lemma entries ('left' the adjective, 'left' the noun).  The lemma_words
        set therefore always contains the word string and the pop is never
        triggered.
        """
        from pipeline.build_pack import _recompute_freq_ranks
        # 'left' is a form-of 'leave' (verb) but also adj/noun.
        raw_freq = {'left': (200, 50000), 'leave': (150, 60000)}
        form_of_map = {'left': 'leave'}
        lemma_words = {'left', 'leave'}  # both have independent entries
        result = _recompute_freq_ranks(raw_freq, form_of_map, lemma_words)
        assert 'left' in result, "'left' must keep freq_rank (it is also adj/noun)"

    def test_form_only_word_loses_freq(self):
        """A word that is ONLY a form-of entry (no independent lemma) is removed."""
        from pipeline.build_pack import _recompute_freq_ranks
        # 'schloss' (German verb, form of 'schließen') has no independent lemma.
        raw_freq = {'schloss': (1473, 20000), 'schliessen': (2000, 5000)}
        form_of_map = {'schloss': 'schliessen'}
        lemma_words = {'schliessen'}  # 'schloss' has no independent entry
        result = _recompute_freq_ranks(raw_freq, form_of_map, lemma_words)
        assert 'schloss' not in result, "pure form-of word must not appear in freq map"
        assert 'schliessen' in result, "target lemma must absorb the rolled-up count"


# ---------------------------------------------------------------------------
# Helpers shared by Rule A1 / A2 tests
# ---------------------------------------------------------------------------

def _entry(word: str, pos: str, senses: list[dict],
           forms: list[str] | None = None) -> tuple[dict, int]:
    """Build a minimal (entry_dict, entry_idx) tuple for valid_entries lists."""
    e: dict = {'word': word, 'pos': pos, 'senses': senses}
    if forms:
        e['forms'] = [{'form': f} for f in forms]
    return e, 0


def _sense(gloss: str, tags: list[str] | None = None) -> dict:
    """Build a minimal Wiktextract sense dict."""
    s: dict = {'glosses': [gloss]}
    if tags:
        s['tags'] = tags
    return s


# ---------------------------------------------------------------------------
# Rule A1: apostrophe-text exclusions
# ---------------------------------------------------------------------------

class TestApostropheExclusions:
    """_compute_apostrophe_exclusions (Rule A1) must exclude clitic/fragment headwords."""

    def test_apostrophe_leading_excluded(self) -> None:
        """Headwords starting with ' are excluded: 's, 't, 'm, 're, 'll, 've, 'd."""
        entries = [
            _entry("'s", 'particle', [_sense('contraction of is')]),
            _entry("'t", 'particle', [_sense('contraction of it')]),
            _entry("'m", 'particle', [_sense('contraction of am')]),
            _entry("'re", 'particle', [_sense('contraction of are')]),
            _entry("'ll", 'particle', [_sense('contraction of will')]),
            _entry("'ve", 'particle', [_sense('contraction of have')]),
            _entry("'d", 'particle', [_sense('contraction of had')]),
        ]
        result = _compute_apostrophe_exclusions(entries)
        for w in ("'s", "'t", "'m", "'re", "'ll", "'ve", "'d"):
            assert w in result, f"Expected {w!r} in apostrophe exclusions"

    def test_apostrophe_trailing_excluded(self) -> None:
        """Headwords ending with ' are excluded: l', d'."""
        entries = [
            _entry("l'", 'article', [_sense('French definite article')]),
            _entry("d'", 'prep', [_sense("French contraction of 'de'")]),
        ]
        result = _compute_apostrophe_exclusions(entries)
        assert "l'" in result
        assert "d'" in result

    def test_normal_words_not_excluded(self) -> None:
        """Normal headwords without apostrophes are not in the exclusion set."""
        entries = [
            _entry('the', 'det', [_sense('definite article')]),
            _entry('del', 'prep', [_sense('Spanish: of the')]),
            _entry('al', 'prep', [_sense('Spanish: to the')]),
            _entry('zum', 'prep', [_sense('German: to the')]),
            _entry('du', 'pron', [_sense('German/French: you')]),
        ]
        result = _compute_apostrophe_exclusions(entries)
        assert len(result) == 0, f"Unexpected exclusions: {result}"

    def test_apostrophe_exclusion_affects_core_selection(self) -> None:
        """Apostrophe-text words do not get is_core=1 even at high frequency."""
        conn = sqlite3.connect(':memory:')
        _make_pack(conn)
        concept_id = 1

        # "'s" at freq_rank=1 (highest), "the" at freq_rank=2.
        s_id = _insert_lemma(conn, "'s", 'particle', 1)
        the_id = _insert_lemma(conn, 'the', 'det', 2)
        _flush_lc(conn.cursor(), [(s_id, concept_id, 1), (the_id, concept_id, 1)])
        conn.commit()

        # Exclude apostrophe words, core_size=1 → 'the' should win.
        _mark_core_per_headword(conn, core_size=1, excluded={"'s"})

        s_core = conn.execute(
            "SELECT is_core FROM lemma WHERE id = ?", (s_id,)
        ).fetchone()[0]
        the_core = conn.execute(
            "SELECT is_core FROM lemma WHERE id = ?", (the_id,)
        ).fetchone()[0]

        assert s_core == 0, "'s must not be core (apostrophe rule)"
        assert the_core == 1, "'the' must be core (next eligible word)"
        conn.close()


# ---------------------------------------------------------------------------
# Rule A2: restricted-register exclusions
# ---------------------------------------------------------------------------

class TestRestrictedRegisterExclusions:
    """_compute_restricted_headwords (Rule A2) must exclude all-restricted headwords."""

    def test_all_obsolete_senses_excluded(self) -> None:
        """Word where every sense is tagged 'obsolete' is excluded."""
        entries = [
            _entry('wer', 'pron', [
                _sense('(obsolete) who', tags=['obsolete']),
            ]),
        ]
        result = _compute_restricted_headwords(entries)
        assert 'wer' in result

    def test_all_archaic_senses_excluded(self) -> None:
        """Word where every sense is tagged 'archaic' is excluded."""
        entries = [
            _entry('hath', 'verb', [
                _sense('(archaic) third person singular of have', tags=['archaic']),
            ]),
        ]
        result = _compute_restricted_headwords(entries)
        assert 'hath' in result

    def test_mixed_restricted_and_unrestricted_keeps_word(self) -> None:
        """Word with at least one unrestricted sense is NOT excluded."""
        entries = [
            _entry('cool', 'adj', [
                _sense('(informal) fashionable', tags=['informal']),
                _sense('Having a low temperature.'),  # no restricted tag
            ]),
        ]
        result = _compute_restricted_headwords(entries)
        assert 'cool' not in result

    def test_colloquial_alone_does_not_restrict(self) -> None:
        """Senses tagged only 'colloquial' or 'informal' do NOT restrict core.

        Rule A2 intentionally excludes colloquial and informal from the
        restricted set so words like 'cool', 'gonna', 'yeah' stay eligible.
        """
        entries = [
            _entry('gonna', 'verb', [
                _sense('(colloquial) going to', tags=['colloquial']),
            ]),
        ]
        result = _compute_restricted_headwords(entries)
        assert 'gonna' not in result, "'gonna' must stay core-eligible (colloquial is not restricted)"

    def test_internet_headword_not_restricted(self) -> None:
        """'internet' as a noun is not restricted even though its gloss mentions the internet.

        Rule A2 uses structured sense tags only, NOT gloss text.  The word
        'internet' has no restricted register tag in its senses; it describes
        the internet, it is not internet slang.
        """
        entries = [
            _entry('internet', 'noun', [
                _sense(
                    'The global system of interconnected computer networks.'
                    # No 'internet' in sense tags
                ),
            ]),
        ]
        result = _compute_restricted_headwords(entries)
        assert 'internet' not in result, (
            "'internet' must not be restricted — gloss text must not be scanned"
        )

    def test_del_al_zum_du_not_restricted(self) -> None:
        """Common function words del, al, zum, du are not restricted."""
        entries = [
            _entry('del', 'prep', [_sense('Spanish contraction of de + el')]),
            _entry('al', 'prep', [_sense('Spanish contraction of a + el')]),
            _entry('zum', 'prep', [_sense('German contraction of zu + dem')]),
            _entry('du', 'pron', [_sense('German second-person singular pronoun')]),
        ]
        result = _compute_restricted_headwords(entries)
        assert len(result) == 0, f"Unexpected restrictions: {result}"

    def test_internet_slang_tag_does_restrict(self) -> None:
        """A sense explicitly tagged 'internet' (slang tag) does count as restricted."""
        entries = [
            _entry('lol', 'intj', [
                _sense('(internet) laughing out loud', tags=['internet']),
            ]),
        ]
        result = _compute_restricted_headwords(entries)
        assert 'lol' in result


# ---------------------------------------------------------------------------
# _load_core_exclusions
# ---------------------------------------------------------------------------

class TestLoadCoreExclusions:
    """_load_core_exclusions reads curation/core_exclusions.txt correctly."""

    def test_loads_matching_lang(self) -> None:
        """Only lines whose lang column matches lang_code are returned."""
        with tempfile.TemporaryDirectory() as tmp:
            p = pathlib.Path(tmp) / 'core_exclusions.txt'
            p.write_text(
                "got\ten\tManglish entry\n"
                "did\ten\tablr inherits freq\n"
                "worden\tde\tpast participle\n",
                encoding='utf-8',
            )
            result = _load_core_exclusions(pathlib.Path(tmp), 'en')
        assert result == {'got', 'did'}

    def test_ignores_comments_and_blank_lines(self) -> None:
        """Lines starting with '#' and blank lines are silently ignored."""
        with tempfile.TemporaryDirectory() as tmp:
            p = pathlib.Path(tmp) / 'core_exclusions.txt'
            p.write_text(
                "# This is a comment\n"
                "\n"
                "won\ten\thomograph\n",
                encoding='utf-8',
            )
            result = _load_core_exclusions(pathlib.Path(tmp), 'en')
        assert result == {'won'}

    def test_missing_file_returns_empty_set(self) -> None:
        """When the file does not exist an empty set is returned (not an error)."""
        with tempfile.TemporaryDirectory() as tmp:
            result = _load_core_exclusions(pathlib.Path(tmp), 'en')
        assert result == set()
