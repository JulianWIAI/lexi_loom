"""Validate generated SQLite databases for integrity and coverage.

Opens data-pipeline/out/base.db and each pack_<lang>.db and reports:
  - Row counts per table
  - % of core lemmas with at least one concept link
  - % of concepts with translations in each other pack
  - % of core lemmas with an example sentence
  - Orphan rows (referential integrity violations)

Exits with code 1 if any referential error is found (CLAUDE.md section 6 rule 4).

Architecture position: cli.py → validate.py → data-pipeline/out/*.db (read-only)
"""

from __future__ import annotations

import sys
import sqlite3
from pathlib import Path

# Languages to validate (must match packs present in out/).
_PACK_LANGS: list[str] = ['en', 'de', 'es']


def _open_ro(path: Path) -> sqlite3.Connection:
    """Open *path* as a read-only SQLite connection.

    Args:
        path: Path to an existing .db file.

    Returns:
        Open sqlite3.Connection.

    Raises:
        FileNotFoundError: If the file does not exist.
    """
    if not path.exists():
        raise FileNotFoundError(
            f"Database not found: {path}\n"
            "Run the build commands first."
        )
    return sqlite3.connect(f"file:{path}?mode=ro", uri=True)


def _count(conn: sqlite3.Connection, table: str) -> int:
    """Return the row count of *table* in *conn*.

    Args:
        conn:  Open SQLite connection.
        table: Table name (not parameterised — only called with known names).

    Returns:
        Integer row count.
    """
    return conn.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]


def run_validate(out_dir: Path) -> None:
    """Print a coverage report for all databases in *out_dir*.

    Reports are printed to stdout.  Exits with code 1 on the first
    referential integrity violation found.

    Args:
        out_dir: Directory containing base.db and pack_*.db files.
    """
    errors: list[str] = []

    # --- Validate base.db -------------------------------------------------

    base_path = out_dir / 'base.db'
    print("=" * 60)
    print("base.db")
    print("=" * 60)
    base_conn = _open_ro(base_path)

    # Row counts for all base.db tables.
    for table in ('meta', 'language', 'concept', 'category',
                  'category_name', 'concept_category', 'pending_link'):
        n = _count(base_conn, table)
        print(f"  {table:<25} {n:>10,} rows")

    # Check meta keys are present.
    meta = dict(base_conn.execute("SELECT key, value FROM meta").fetchall())
    for key in ('schema_version', 'build_date'):
        if key not in meta:
            errors.append(f"base.db meta missing key: {key!r}")

    # Referential check: concept_category.category_id must exist in category.
    orphan_cc = base_conn.execute(
        """SELECT COUNT(*) FROM concept_category cc
           WHERE NOT EXISTS (SELECT 1 FROM category c WHERE c.id = cc.category_id)"""
    ).fetchone()[0]
    if orphan_cc:
        errors.append(f"base.db: {orphan_cc} orphan rows in concept_category (bad category_id)")

    # Referential check: pending_link.concept_id must exist in concept.
    orphan_pl = base_conn.execute(
        """SELECT COUNT(*) FROM pending_link pl
           WHERE NOT EXISTS (SELECT 1 FROM concept c WHERE c.id = pl.concept_id)"""
    ).fetchone()[0]
    if orphan_pl:
        errors.append(f"base.db: {orphan_pl} orphan rows in pending_link (bad concept_id)")

    total_concepts = _count(base_conn, 'concept')
    base_conn.close()
    print()

    # --- Validate each language pack --------------------------------------

    pack_conns: dict[str, sqlite3.Connection] = {}
    for lang in _PACK_LANGS:
        pack_path = out_dir / f'pack_{lang}.db'
        if not pack_path.exists():
            print(f"[SKIP] pack_{lang}.db not found")
            continue

        pack_conns[lang] = _open_ro(pack_path)
        conn = pack_conns[lang]

        print(f"{'=' * 60}")
        print(f"pack_{lang}.db")
        print(f"{'=' * 60}")

        for table in ('meta', 'lemma', 'lemma_concept', 'example'):
            n = _count(conn, table)
            print(f"  {table:<25} {n:>10,} rows")

        # Core lemmas: total and those with at least one concept link.
        total_core = conn.execute(
            "SELECT COUNT(*) FROM lemma WHERE is_core = 1"
        ).fetchone()[0]

        linked_core = conn.execute(
            """SELECT COUNT(DISTINCT l.id) FROM lemma l
               JOIN lemma_concept lc ON lc.lemma_id = l.id
               WHERE l.is_core = 1"""
        ).fetchone()[0]
        pct_linked = linked_core * 100.0 / max(total_core, 1)
        print(f"  core lemmas total:         {total_core:>10,}")
        print(f"  core lemmas with concept:  {linked_core:>10,}  ({pct_linked:.1f}%)")

        # Core lemmas with at least one example sentence.
        core_with_example = conn.execute(
            """SELECT COUNT(DISTINCT l.id) FROM lemma l
               JOIN example e ON e.lemma_id = l.id
               WHERE l.is_core = 1"""
        ).fetchone()[0]
        pct_ex = core_with_example * 100.0 / max(total_core, 1)
        print(f"  core lemmas with example:  {core_with_example:>10,}  ({pct_ex:.1f}%)")

        # Orphan check: lemma_concept.lemma_id must exist in lemma.
        orphan_lc = conn.execute(
            """SELECT COUNT(*) FROM lemma_concept lc
               WHERE NOT EXISTS (SELECT 1 FROM lemma l WHERE l.id = lc.lemma_id)"""
        ).fetchone()[0]
        if orphan_lc:
            errors.append(f"pack_{lang}.db: {orphan_lc} orphan rows in lemma_concept (bad lemma_id)")

        # Orphan check: example.lemma_id must exist in lemma.
        orphan_ex = conn.execute(
            """SELECT COUNT(*) FROM example e
               WHERE NOT EXISTS (SELECT 1 FROM lemma l WHERE l.id = e.lemma_id)"""
        ).fetchone()[0]
        if orphan_ex:
            errors.append(f"pack_{lang}.db: {orphan_ex} orphan rows in example (bad lemma_id)")

        # What % of all concepts have a translation in this pack?
        concepts_covered = conn.execute(
            "SELECT COUNT(DISTINCT concept_id) FROM lemma_concept"
        ).fetchone()[0]
        pct_concepts = concepts_covered * 100.0 / max(total_concepts, 1)
        print(f"  concepts covered:          {concepts_covered:>10,}  "
              f"({pct_concepts:.1f}% of {total_concepts:,} total)")
        print()

    # --- Cross-language coverage ------------------------------------------

    if len(pack_conns) >= 2:
        print("=" * 60)
        print("Cross-language coverage")
        print("=" * 60)
        for src_lang, src_conn in pack_conns.items():
            # Concepts reachable from this pack.
            src_concepts = set(
                r[0] for r in src_conn.execute(
                    "SELECT DISTINCT concept_id FROM lemma_concept"
                )
            )
            for tgt_lang, tgt_conn in pack_conns.items():
                if tgt_lang == src_lang:
                    continue
                tgt_concepts = set(
                    r[0] for r in tgt_conn.execute(
                        "SELECT DISTINCT concept_id FROM lemma_concept"
                    )
                )
                shared = len(src_concepts & tgt_concepts)
                pct = shared * 100.0 / max(len(src_concepts), 1)
                print(f"  {src_lang} -> {tgt_lang}: {shared:,} shared concepts ({pct:.1f}%)")
        print()

    for conn in pack_conns.values():
        conn.close()

    # --- Summary ----------------------------------------------------------

    if errors:
        print("ERRORS FOUND:")
        for err in errors:
            print(f"  ✗ {err}")
        sys.exit(1)
    else:
        print("All checks passed.")
