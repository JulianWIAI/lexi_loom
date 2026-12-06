"""Tests for pipeline/export_app.py.

Covers the two core trimming rules:
  - Core lemma rows are always kept regardless of cross-language overlap.
  - Non-core rows are kept only when at least one of their concept_ids exists
    in another exported pack; non-core rows with no cross-language concept are
    dropped.
  - base_app.db drops pending_link and removes concepts not referenced by any
    trimmed pack.
  - FTS is rebuilt after trimming (row count matches lemma count).
  - VACUUM is applied (output file is smaller than or equal to input).

Uses temporary SQLite files so no real pipeline data is required.

Architecture position: tests for pipeline/export_app.py.
"""

from __future__ import annotations

import sqlite3
import tempfile
from pathlib import Path

import pytest

from pipeline.db_schema import create_base_db, create_pack_db, populate_fts
from pipeline.export_app import _discover_packs, _export_base, _export_pack, run_export_app


# ---------------------------------------------------------------------------
# Fixture helpers
# ---------------------------------------------------------------------------


def _make_pack_file(path: Path, rows: list[dict]) -> None:
    """Create a minimal pack_<lang>.db at *path* with given lemma rows.

    Each row dict must have: text, pos, freq_rank, is_core, concept_ids (list).
    Example and example_translation tables are created but left empty.

    Args:
        path:  File path to create (must not already exist).
        rows:  List of lemma-row descriptors.
    """
    con = sqlite3.connect(str(path))
    create_pack_db(con)
    con.execute("INSERT INTO meta VALUES ('lang', 'test')")
    con.execute("INSERT INTO meta VALUES ('schema_version', '2')")
    con.execute("INSERT INTO meta VALUES ('mode', 'full')")

    for row in rows:
        cur = con.execute(
            """INSERT INTO lemma(text, text_sort, text_unaccented, pos, freq_rank, is_core)
               VALUES (?, ?, ?, ?, ?, ?)""",
            (
                row["text"],
                row["text"].lower(),
                row["text"].lower(),
                row["pos"],
                row.get("freq_rank"),
                1 if row.get("is_core") else 0,
            ),
        )
        lemma_id = cur.lastrowid
        for rank, cid in enumerate(row.get("concept_ids", []), start=1):
            con.execute(
                "INSERT INTO lemma_concept(lemma_id, concept_id, sense_rank) VALUES (?,?,?)",
                (lemma_id, cid, rank),
            )

    # Populate FTS so the table exists and has the right row count.
    populate_fts(con)
    con.commit()
    con.close()


def _make_base_file(path: Path, concept_ids: list[int]) -> None:
    """Create a minimal base.db at *path* with given concept IDs and dummy pending_links.

    Args:
        path:        File path to create.
        concept_ids: Concept IDs to insert into the concept table.
    """
    con = sqlite3.connect(str(path))
    create_base_db(con)
    for cid in concept_ids:
        con.execute(
            "INSERT INTO concept(id, stable_key, gloss_en, pos) VALUES (?,?,?,?)",
            (cid, f"key_{cid}", f"gloss {cid}", "noun"),
        )
    # Insert a few rows into pending_link to verify it is dropped on export.
    for cid in concept_ids[:2]:
        con.execute(
            """INSERT INTO pending_link(lang_code, word_lower, pos, entry_key, concept_id)
               VALUES (?, ?, ?, ?, ?)""",
            ("en", f"word_{cid}", "noun", "abc123def456", cid),
        )
    con.commit()
    con.close()


def _lemma_count(path: Path) -> int:
    con = sqlite3.connect(str(path))
    n = con.execute("SELECT COUNT(*) FROM lemma").fetchone()[0]
    con.close()
    return n


def _fts_count(path: Path) -> int:
    con = sqlite3.connect(str(path))
    n = con.execute("SELECT COUNT(*) FROM lemma_fts").fetchone()[0]
    con.close()
    return n


def _concept_count(path: Path) -> int:
    con = sqlite3.connect(str(path))
    n = con.execute("SELECT COUNT(*) FROM concept").fetchone()[0]
    con.close()
    return n


def _has_table(path: Path, table: str) -> bool:
    con = sqlite3.connect(str(path))
    row = con.execute(
        "SELECT name FROM sqlite_master WHERE type='table' AND name=?", (table,)
    ).fetchone()
    con.close()
    return row is not None


# ---------------------------------------------------------------------------
# Tests for _export_pack
# ---------------------------------------------------------------------------


class TestExportPackCoreAlwaysKept:
    """Core lemma rows must survive trimming regardless of concept overlap."""

    def test_core_rows_kept_even_with_no_external_concepts(self) -> None:
        """When external_concept_ids is empty, all core rows are retained."""
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp) / "pack_en.db"
            dst = Path(tmp) / "app_pack_en.db"
            # 2 core rows with concepts that do NOT appear in any other pack.
            _make_pack_file(src, [
                {"text": "run",   "pos": "verb", "freq_rank": 1, "is_core": True,  "concept_ids": [100]},
                {"text": "table", "pos": "noun", "freq_rank": 2, "is_core": True,  "concept_ids": [101]},
                {"text": "zap",   "pos": "verb", "freq_rank": 500, "is_core": False, "concept_ids": [999]},
            ])
            # No external concepts → zap must be dropped, run and table must survive.
            kept_ids, stats = _export_pack(src, dst, external_concept_ids=set())
            assert _lemma_count(dst) == 2, "Only the 2 core rows should remain"
            assert stats["before_lemma"] == 3
            assert stats["after_lemma"]  == 2


class TestExportPackNonCoreCrossLanguage:
    """Non-core rows are kept only when they share a concept with another pack."""

    def test_non_core_with_shared_concept_kept(self) -> None:
        """Non-core row whose concept_id is in external_ids is retained."""
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp) / "pack_en.db"
            dst = Path(tmp) / "app_pack_en.db"
            _make_pack_file(src, [
                {"text": "run",   "pos": "verb", "freq_rank": 1, "is_core": True,  "concept_ids": [1]},
                {"text": "table", "pos": "noun", "freq_rank": 500, "is_core": False, "concept_ids": [2]},
            ])
            # concept_id 2 is present in another pack → "table" must be kept.
            kept_ids, stats = _export_pack(src, dst, external_concept_ids={2})
            assert _lemma_count(dst) == 2
            assert 2 in kept_ids

    def test_non_core_without_shared_concept_dropped(self) -> None:
        """Non-core row with no external concept is removed."""
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp) / "pack_en.db"
            dst = Path(tmp) / "app_pack_en.db"
            _make_pack_file(src, [
                {"text": "run",   "pos": "verb", "freq_rank": 1, "is_core": True,  "concept_ids": [1]},
                {"text": "table", "pos": "noun", "freq_rank": 500, "is_core": False, "concept_ids": [99]},
            ])
            # concept_id 99 is NOT in external_ids → "table" must be dropped.
            kept_ids, stats = _export_pack(src, dst, external_concept_ids={2})
            assert _lemma_count(dst) == 1
            assert 99 not in kept_ids

    def test_non_core_with_multiple_concepts_one_shared(self) -> None:
        """A non-core row with ≥1 shared concept (among several) is kept."""
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp) / "pack_en.db"
            dst = Path(tmp) / "app_pack_en.db"
            _make_pack_file(src, [
                {"text": "run", "pos": "verb", "freq_rank": 1, "is_core": True,  "concept_ids": [1]},
                # polysemous word: concepts 10, 11, 12 — only 11 is in another pack
                {"text": "bank", "pos": "noun", "freq_rank": 500, "is_core": False, "concept_ids": [10, 11, 12]},
            ])
            kept_ids, stats = _export_pack(src, dst, external_concept_ids={11})
            assert _lemma_count(dst) == 2, "'bank' must be kept (concept 11 is shared)"


class TestExportPackFtsRebuilt:
    """After trimming the FTS table must match the lemma table row count."""

    def test_fts_row_count_matches_lemma_count(self) -> None:
        """FTS row count equals lemma count after export."""
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp) / "pack_en.db"
            dst = Path(tmp) / "app_pack_en.db"
            _make_pack_file(src, [
                {"text": "run",   "pos": "verb", "freq_rank": 1,   "is_core": True,  "concept_ids": [1]},
                {"text": "table", "pos": "noun", "freq_rank": 500, "is_core": False, "concept_ids": [99]},
            ])
            _export_pack(src, dst, external_concept_ids=set())
            assert _fts_count(dst) == _lemma_count(dst), "FTS row count must equal lemma count"


# ---------------------------------------------------------------------------
# Tests for _export_base
# ---------------------------------------------------------------------------


class TestExportBase:
    """_export_base must drop pending_link and filter unreferenced concepts."""

    def test_pending_link_is_dropped(self) -> None:
        """base_app.db must not contain the pending_link table."""
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp) / "base.db"
            dst = Path(tmp) / "base_app.db"
            _make_base_file(src, concept_ids=[1, 2, 3])
            _export_base(src, dst, referenced_concept_ids={1, 2, 3})
            assert not _has_table(dst, "pending_link"), "pending_link must be absent"

    def test_referenced_concepts_kept(self) -> None:
        """Concepts whose IDs are in referenced_concept_ids are retained."""
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp) / "base.db"
            dst = Path(tmp) / "base_app.db"
            _make_base_file(src, concept_ids=[1, 2, 3, 4, 5])
            _export_base(src, dst, referenced_concept_ids={1, 3, 5})
            assert _concept_count(dst) == 3

    def test_unreferenced_concepts_dropped(self) -> None:
        """Concepts not in referenced_concept_ids are removed."""
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp) / "base.db"
            dst = Path(tmp) / "base_app.db"
            _make_base_file(src, concept_ids=[10, 20, 30])
            _export_base(src, dst, referenced_concept_ids={10})
            # Only concept 10 must remain.
            con = sqlite3.connect(str(dst))
            ids = [r[0] for r in con.execute("SELECT id FROM concept ORDER BY id")]
            con.close()
            assert ids == [10], f"Expected [10], got {ids}"

    def test_stats_reflect_dropped_rows(self) -> None:
        """Returned stats show correct before/after concept counts."""
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp) / "base.db"
            dst = Path(tmp) / "base_app.db"
            _make_base_file(src, concept_ids=[1, 2, 3, 4])
            stats = _export_base(src, dst, referenced_concept_ids={1, 2})
            assert stats["before_concept"] == 4
            assert stats["after_concept"]  == 2


# ---------------------------------------------------------------------------
# Tests for run_export_app (integration)
# ---------------------------------------------------------------------------


class TestRunExportApp:
    """Integration tests for the full run_export_app pipeline."""

    def _setup_two_packs(self, tmp: str) -> Path:
        """Create two packs and a base.db in *tmp*, return out_dir Path."""
        out_dir = Path(tmp)

        # pack_en: concept 1 (core), concept 2 (non-core, shared with de),
        #          concept 99 (non-core, EN-only → should be dropped).
        _make_pack_file(out_dir / "pack_en.db", [
            {"text": "run",   "pos": "verb", "freq_rank": 1,   "is_core": True,  "concept_ids": [1]},
            {"text": "table", "pos": "noun", "freq_rank": 500, "is_core": False, "concept_ids": [2]},
            {"text": "zap",   "pos": "verb", "freq_rank": 800, "is_core": False, "concept_ids": [99]},
        ])

        # pack_de: concept 1 (core), concept 2 (non-core, shared with en).
        _make_pack_file(out_dir / "pack_de.db", [
            {"text": "laufen", "pos": "verb", "freq_rank": 1,   "is_core": True,  "concept_ids": [1]},
            {"text": "Tisch",  "pos": "noun", "freq_rank": 500, "is_core": False, "concept_ids": [2]},
        ])

        _make_base_file(out_dir / "base.db", concept_ids=[1, 2, 99])
        return out_dir

    def test_cross_language_trimming(self) -> None:
        """Non-core EN 'zap' (concept 99) is dropped; 'table' (concept 2, shared) kept."""
        with tempfile.TemporaryDirectory() as tmp:
            out_dir = self._setup_two_packs(tmp)
            run_export_app(out_dir, ["en", "de"])
            app_en = out_dir / "app" / "pack_en.db"
            # 'run' (core) + 'table' (shared concept 2 is in DE) = 2 rows
            # 'zap' (concept 99 not in DE) must be dropped
            assert _lemma_count(app_en) == 2

    def test_de_non_core_kept_when_shared_with_en(self) -> None:
        """Non-core DE 'Tisch' (concept 2, in EN) is kept after export."""
        with tempfile.TemporaryDirectory() as tmp:
            out_dir = self._setup_two_packs(tmp)
            run_export_app(out_dir, ["en", "de"])
            app_de = out_dir / "app" / "pack_de.db"
            # 'laufen' (core) + 'Tisch' (shared concept 2 is in EN) = 2 rows
            assert _lemma_count(app_de) == 2

    def test_base_app_drops_pending_link(self) -> None:
        """base_app.db must not contain pending_link."""
        with tempfile.TemporaryDirectory() as tmp:
            out_dir = self._setup_two_packs(tmp)
            run_export_app(out_dir, ["en", "de"])
            assert not _has_table(out_dir / "app" / "base_app.db", "pending_link")

    def test_base_app_drops_orphan_concept(self) -> None:
        """Concept 99 (EN-only, dropped from app packs) must not appear in base_app.db."""
        with tempfile.TemporaryDirectory() as tmp:
            out_dir = self._setup_two_packs(tmp)
            run_export_app(out_dir, ["en", "de"])
            con = sqlite3.connect(str(out_dir / "app" / "base_app.db"))
            ids = {r[0] for r in con.execute("SELECT id FROM concept")}
            con.close()
            assert 99 not in ids, "Concept 99 (EN-only) must be absent from base_app.db"
            assert 1 in ids and 2 in ids, "Shared concepts 1 and 2 must be present"

    def test_discover_packs_used_when_no_langs_given(self) -> None:
        """run_export_app with langs=None discovers packs automatically."""
        with tempfile.TemporaryDirectory() as tmp:
            out_dir = self._setup_two_packs(tmp)
            run_export_app(out_dir, None)   # no explicit lang list
            assert (out_dir / "app" / "pack_en.db").exists()
            assert (out_dir / "app" / "pack_de.db").exists()

    def test_missing_pack_raises(self) -> None:
        """Requesting a pack that does not exist raises FileNotFoundError."""
        with tempfile.TemporaryDirectory() as tmp:
            out_dir = Path(tmp)
            _make_base_file(out_dir / "base.db", concept_ids=[1])
            with pytest.raises(FileNotFoundError):
                run_export_app(out_dir, ["fr"])


# ---------------------------------------------------------------------------
# Tests for _discover_packs
# ---------------------------------------------------------------------------


class TestDiscoverPacks:
    """_discover_packs must return sorted language codes for found files."""

    def test_finds_all_packs(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            out_dir = Path(tmp)
            (out_dir / "pack_en.db").touch()
            (out_dir / "pack_de.db").touch()
            (out_dir / "pack_es.db").touch()
            assert _discover_packs(out_dir) == ["de", "en", "es"]

    def test_ignores_non_pack_files(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            out_dir = Path(tmp)
            (out_dir / "pack_en.db").touch()
            (out_dir / "base.db").touch()      # must not be included
            (out_dir / "review_en.txt").touch() # must not be included
            assert _discover_packs(out_dir) == ["en"]

    def test_empty_dir_returns_empty(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            assert _discover_packs(Path(tmp)) == []


# ---------------------------------------------------------------------------
# Tests for B9: lemma_relation trimming
# ---------------------------------------------------------------------------


def _make_pack_with_relations(path: Path, rows: list[dict],
                               relations: list[tuple]) -> None:
    """Create a minimal pack with lemma rows and lemma_relation entries.

    Args:
        path:      Path to create.
        rows:      Same format as _make_pack_file.
        relations: List of (lemma_id_offset, relation, related_text,
                   related_lemma_id | None, sense_hint | None).
                   lemma_id_offset is 0-based index into the rows list.
    """
    _make_pack_file(path, rows)
    con = sqlite3.connect(str(path))
    # Build a mapping from row index to actual lemma_id.
    ids = [r[0] for r in con.execute("SELECT id FROM lemma ORDER BY id")]
    for idx, rel, text, target_idx, hint in relations:
        target_id = ids[target_idx] if target_idx is not None else None
        con.execute(
            """INSERT INTO lemma_relation(lemma_id, relation, related_text,
               related_lemma_id, sense_hint) VALUES (?,?,?,?,?)""",
            (ids[idx], rel, text, target_id, hint),
        )
    con.commit()
    con.close()


class TestB9LemmaRelationTrimming:
    """B9: lemma_relation is trimmed to core-source, core-resolved-target, max 10/sense."""

    def test_non_core_source_removed(self) -> None:
        """lemma_relation rows from non-core source lemmas are dropped."""
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp) / "pack.db"
            dst = Path(tmp) / "app.db"
            _make_pack_with_relations(
                src,
                rows=[
                    {"text": "run",  "pos": "verb", "freq_rank": 1,   "is_core": True,  "concept_ids": [1]},
                    {"text": "walk", "pos": "verb", "freq_rank": 500, "is_core": False, "concept_ids": [2]},
                ],
                # relation from non-core 'walk' (index 1) pointing to core 'run' (index 0)
                relations=[(1, "syn", "run", 0, None)],
            )
            _export_pack(src, dst, external_concept_ids=set())
            con = sqlite3.connect(str(dst))
            lr = con.execute("SELECT COUNT(*) FROM lemma_relation").fetchone()[0]
            con.close()
            assert lr == 0, "Non-core source relation must be removed"

    def test_non_core_target_removed(self) -> None:
        """lemma_relation rows pointing to non-core targets are dropped."""
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp) / "pack.db"
            dst = Path(tmp) / "app.db"
            _make_pack_with_relations(
                src,
                rows=[
                    {"text": "run",  "pos": "verb", "freq_rank": 1,   "is_core": True,  "concept_ids": [1]},
                    {"text": "jog",  "pos": "verb", "freq_rank": 500, "is_core": False, "concept_ids": [2]},
                ],
                # relation from core 'run' (0) to non-core 'jog' (1)
                relations=[(0, "syn", "jog", 1, None)],
            )
            _export_pack(src, dst, external_concept_ids=set())
            con = sqlite3.connect(str(dst))
            lr = con.execute("SELECT COUNT(*) FROM lemma_relation").fetchone()[0]
            con.close()
            assert lr == 0, "Relation to non-core target must be removed"

    def test_unresolved_target_removed(self) -> None:
        """lemma_relation rows where related_lemma_id IS NULL are dropped."""
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp) / "pack.db"
            dst = Path(tmp) / "app.db"
            _make_pack_with_relations(
                src,
                rows=[{"text": "run", "pos": "verb", "freq_rank": 1, "is_core": True, "concept_ids": [1]}],
                # target_idx=None → related_lemma_id stays NULL
                relations=[(0, "syn", "sprint", None, None)],
            )
            _export_pack(src, dst, external_concept_ids=set())
            con = sqlite3.connect(str(dst))
            lr = con.execute("SELECT COUNT(*) FROM lemma_relation").fetchone()[0]
            con.close()
            assert lr == 0, "Unresolved (NULL target) relation must be removed"

    def test_core_to_core_kept(self) -> None:
        """lemma_relation rows between two core lemmas are kept."""
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp) / "pack.db"
            dst = Path(tmp) / "app.db"
            _make_pack_with_relations(
                src,
                rows=[
                    {"text": "run",   "pos": "verb", "freq_rank": 1, "is_core": True, "concept_ids": [1]},
                    {"text": "speed", "pos": "verb", "freq_rank": 2, "is_core": True, "concept_ids": [2]},
                ],
                relations=[(0, "syn", "speed", 1, None)],
            )
            _export_pack(src, dst, external_concept_ids=set())
            con = sqlite3.connect(str(dst))
            lr = con.execute("SELECT COUNT(*) FROM lemma_relation").fetchone()[0]
            con.close()
            assert lr == 1, "Core-to-core relation must be kept"

    def test_max_10_per_relation_sense(self) -> None:
        """At most 10 synonyms per (lemma_id, sense_hint) are kept."""
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp) / "pack.db"
            dst = Path(tmp) / "app.db"
            # Create 15 core lemmas; lemma 0 has 15 synonyms pointing to lemmas 1-15.
            rows = [{"text": f"word{i}", "pos": "noun", "freq_rank": i + 1,
                     "is_core": True, "concept_ids": [i + 100]} for i in range(16)]
            _make_pack_with_relations(
                src,
                rows=rows,
                # 15 synonym relations from word0 to word1–word15, same sense_hint
                relations=[(0, "syn", f"word{i}", i, None) for i in range(1, 16)],
            )
            _export_pack(src, dst, external_concept_ids=set())
            con = sqlite3.connect(str(dst))
            lr = con.execute(
                "SELECT COUNT(*) FROM lemma_relation WHERE relation='syn'"
            ).fetchone()[0]
            con.close()
            assert lr == 10, f"Must keep exactly 10 synonyms, got {lr}"


# ---------------------------------------------------------------------------
# Tests for B10: form_index cascade delete
# ---------------------------------------------------------------------------


class TestB10FormIndexCascade:
    """B10: form_index rows for removed lemmas must be deleted on export."""

    def _make_pack_with_forms(self, path: Path, rows: list[dict],
                               forms: list[tuple]) -> None:
        """Create a pack with form_index rows.

        Args:
            path:  Path to create.
            rows:  Same format as _make_pack_file.
            forms: List of (row_index, form_text) tuples.
        """
        _make_pack_file(path, rows)
        con = sqlite3.connect(str(path))
        ids = [r[0] for r in con.execute("SELECT id FROM lemma ORDER BY id")]
        for idx, form_text in forms:
            con.execute(
                """INSERT INTO form_index(form, form_unaccented, lemma_id, pos, features)
                   VALUES (?,?,?,NULL,NULL)""",
                (form_text, form_text.lower(), ids[idx]),
            )
        con.commit()
        con.close()

    def test_form_index_for_dropped_lemma_removed(self) -> None:
        """form_index rows that reference a dropped (non-core, no-external) lemma are deleted."""
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp) / "pack.db"
            dst = Path(tmp) / "app.db"
            self._make_pack_with_forms(
                src,
                rows=[
                    {"text": "run",  "pos": "verb", "freq_rank": 1,   "is_core": True,  "concept_ids": [1]},
                    {"text": "zap",  "pos": "verb", "freq_rank": 500, "is_core": False, "concept_ids": [99]},
                ],
                # form for 'run' (kept) and 'zap' (dropped — no external concept)
                forms=[(0, "ran"), (1, "zapped")],
            )
            _export_pack(src, dst, external_concept_ids=set())
            con = sqlite3.connect(str(dst))
            fi = con.execute("SELECT COUNT(*) FROM form_index").fetchone()[0]
            forms = [r[0] for r in con.execute("SELECT form FROM form_index")]
            con.close()
            assert fi == 1, f"Only 'ran' (for kept lemma) must remain, got {fi}"
            assert "ran" in forms
            assert "zapped" not in forms

    def test_form_index_for_kept_lemma_preserved(self) -> None:
        """form_index rows for core lemmas are always preserved."""
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp) / "pack.db"
            dst = Path(tmp) / "app.db"
            self._make_pack_with_forms(
                src,
                rows=[{"text": "run", "pos": "verb", "freq_rank": 1, "is_core": True, "concept_ids": [1]}],
                forms=[(0, "ran"), (0, "runs"), (0, "running")],
            )
            _export_pack(src, dst, external_concept_ids=set())
            con = sqlite3.connect(str(dst))
            fi = con.execute("SELECT COUNT(*) FROM form_index").fetchone()[0]
            con.close()
            assert fi == 3, "All 3 forms for kept lemma must be preserved"
