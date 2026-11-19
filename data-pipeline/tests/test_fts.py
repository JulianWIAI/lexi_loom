"""Integration tests for FTS search behaviour on built pack databases.

These tests verify that the _NONDECOMPOSABLE_TABLE substitution in
text_unaccented() flows correctly through to the lemma.text_unaccented column
and therefore makes ß/ss, œ/oe, ø/o etc. FTS-transparent to the user.

Each test requires the corresponding pack to exist in data-pipeline/out/.
They are automatically skipped when the file is absent so they never block
the test suite during development.

Architecture position: integration tests; require pre-built out/*.db files.
"""

from __future__ import annotations

import sqlite3
from pathlib import Path

import pytest


# Root of the data-pipeline project (this file is in tests/, one level up).
_OUT_DIR = Path(__file__).resolve().parent.parent / "out"

_PACK_DE = _OUT_DIR / "pack_de.db"
_PACK_FR = _OUT_DIR / "pack_fr.db"


def _fts_texts(pack: Path, query: str) -> list[str]:
    """Return display-form text values matched by an FTS MATCH query.

    Args:
        pack:  Path to the pack SQLite file.
        query: FTS5 MATCH expression, e.g. 'strasse' or 'strasse*'.

    Returns:
        List of lemma.text values ordered by freq_rank (NULL last).
    """
    con = sqlite3.connect(str(pack))
    rows = con.execute(
        """SELECT l.text
           FROM lemma_fts fts
           JOIN lemma l ON l.id = fts.rowid
           WHERE lemma_fts MATCH ?
           ORDER BY l.freq_rank NULLS LAST""",
        (query,),
    ).fetchall()
    con.close()
    return [r[0] for r in rows]


# ---------------------------------------------------------------------------
# German pack — ß / ss transparency
# ---------------------------------------------------------------------------

@pytest.mark.skipif(not _PACK_DE.exists(), reason="pack_de.db not built")
class TestPackDeFts:
    """FTS must find ß-words via their ss spelling and vice versa."""

    def test_exact_strasse_finds_headword(self) -> None:
        """FTS exact query 'strasse' (no wildcard) finds the headword 'Straße'.

        'Straße'.text_unaccented == 'strasse' after the P1 ß→ss fix, so the FTS
        index contains 'strasse' and an exact-token query must match it.
        """
        results = _fts_texts(_PACK_DE, "strasse")
        display_forms = [t.lower() for t in results]
        assert "straße" in display_forms, (
            f"FTS 'strasse' should find 'Straße'; got: {results[:10]}"
        )

    def test_prefix_strasse_finds_headword_first(self) -> None:
        """FTS prefix 'strasse*' returns the core headword 'Straße' near the top."""
        results = _fts_texts(_PACK_DE, "strasse*")
        assert results, "prefix query strasse* returned no results"
        # The plain headword should come before long compounds (sorted by freq_rank).
        assert "Straße" in results[:5], (
            f"'Straße' not in first 5 prefix results: {results[:5]}"
        )

    def test_unaccented_column_value(self) -> None:
        """lemma.text_unaccented for 'Straße' must be 'strasse', not 'straße'."""
        con = sqlite3.connect(str(_PACK_DE))
        rows = con.execute(
            "SELECT text_unaccented FROM lemma WHERE text = 'Straße'"
        ).fetchall()
        con.close()
        assert rows, "No lemma row for 'Straße' in pack_de.db"
        for (val,) in rows:
            assert val == "strasse", (
                f"text_unaccented('Straße') expected 'strasse', got {val!r}"
            )


# ---------------------------------------------------------------------------
# French pack — œ / oe transparency  (skipped until pack_fr is built)
# ---------------------------------------------------------------------------

@pytest.mark.skipif(not _PACK_FR.exists(), reason="pack_fr.db not built")
class TestPackFrFts:
    """FTS must find œ-words via their oe spelling.

    These tests document the expected behaviour for French once pack_fr exists.
    The underlying normalizer fix is already in place (cœur → coeur in
    text_unaccented); the tests verify it flows through to the FTS index.
    """

    def test_exact_coeur_finds_headword(self) -> None:
        """FTS exact query 'coeur' finds the headword 'cœur'.

        'cœur'.text_unaccented == 'coeur' after the _NONDECOMPOSABLE_TABLE fix,
        so an exact-token query for 'coeur' must match it.
        """
        results = _fts_texts(_PACK_FR, "coeur")
        display_forms = [t.lower() for t in results]
        assert "cœur" in display_forms, (
            f"FTS 'coeur' should find 'cœur'; got: {results[:10]}"
        )

    def test_unaccented_column_value(self) -> None:
        """lemma.text_unaccented for 'cœur' must be 'coeur'."""
        con = sqlite3.connect(str(_PACK_FR))
        rows = con.execute(
            "SELECT text_unaccented FROM lemma WHERE text = 'cœur'"
        ).fetchall()
        con.close()
        assert rows, "No lemma row for 'cœur' in pack_fr.db"
        for (val,) in rows:
            assert val == "coeur", (
                f"text_unaccented('cœur') expected 'coeur', got {val!r}"
            )
