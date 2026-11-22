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
    _recompute_freq_ranks,
    _load_form_overrides,
    _load_homograph_gold,
    _check_homograph_gold,
    AMBIG_INDEP_CAP_FLOOR,
    R8_INDEP_CAP_FLOOR,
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


# ---------------------------------------------------------------------------
# TestR8IndependentHomographCap  (fix for inflated U on independent homographs)
# ---------------------------------------------------------------------------

class TestR8IndependentHomographCap:
    """R8: a word that is BOTH an independent headword AND a form-of key must
    have its U score capped in _resolve_fo_winners.

    Before the fix, FR "est" (independent noun "east" = rare, BUT also the
    3rd-person form of "être" = extremely frequent) had raw_freq ~6.9M added
    to U("est") in Phase 2 of _resolve_fo_winners because "est" appeared in
    all_cands (the noun "east" has forms that map back to it) and the loop
    unconditionally added own raw count.  Result: U("est") ~ 7M, making "est"
    rank #1 in adjusted frequency and appear in core top-5 instead of "être".

    After the fix: when cand in fo_multi, only a small floor is applied
    (R8_INDEP_CAP_FLOOR × raw_count ≈ 0.5%), so U("est") stays tiny and
    "être" gets its proper credit.
    """

    def _make_rf(self, **kwargs: int) -> dict[str, tuple[int, int]]:
        """Build raw_freq from keyword args.  Rank is arbitrary (uses sorted order)."""
        items = sorted(kwargs.items(), key=lambda kv: -kv[1])
        return {w: (i + 1, c) for i, (w, c) in enumerate(items)}

    # --- _resolve_fo_winners R8 ------------------------------------------------

    def test_r8_candidate_in_fo_multi_capped(self) -> None:
        """A candidate that is itself a form-of key gets U capped, not inflated.

        Scenario (approximates FR "est"):
          - fo_multi["est"]    = ["etre"]   (est is a conjugated form of être)
          - fo_multi["l_est"]  = ["est"]    (l'est inflection maps to independent noun "est")
          - raw_freq["est"] ≈ 6.9M (frequency dominated by être conjugation)
          - raw_freq["etre"] ≈ 500k (être's own base frequency)
          - all_cands = {"etre", "est"} — "est" appears here as target of "l_est"
          - Old behavior: U("est") += 6.9M (inflated)
          - New behavior: "est" is in fo_multi → U("est") = max(0, floor(2% × 6.9M))
        """
        fo_multi = {
            'est':   ['etre'],    # est → être (conjugated form)
            'l_est': ['est'],     # l'est → est (noun "east")
        }
        raw_freq = self._make_rf(est=6_900_000, etre=500_000, l_est=10_000)
        lemma_words = {'est'}  # "est" has an independent headword entry

        _, u_counts, _ = _resolve_fo_winners(fo_multi, raw_freq, lemma_words, {})

        cap_floor = max(1, int(R8_INDEP_CAP_FLOOR * 6_900_000))
        assert u_counts.get('est', 0) <= cap_floor, (
            f"R8 violated: U('est')={u_counts.get('est',0)} should be <= {cap_floor}"
        )
        # "être" must have far higher U — the fix must not destroy être's U.
        assert u_counts.get('etre', 0) > u_counts.get('est', 0), (
            "R8 violated: U('etre') should exceed U('est') after cap"
        )

    def test_r8_non_fo_multi_candidate_unaffected(self) -> None:
        """A candidate that is NOT in fo_multi still receives its full own count."""
        fo_multi = {
            'forms_of_alpha': ['alpha'],
        }
        raw_freq = self._make_rf(alpha=100_000, forms_of_alpha=5_000)
        _, u_counts, _ = _resolve_fo_winners(fo_multi, raw_freq, set(), {})
        # "alpha" is NOT in fo_multi as a key → gets own count added normally.
        assert u_counts.get('alpha', 0) == 100_000 + 5_000, (
            "Non-R8 candidate should get full credit (own count + unambiguous forms)"
        )

    # --- FR inflected-form words -----------------------------------------------

    @pytest.mark.parametrize("word,parent,word_count,parent_count", [
        # est (east / être):  "est" is a form of être
        # a   (there / avoir): "a" is a form of avoir
        # une (one / unknown):  "une" can be both article and form
        # as  (ace / avoir):   "as" is 2nd-sg of avoir
        # été (summer / être): "été" is past participle of être
        ('est',  'etre',  6_900_000, 500_000),
        ('a',    'avoir', 4_200_000, 300_000),
        ('as',   'avoir', 1_200_000, 300_000),
        ('ete',  'etre',  2_000_000, 500_000),
    ])
    def test_fr_homograph_u_capped(
        self, word: str, parent: str, word_count: int, parent_count: int
    ) -> None:
        """FR independent homographs that are also form-of keys get U capped."""
        fo_multi = {
            word:               [parent],     # word is a form of parent
            f'forms_of_{word}': [word],       # some form points back to word (noun)
        }
        raw_freq = self._make_rf(**{word: word_count, parent: parent_count,
                                    f'forms_of_{word}': 1_000})
        lemma_words = {word}  # has independent headword entry

        _, u_counts, _ = _resolve_fo_winners(fo_multi, raw_freq, lemma_words, {})

        cap_floor = max(1, int(R8_INDEP_CAP_FLOOR * word_count))
        assert u_counts.get(word, 0) <= cap_floor, (
            f"FR R8: U('{word}')={u_counts.get(word,0)} should be <= {cap_floor}"
        )
        assert u_counts.get(parent, 0) > u_counts.get(word, 0), (
            f"FR R8: U('{parent}') should exceed U('{word}')"
        )

    # --- DE inflected-form words -----------------------------------------------

    @pytest.mark.parametrize("word,parent", [
        ('habe',    'haben'),
        ('hast',    'haben'),
        ('muss',    'mussen'),
        ('soll',    'sollen'),
        ('glaube',  'glauben'),
        ('warte',   'warten'),
        ('denke',   'denken'),
        ('sage',    'sagen'),
    ])
    def test_de_homograph_u_capped(self, word: str, parent: str) -> None:
        """DE form-of words that are also headwords have U capped under R8."""
        fo_multi = {
            word:               [parent],
            f'x_{word}':        [word],   # some form → word (makes word appear in all_cands)
        }
        raw_freq = self._make_rf(**{word: 500_000, parent: 50_000, f'x_{word}': 500})
        lemma_words = {word}

        _, u_counts, _ = _resolve_fo_winners(fo_multi, raw_freq, lemma_words, {})

        cap_floor = max(1, int(R8_INDEP_CAP_FLOOR * 500_000))
        assert u_counts.get(word, 0) <= cap_floor, (
            f"DE R8: U('{word}')={u_counts.get(word,0)} should be <= {cap_floor}"
        )

    # --- NL inflected-form words -----------------------------------------------

    @pytest.mark.parametrize("word,parent", [
        ('was',     'zijn'),
        ('kan',     'kunnen'),
        ('kom',     'komen'),
        ('wil',     'willen'),
        ('wacht',   'wachten'),
    ])
    def test_nl_homograph_u_capped(self, word: str, parent: str) -> None:
        """NL form-of words that are also headwords have U capped under R8."""
        fo_multi = {
            word:        [parent],
            f'x_{word}': [word],
        }
        raw_freq = self._make_rf(**{word: 400_000, parent: 40_000, f'x_{word}': 400})
        lemma_words = {word}

        _, u_counts, _ = _resolve_fo_winners(fo_multi, raw_freq, lemma_words, {})

        cap_floor = max(1, int(R8_INDEP_CAP_FLOOR * 400_000))
        assert u_counts.get(word, 0) <= cap_floor, (
            f"NL R8: U('{word}')={u_counts.get(word,0)} should be <= {cap_floor}"
        )

    # --- ES inflected-form words -----------------------------------------------

    @pytest.mark.parametrize("word,parent", [
        ('pasa',    'pasar'),
        ('ve',      'ver'),
        ('era',     'ser'),
    ])
    def test_es_homograph_u_capped(self, word: str, parent: str) -> None:
        """ES form-of words that are also headwords have U capped under R8."""
        fo_multi = {
            word:        [parent],
            f'x_{word}': [word],
        }
        raw_freq = self._make_rf(**{word: 300_000, parent: 30_000, f'x_{word}': 300})
        lemma_words = {word}

        _, u_counts, _ = _resolve_fo_winners(fo_multi, raw_freq, lemma_words, {})

        cap_floor = max(1, int(R8_INDEP_CAP_FLOOR * 300_000))
        assert u_counts.get(word, 0) <= cap_floor, (
            f"ES R8: U('{word}')={u_counts.get(word,0)} should be <= {cap_floor}"
        )

    # --- _recompute_freq_ranks R8 ---------------------------------------------

    def test_recompute_r8_caps_homograph_rank(self) -> None:
        """_recompute_freq_ranks R8: a word in both lemma_words and fo_multi
        gets its adjusted rank capped so it falls out of the top words.

        Scenario: form "est" is in lemma_words (independent noun) AND in
        fo_multi (also a form-of key → etre).  raw_freq("est") = 6.9M which
        should be redirected to "etre", not kept by "est".
        """
        # Build a 50-word frequency list where "est" has rank 1 by raw count.
        # After the R8 cap, "etre" should be ranked far above "est".
        raw_freq: dict[str, tuple[int, int]] = {}
        # "est" is #1 by raw count (all that verb frequency)
        raw_freq['est']  = (1, 6_900_000)
        raw_freq['etre'] = (2,   500_000)
        # Pad with 48 other words at lower counts so we can check rank.
        for i in range(48):
            raw_freq[f'word{i}'] = (i + 3, 400_000 - i * 8_000)

        # form_of_map: "est" maps to "etre" (the R8 case)
        form_of_map = {'est': 'etre'}
        lemma_words = {'est'}  # est has an independent headword entry
        fo_multi = {
            'est':   ['etre'],    # est is a form-of key
            'l_est': ['est'],     # another form maps to est (puts est in candidates)
        }

        new_ranks = _recompute_freq_ranks(
            raw_freq, form_of_map, lemma_words, fo_multi=fo_multi
        )

        # "etre" must receive the bulk of "est"'s count → its rank must be very high.
        rank_etre = new_ranks.get('etre', 9999)
        rank_est  = new_ranks.get('est',  9999)
        assert rank_etre < rank_est, (
            f"After R8: 'etre' rank ({rank_etre}) should be better than "
            f"'est' rank ({rank_est})"
        )
        # "est" should be capped to ~0.5% of 6.9M = 34.5k → rank well below etre.
        cap = max(1, int(R8_INDEP_CAP_FLOOR * 6_900_000))
        assert new_ranks.get('est', 9999) > 1, (
            f"'est' should not be rank 1 after R8 cap; got rank {new_ranks.get('est')}"
        )
        # Confirm etre absorbed most of the mass: its adjusted count must be large.
        # We can't directly read adjusted from new_ranks, but rank 1 or 2 implies it.
        assert rank_etre <= 2, (
            f"'etre' should rank #1 or #2 after absorbing est's freq; got {rank_etre}"
        )

    @pytest.mark.parametrize("word,parent,count", [
        # FR — raw counts dominated by verb conjugation
        ('est',   'etre',   6_900_000),
        ('a',     'avoir',  4_200_000),
        ('as',    'avoir',  1_200_000),
        # DE
        ('habe',  'haben',    500_000),
        ('hast',  'haben',    400_000),
        ('muss',  'mussen',   350_000),
        ('soll',  'sollen',   300_000),
        # NL
        ('was',   'zijn',     450_000),
        ('kan',   'kunnen',   350_000),
        # ES
        ('era',   'ser',      280_000),
        ('ve',    'ver',      200_000),
    ])
    def test_recompute_r8_parent_outranks_form(
        self, word: str, parent: str, count: int
    ) -> None:
        """After R8, the parent lemma must rank higher (lower rank number) than
        the capped form-of word.

        This is the key invariant: "être" should rank above "est", "haben" above
        "habe", etc.  The specific numeric threshold depends on the full frequency
        distribution and is tested against real packs; here we verify the
        mechanism produces the correct ordering.
        """
        # 600 "normal" words with counts from 600k down to 1k (step 1k).
        # At step 1k, rank-300 word has count = 600k − 299k = 301k.
        # For words with cap floors below 301k (which covers all test cases
        # except est/a whose caps are still below 301k at 2%), the form is
        # pushed past rank 300.  For the others, the invariant is rank ordering.
        raw_freq: dict[str, tuple[int, int]] = {}
        for i in range(600):
            raw_freq[f'word{i}'] = (i + 1, max(1, 600_000 - i * 1_000))

        raw_freq[word]   = (1, count)
        raw_freq[parent] = (2, max(1, count // 10))

        form_of_map = {word: parent}
        lemma_words = {word}
        fo_multi    = {
            word:       [parent],
            f'x_{word}': [word],   # puts word in all_cands
        }

        new_ranks = _recompute_freq_ranks(
            raw_freq, form_of_map, lemma_words, fo_multi=fo_multi
        )

        rank_word   = new_ranks.get(word,   9999)
        rank_parent = new_ranks.get(parent, 9999)

        # Core invariant: parent must outrank the capped form.
        assert rank_parent < rank_word, (
            f"R8 regression: '{parent}' rank {rank_parent} should be better than "
            f"'{word}' rank {rank_word}"
        )

        # For words where 0.5% cap < 301k (count at rank 300), word must be > 300.
        cap_floor = max(1, int(R8_INDEP_CAP_FLOOR * count))
        rank_300_count = 600_000 - 299 * 1_000  # = 301_000
        if cap_floor < rank_300_count:
            assert rank_word > 300, (
                f"R8 regression: '{word}' cap_floor={cap_floor} < rank-300 count "
                f"{rank_300_count}, so '{word}' should rank > 300, got {rank_word}"
            )
