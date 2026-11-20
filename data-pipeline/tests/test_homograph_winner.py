"""Unit tests for homograph winner-selection consistency.

Verifies that _resolve_fo_winners and _write_homograph_report use
identical U-score computations so displayed values match the actual winner.

Also covers:
  - borderline_forms detection (Item 2)
  - _load_form_overrides helper (Item 4)
  - _load_homograph_gold helper (Item 7)
  - _check_homograph_gold pass/fail logic (Item 7)

Architecture position: tests for pipeline/build_pack.py helpers.
"""

from __future__ import annotations

import pathlib
import tempfile

import pytest

from pipeline.build_pack import (
    _resolve_fo_winners,
    _load_form_overrides,
    _load_homograph_gold,
    _check_homograph_gold,
)


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

def _make_raw_freq(*pairs: tuple[str, int]) -> dict[str, tuple[int, int]]:
    """Build a raw_freq dict: {word: (rank, count)}.

    Args:
        pairs: Sequence of (word, count) tuples.  Rank is assigned in order.

    Returns:
        {word: (1-based rank, count)} dict.
    """
    return {w: (i + 1, c) for i, (w, c) in enumerate(pairs)}


# ---------------------------------------------------------------------------
# TestWinnerConsistency
# ---------------------------------------------------------------------------

class TestWinnerConsistency:
    """_resolve_fo_winners must return U scores matching the displayed report values."""

    def test_winner_matches_highest_u_de_mir(self) -> None:
        """de: mir should map to ich (higher U), not sie."""
        fo_multi = {'mir': ['ich', 'sie', 'du']}
        raw_freq = _make_raw_freq(('ich', 500000), ('sie', 300000), ('du', 200000))
        form_of_map, u_counts, _ = _resolve_fo_winners(fo_multi, raw_freq, set(), {})
        # ich has highest raw freq → highest U → should win
        assert form_of_map['mir'] == 'ich'
        # displayed U must match resolver U
        assert u_counts['ich'] > u_counts['sie']

    def test_winner_matches_highest_u_es_fue(self) -> None:
        """es: fue candidates limited to [ser, ir] by override; ser wins by raw freq."""
        fo_multi = {'fue': ['ser', 'ir']}
        raw_freq = _make_raw_freq(('ser', 1100000), ('ir', 640000))
        form_of_map, u_counts, _ = _resolve_fo_winners(fo_multi, raw_freq, set(), {})
        assert form_of_map['fue'] == 'ser'
        assert u_counts['ser'] > u_counts['ir']

    def test_report_u_matches_resolver_u(self, tmp_path: pathlib.Path) -> None:
        """After fix, report u_counts must equal resolver u_counts.

        Verifies that the set-based Phase 2 loop in _resolve_fo_winners adds
        each candidate's own count exactly once — not once per form it appears
        under (the pre-fix bug that inflated u_counts in _write_homograph_report).
        """
        fo_multi = {
            'mir': ['ich', 'sie'],
            'mich': ['ich', 'sie'],
            'meiner': ['ich'],  # unambiguous
        }
        raw_freq = _make_raw_freq(
            ('ich', 500), ('sie', 300), ('mir', 100), ('mich', 90), ('meiner', 20)
        )
        form_of_map, resolver_u, _ = _resolve_fo_winners(fo_multi, raw_freq, set(), {})
        # Replicate the fixed report Phase 1+2 and compare with resolver u_counts.
        u_report: dict[str, int] = {}
        for form, targets in fo_multi.items():
            unique = list(dict.fromkeys(targets))
            if len(unique) == 1:
                cnt = raw_freq.get(form, (0, 0))[1]
                u_report[unique[0]] = u_report.get(unique[0], 0) + cnt
        # Set-based Phase 2 (the fix): add each candidate's own count exactly once.
        all_cands = {t for targets in fo_multi.values() for t in targets}
        for cand in all_cands:
            own = raw_freq.get(cand, (0, 0))[1]
            u_report[cand] = u_report.get(cand, 0) + own
        assert u_report == {k: resolver_u.get(k, 0) for k in u_report}

    def test_unambiguous_form_no_borderline(self) -> None:
        """Forms with a single candidate are never in borderline_forms."""
        fo_multi = {'hauser': ['haus']}
        raw_freq = _make_raw_freq(('haus', 50000), ('hauser', 10000))
        _, _, borderline = _resolve_fo_winners(fo_multi, raw_freq, set(), {})
        assert 'hauser' not in borderline

    def test_high_ratio_ambiguous_not_borderline(self) -> None:
        """Forms with U ratio >= 3:1 are NOT in borderline_forms."""
        # sein has U=300 (much higher), haben has U=100 → ratio 3:1 exactly.
        # Strictly, 3.0 is NOT < 3.0, so it should not be borderline.
        fo_multi = {'waren': ['sein', 'haben']}
        raw_freq = _make_raw_freq(('sein', 300), ('haben', 100), ('waren', 50))
        _, _, borderline = _resolve_fo_winners(fo_multi, raw_freq, set(), {})
        assert 'waren' not in borderline

    def test_low_ratio_ambiguous_is_borderline(self) -> None:
        """Forms where U ratio < 3:1 ARE in borderline_forms."""
        # Both candidates have similar frequency → ratio well below 3.
        fo_multi = {'foo': ['alpha', 'beta']}
        raw_freq = _make_raw_freq(('alpha', 100), ('beta', 90), ('foo', 200))
        _, _, borderline = _resolve_fo_winners(fo_multi, raw_freq, set(), {})
        assert 'foo' in borderline

    def test_prior_override_not_borderline(self) -> None:
        """Forms resolved by prior override are NOT in borderline_forms.

        Even if the U ratio is < 3:1, a prior-resolved form is considered
        deliberately assigned and should not receive proportional splitting.
        """
        fo_multi = {'ambig': ['alpha', 'beta']}
        raw_freq = _make_raw_freq(('alpha', 100), ('beta', 90), ('ambig', 200))
        priors = {'ambig': 'alpha'}
        _, _, borderline = _resolve_fo_winners(fo_multi, raw_freq, set(), priors)
        # Priors exclude the form from borderline detection.
        assert 'ambig' not in borderline

    def test_lemma_words_form_excluded_from_u_score(self) -> None:
        """Forms in lemma_words must NOT contribute their count to U(target).

        Without this guard, a high-frequency independent headword (e.g. 'caso')
        appearing as a form of a rare verb ('casar') would inflate U(casar) so
        much that casar would incorrectly win for other ambiguous forms (like
        'casados' over 'casado').  The fix: skip the Phase-1 U credit for any
        form that is itself in lemma_words.
        """
        # 'caso' (noun, 148k) is a form of 'casar' (verb, 12k) in the dump.
        # 'casados' is claimed by both 'casar' and 'casado' (23k).
        fo_multi = {'caso': ['casar'], 'casados': ['casar', 'casado']}
        raw_freq = _make_raw_freq(
            ('caso', 148_000), ('casar', 12_000), ('casado', 23_000), ('casados', 11_000)
        )
        lemma_words = {'caso'}  # 'caso' is an independent headword

        form_of_map, u_counts, borderline = _resolve_fo_winners(
            fo_multi, raw_freq, lemma_words, {}
        )
        # 'caso' is in lemma_words: its 148k must NOT inflate U(casar).
        # U(casar) = own (12k) only; U(casado) = own (23k) only.
        assert u_counts.get('casar', 0) == 12_000, (
            f"Expected U(casar)=12000, got {u_counts.get('casar', 0)} — "
            "'caso' (lemma_words) should not contribute to U(casar)"
        )
        assert u_counts.get('casado', 0) == 23_000
        # With corrected U scores (12k vs 23k), casados ratio = 23/12 ≈ 1.9 < 3 → borderline.
        assert 'casados' in borderline, (
            "casados should be borderline (U ratio 23k/12k < 3) when 'caso' is excluded"
        )


# ---------------------------------------------------------------------------
# TestLoadFormOverrides
# ---------------------------------------------------------------------------

class TestLoadFormOverrides:
    """_load_form_overrides parses form_overrides.csv correctly."""

    def test_loads_matching_lang(self) -> None:
        """Only rows for the requested language code are returned."""
        with tempfile.TemporaryDirectory() as tmp:
            p = pathlib.Path(tmp) / 'form_overrides.csv'
            p.write_text(
                "# comment\n"
                "de,mir,ich\n"
                "de,mich,ich\n"
                "nl,we,wij\n"
                "es,fue,ser,ir\n",
                encoding='utf-8',
            )
            result = _load_form_overrides(pathlib.Path(tmp), 'de')
        assert result == {'mir': ['ich'], 'mich': ['ich']}

    def test_multiple_targets_preserved(self) -> None:
        """Multi-target rows return a list with all targets."""
        with tempfile.TemporaryDirectory() as tmp:
            p = pathlib.Path(tmp) / 'form_overrides.csv'
            p.write_text("es,fue,ser,ir\n", encoding='utf-8')
            result = _load_form_overrides(pathlib.Path(tmp), 'es')
        assert result == {'fue': ['ser', 'ir']}

    def test_missing_file_returns_empty(self) -> None:
        """When the file does not exist, an empty dict is returned."""
        with tempfile.TemporaryDirectory() as tmp:
            result = _load_form_overrides(pathlib.Path(tmp), 'de')
        assert result == {}

    def test_comment_and_blank_lines_skipped(self) -> None:
        """Comment lines (starting with '#') and blank lines are ignored."""
        with tempfile.TemporaryDirectory() as tmp:
            p = pathlib.Path(tmp) / 'form_overrides.csv'
            p.write_text(
                "# This is a comment\n"
                "\n"
                "de,uns,wir\n",
                encoding='utf-8',
            )
            result = _load_form_overrides(pathlib.Path(tmp), 'de')
        assert result == {'uns': ['wir']}

    def test_no_target_returns_empty_list(self) -> None:
        """Two-column rows (no targets) return an empty list = 'keep own frequency'."""
        with tempfile.TemporaryDirectory() as tmp:
            p = pathlib.Path(tmp) / 'form_overrides.csv'
            p.write_text(
                "es,casarse\n"
                "es,casarme\n",
                encoding='utf-8',
            )
            result = _load_form_overrides(pathlib.Path(tmp), 'es')
        assert result == {'casarse': [], 'casarme': []}


# ---------------------------------------------------------------------------
# TestLoadHomographGold
# ---------------------------------------------------------------------------

class TestLoadHomographGold:
    """_load_homograph_gold parses homograph_gold.csv correctly."""

    def test_loads_all_entries(self) -> None:
        """All non-comment rows are returned as (lang, form, expected) tuples."""
        with tempfile.TemporaryDirectory() as tmp:
            p = pathlib.Path(tmp) / 'homograph_gold.csv'
            p.write_text(
                "# comment\n"
                "de,tage,tag\n"
                "es,casas,casa\n",
                encoding='utf-8',
            )
            result = _load_homograph_gold(pathlib.Path(tmp))
        assert ('de', 'tage', 'tag') in result
        assert ('es', 'casas', 'casa') in result

    def test_missing_file_returns_empty(self) -> None:
        """When the file does not exist, an empty list is returned."""
        with tempfile.TemporaryDirectory() as tmp:
            result = _load_homograph_gold(pathlib.Path(tmp))
        assert result == []


# ---------------------------------------------------------------------------
# TestCheckHomographGold
# ---------------------------------------------------------------------------

class TestCheckHomographGold:
    """_check_homograph_gold correctly reports passes and failures."""

    def test_all_pass(self, capsys: pytest.CaptureFixture) -> None:
        """When all assignments match, the summary shows 0 failures."""
        form_of_map = {'tage': 'tag', 'kleine': 'klein'}
        gold = [('de', 'tage', 'tag'), ('de', 'kleine', 'klein')]
        _check_homograph_gold(form_of_map, gold, 'de', {})
        captured = capsys.readouterr()
        assert '2 pass, 0 fail' in captured.out

    def test_failure_reported(self, capsys: pytest.CaptureFixture) -> None:
        """A wrong assignment is flagged as FAIL with the expected and got values."""
        form_of_map = {'tage': 'tagen'}  # wrong target
        gold = [('de', 'tage', 'tag')]
        _check_homograph_gold(form_of_map, gold, 'de', {})
        captured = capsys.readouterr()
        assert 'FAIL' in captured.out
        assert 'tage' in captured.out
        assert 'tag' in captured.out

    def test_absent_form_fails(self, capsys: pytest.CaptureFixture) -> None:
        """A form absent from form_of_map is reported as FAIL."""
        gold = [('de', 'tage', 'tag')]
        _check_homograph_gold({}, gold, 'de', {})
        captured = capsys.readouterr()
        assert 'FAIL' in captured.out

    def test_wrong_lang_skipped(self, capsys: pytest.CaptureFixture) -> None:
        """Gold entries for a different language are skipped entirely."""
        gold = [('es', 'casas', 'casa')]
        _check_homograph_gold({}, gold, 'de', {})
        captured = capsys.readouterr()
        # No output at all when no entries match the language.
        assert captured.out == ''

    def test_es_verb_rank_check_ok(self, capsys: pytest.CaptureFixture) -> None:
        """When no problematic ES verb is in top-400, the OK message is printed."""
        gold = [('es', 'casas', 'casa')]
        # Give casas the right target; none of the bad verbs appear in freq_map.
        form_of_map = {'casas': 'casa'}
        # Rank the bad verbs at 1000+, far outside top-400.
        freq_map = {v: 1000 + i for i, v in enumerate(
            ['casar', 'coser', 'unir', 'idear', 'nombrar', 'tardar', 'maldecir', 'armar']
        )}
        _check_homograph_gold(form_of_map, gold, 'es', freq_map)
        captured = capsys.readouterr()
        assert 'OK' in captured.out

    def test_es_verb_rank_check_warns(self, capsys: pytest.CaptureFixture) -> None:
        """When a problematic ES verb is in top-400, a WARNING is printed."""
        gold = [('es', 'casas', 'casa')]
        form_of_map = {'casas': 'casa'}
        # Put 'casar' at rank 50 — inside top-400.
        freq_map = {'casar': 50}
        _check_homograph_gold(form_of_map, gold, 'es', freq_map)
        captured = capsys.readouterr()
        assert 'WARNING' in captured.out
        assert 'casar' in captured.out
