"""Export app-ready trimmed databases to out/app/.

Produces two kinds of output file:
  - out/app/base_app.db  — base.db with pending_link dropped and concepts
                           filtered to only those referenced by the exported packs.
  - out/app/pack_<lang>.db — each language pack trimmed by these rules:
                             - lemma: keep all core rows; keep a non-core row only
                               when at least one of its concept_ids appears in the
                               lemma_concept table of one of the OTHER exported packs.
                             - form_index: cascade delete for removed lemma rows.
                             - lemma_relation (B9): only rows whose source and
                               resolved target are both core lemmas; limit to 10
                               synonyms and 10 antonyms per (lemma_id, sense_hint).
                             FTS is rebuilt and the file is VACUUMed.

The untrimmed files in out/ are never modified; they remain available for
subsequent pipeline rebuilds.

Architecture position: cli.py -> export_app.py -> out/app/*.db
"""

from __future__ import annotations

import shutil
import sqlite3
import time
import uuid
from datetime import datetime, timezone
from pathlib import Path

from pipeline.db_schema import populate_fts


def run_export_app(out_dir: Path, lang_codes: list[str] | None) -> None:
    """Export app-ready databases for a set of language packs.

    If *lang_codes* is None or empty, all pack_<lang>.db files found in
    *out_dir* are used.  Outputs are written to out_dir/app/.

    Args:
        out_dir:    Directory containing the built out/*.db files.
        lang_codes: Explicit list of BCP-47 language codes to include, or None
                    to discover all built packs automatically.

    Raises:
        FileNotFoundError: If base.db or any requested pack is missing.
        RuntimeError:      If fewer than two packs are found (cross-language
                           filtering requires at least two packs).
    """
    app_dir = out_dir / "app"
    app_dir.mkdir(exist_ok=True)

    # Acquire a simple lock file to prevent concurrent export-app runs from
    # corrupting the out/app/ directory.  The lock is released in the finally
    # block even if the export fails partway through.
    lock_path = app_dir / ".export_app.lock"
    if lock_path.exists():
        raise RuntimeError(
            f"Lock file {lock_path} exists — another export-app run may be active.\n"
            "If no other run is in progress, delete the lock file and retry."
        )
    lock_path.write_text(str(time.time()))
    try:
        _run_export_app_locked(out_dir, app_dir, lang_codes)
    finally:
        lock_path.unlink(missing_ok=True)


def _run_export_app_locked(
    out_dir: Path,
    app_dir: Path,
    lang_codes: list[str] | None,
) -> None:
    """Inner implementation of run_export_app, called after the lock is held.

    Args:
        out_dir:    Directory containing the built out/*.db files.
        app_dir:    The out/app/ subdirectory (already created by caller).
        lang_codes: Explicit list of BCP-47 language codes to include, or None.
    """
    # Resolve which packs to export.
    if not lang_codes:
        lang_codes = _discover_packs(out_dir)
    if not lang_codes:
        raise RuntimeError(f"No pack_<lang>.db files found in {out_dir}")

    # Validate every requested pack exists before starting any work.
    pack_src: dict[str, Path] = {}
    for lang in lang_codes:
        p = out_dir / f"pack_{lang}.db"
        if not p.exists():
            raise FileNotFoundError(f"pack_{lang}.db not found in {out_dir}")
        pack_src[lang] = p

    base_src = out_dir / "base.db"
    if not base_src.exists():
        raise FileNotFoundError(f"base.db not found in {out_dir}")

    print(f"\nExporting app databases for: {', '.join(lang_codes)}")
    print(f"Output directory: {app_dir}")

    # Build the cross-pack concept-ID index from the ORIGINAL source packs so
    # that the trimming rule can be applied before any pack is modified.
    # For pack X, external_ids[X] = concept_ids present in every other pack.
    print("\nBuilding cross-pack concept index …")
    pack_concept_ids: dict[str, set[int]] = {}
    for lang, src in pack_src.items():
        con = sqlite3.connect(str(src))
        pack_concept_ids[lang] = {
            r[0] for r in con.execute("SELECT concept_id FROM lemma_concept")
        }
        con.close()
        print(f"  {lang}: {len(pack_concept_ids[lang]):,} distinct concept IDs")

    external_ids: dict[str, set[int]] = {}
    for lang in lang_codes:
        external_ids[lang] = set()
        for other_lang, ids in pack_concept_ids.items():
            if other_lang != lang:
                external_ids[lang] |= ids

    # Trim and export each pack; collect the concept IDs that survived.
    all_kept_concept_ids: set[int] = set()
    pack_stats: list[dict] = []

    for lang in lang_codes:
        src = pack_src[lang]
        dst = app_dir / f"pack_{lang}.db"
        print(f"\nExporting pack_{lang}.db …")
        kept_ids, stats = _export_pack(src, dst, external_ids[lang])
        all_kept_concept_ids |= kept_ids
        stats["lang"] = lang
        pack_stats.append(stats)

    # Build base_app.db filtered to only the concepts the exported packs need.
    base_dst = app_dir / "base_app.db"
    print("\nExporting base_app.db …")
    base_stats = _export_base(base_src, base_dst, all_kept_concept_ids)

    # Print the final size report.
    _print_report(pack_stats, base_stats, app_dir)


# ---------------------------------------------------------------------------
# Internal helpers
# ---------------------------------------------------------------------------


def _discover_packs(out_dir: Path) -> list[str]:
    """Return sorted language codes for all pack_<lang>.db files in *out_dir*.

    Args:
        out_dir: Directory to scan.

    Returns:
        Sorted list of BCP-47 language codes, e.g. ['de', 'en', 'es'].
    """
    return sorted(
        p.stem[len("pack_"):]          # 'pack_en' -> 'en'
        for p in out_dir.glob("pack_*.db")
        if p.stem.startswith("pack_")
    )


def _export_pack(
    src: Path,
    dst: Path,
    external_concept_ids: set[int],
) -> tuple[set[int], dict]:
    """Copy *src* to *dst*, trim non-cross-language rows, rebuild FTS, VACUUM.

    Trimming rule: keep a lemma row if is_core=1 OR at least one of its
    concept_ids is in *external_concept_ids* (i.e. exists in another pack).

    Args:
        src:                  Path to the source pack in out/.
        dst:                  Path to write the trimmed app pack.
        external_concept_ids: Concept IDs present in at least one other pack.

    Returns:
        A (kept_concept_ids, stats_dict) tuple where stats_dict contains
        before/after row counts and file sizes.
    """
    shutil.copy2(src, dst)
    con = sqlite3.connect(str(dst))

    # Count rows before trimming.
    before_lemma = con.execute("SELECT COUNT(*) FROM lemma").fetchone()[0]
    before_lc    = con.execute("SELECT COUNT(*) FROM lemma_concept").fetchone()[0]
    before_mb    = dst.stat().st_size / 1024 / 1024

    if external_concept_ids:
        # Load external concept IDs into a temporary table for a fast JOIN.
        # Batched INSERT avoids the SQLite parameter-list size limit (~32 k).
        con.execute("CREATE TEMP TABLE ext_concept(id INTEGER PRIMARY KEY)")
        ids_list = list(external_concept_ids)
        batch = 10_000
        for i in range(0, len(ids_list), batch):
            con.executemany(
                "INSERT OR IGNORE INTO ext_concept VALUES (?)",
                [(x,) for x in ids_list[i : i + batch]],
            )

        # Build the keep set: core rows UNION non-core rows with ≥1 external concept.
        con.execute("""
            CREATE TEMP TABLE keep_lemma AS
            SELECT id FROM lemma WHERE is_core = 1
            UNION
            SELECT DISTINCT lc.lemma_id
            FROM lemma_concept lc
            JOIN lemma l      ON l.id = lc.lemma_id
            JOIN ext_concept e ON e.id = lc.concept_id
            WHERE l.is_core = 0
        """)
    else:
        # No other packs: keep only core rows.
        con.execute(
            "CREATE TEMP TABLE keep_lemma AS SELECT id FROM lemma WHERE is_core = 1"
        )

    # Count form_index and lemma_relation before trimming.
    before_fi = con.execute("SELECT COUNT(*) FROM form_index").fetchone()[0]
    before_lr = con.execute("SELECT COUNT(*) FROM lemma_relation").fetchone()[0]

    # Delete rows that did not make the cut, plus their dependent rows.
    con.execute("DELETE FROM lemma          WHERE id       NOT IN (SELECT id FROM keep_lemma)")
    con.execute("DELETE FROM lemma_concept  WHERE lemma_id NOT IN (SELECT id FROM keep_lemma)")
    con.execute("DELETE FROM example        WHERE lemma_id NOT IN (SELECT id FROM keep_lemma)")
    # Cascade example_translation: remove rows whose example was dropped.
    con.execute("DELETE FROM example_translation WHERE example_id NOT IN (SELECT id FROM example)")

    # B10: form_index — cascade delete for lemma rows that were removed.
    con.execute("DELETE FROM form_index WHERE lemma_id NOT IN (SELECT id FROM lemma)")

    # B9: trim lemma_relation.
    # Step 1: only rows whose source lemma is core.
    con.execute("""
        DELETE FROM lemma_relation
        WHERE lemma_id NOT IN (SELECT id FROM lemma WHERE is_core = 1)
    """)
    # Step 2: only rows whose target is resolved to a core lemma.
    con.execute("""
        DELETE FROM lemma_relation
        WHERE related_lemma_id IS NULL
           OR related_lemma_id NOT IN (SELECT id FROM lemma WHERE is_core = 1)
    """)
    # Step 3: max 10 synonyms and 10 antonyms per (lemma_id, sense_hint).
    # Rows beyond rank 10 within each partition are removed.
    con.execute("""
        DELETE FROM lemma_relation
        WHERE rowid NOT IN (
            SELECT rowid FROM (
                SELECT rowid,
                       ROW_NUMBER() OVER (
                           PARTITION BY lemma_id, relation, sense_hint
                           ORDER BY rowid
                       ) AS rn
                FROM lemma_relation
            ) WHERE rn <= 10
        )
    """)

    con.commit()

    # Collect the concept IDs that survived for the base_app.db filter.
    kept_concept_ids = {
        r[0] for r in con.execute("SELECT concept_id FROM lemma_concept")
    }

    # Count after trimming.
    after_lemma = con.execute("SELECT COUNT(*) FROM lemma").fetchone()[0]
    after_lc    = con.execute("SELECT COUNT(*) FROM lemma_concept").fetchone()[0]
    after_fi    = con.execute("SELECT COUNT(*) FROM form_index").fetchone()[0]
    after_lr    = con.execute("SELECT COUNT(*) FROM lemma_relation").fetchone()[0]

    # Per-table row counts for the size report.
    table_counts: dict[str, int] = {}
    for tbl in ("lemma", "lemma_concept", "example", "example_translation",
                "form_index", "lemma_relation", "lemma_fts"):
        try:
            table_counts[tbl] = con.execute(f"SELECT COUNT(*) FROM {tbl}").fetchone()[0]
        except Exception:
            table_counts[tbl] = -1  # table might not exist (e.g. FTS shadow tables)

    # Rebuild FTS over the trimmed lemma set, then compact.
    populate_fts(con)
    con.execute("VACUUM")
    con.close()

    after_mb = dst.stat().st_size / 1024 / 1024

    stats = {
        "before_lemma": before_lemma,
        "after_lemma":  after_lemma,
        "before_lc":    before_lc,
        "after_lc":     after_lc,
        "before_fi":    before_fi,
        "after_fi":     after_fi,
        "before_lr":    before_lr,
        "after_lr":     after_lr,
        "before_mb":    before_mb,
        "after_mb":     after_mb,
        "table_counts": table_counts,
    }
    return kept_concept_ids, stats


def _export_base(
    src: Path,
    dst: Path,
    referenced_concept_ids: set[int],
) -> dict:
    """Copy base.db to *dst*, drop pending_link, filter unreferenced concepts.

    Keeps only concept rows whose IDs appear in the trimmed packs' lemma_concept
    tables.  Also removes orphaned concept_category rows.  VACUUMs at the end.

    Args:
        src:                     Path to the full base.db in out/.
        dst:                     Path to write base_app.db.
        referenced_concept_ids:  Set of concept_ids referenced by the trimmed packs.

    Returns:
        A stats dict with before/after row counts and file sizes.
    """
    shutil.copy2(src, dst)
    con = sqlite3.connect(str(dst))

    before_concept = con.execute("SELECT COUNT(*) FROM concept").fetchone()[0]
    before_cc      = con.execute("SELECT COUNT(*) FROM concept_category").fetchone()[0]
    before_mb      = dst.stat().st_size / 1024 / 1024

    # Drop the pipeline-only staging table — the app never reads it.
    con.execute("DROP TABLE IF EXISTS pending_link")

    # Record the export run ID and timestamp in the base_app.db meta table.
    export_id = f"{datetime.now(timezone.utc).strftime('%Y%m%d_%H%M%S')}_{uuid.uuid4().hex[:8]}"
    export_date = datetime.now(timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ')
    con.execute(
        "INSERT OR REPLACE INTO meta(key, value) VALUES ('export_id', ?)", (export_id,)
    )
    con.execute(
        "INSERT OR REPLACE INTO meta(key, value) VALUES ('export_date', ?)", (export_date,)
    )

    # Load the surviving concept IDs into a temp table for the DELETE joins.
    con.execute("CREATE TEMP TABLE kept_concept(id INTEGER PRIMARY KEY)")
    ids_list = list(referenced_concept_ids)
    batch = 10_000
    for i in range(0, len(ids_list), batch):
        con.executemany(
            "INSERT OR IGNORE INTO kept_concept VALUES (?)",
            [(x,) for x in ids_list[i : i + batch]],
        )

    con.execute("DELETE FROM concept          WHERE id         NOT IN (SELECT id FROM kept_concept)")
    con.execute("DELETE FROM concept_category WHERE concept_id NOT IN (SELECT id FROM kept_concept)")
    con.commit()

    after_concept = con.execute("SELECT COUNT(*) FROM concept").fetchone()[0]
    after_cc      = con.execute("SELECT COUNT(*) FROM concept_category").fetchone()[0]

    con.execute("VACUUM")
    con.close()

    after_mb = dst.stat().st_size / 1024 / 1024

    return {
        "before_concept": before_concept,
        "after_concept":  after_concept,
        "before_cc":      before_cc,
        "after_cc":       after_cc,
        "before_mb":      before_mb,
        "after_mb":       after_mb,
    }


def _print_report(
    pack_stats: list[dict],
    base_stats: dict,
    app_dir: Path,
) -> None:
    """Print a human-readable size and row-count report to stdout.

    Includes per-pack table row counts (B8/B12 requirement) and size budget
    pass/fail indicators.  Budget: pack_en <= 45 MB, others <= 40 MB,
    base_app.db <= 35 MB.

    Args:
        pack_stats: List of per-pack stat dicts returned by _export_pack.
        base_stats: Stat dict returned by _export_base.
        app_dir:    Output directory (shown in the header).
    """
    _BUDGET_EN_MB: float = 45.0
    _BUDGET_PACK_MB: float = 40.0
    _BUDGET_BASE_MB: float = 35.0

    print("\n" + "=" * 60)
    print("export-app report")
    print("=" * 60)

    all_pass = True
    for s in pack_stats:
        lang = s["lang"]
        budget = _BUDGET_EN_MB if lang == "en" else _BUDGET_PACK_MB
        flag = "OK" if s["after_mb"] <= budget else f"OVER BUDGET ({budget:.0f} MB)"
        if s["after_mb"] > budget:
            all_pass = False

        d_lemma = s["before_lemma"] - s["after_lemma"]
        d_lc    = s["before_lc"]    - s["after_lc"]
        d_fi    = s["before_fi"]    - s["after_fi"]
        d_lr    = s["before_lr"]    - s["after_lr"]
        pct     = 100.0 * d_lemma / max(s["before_lemma"], 1)

        print(f"\npack_{lang}.db  {s['after_mb']:.1f} MB  [{flag}]")
        print(f"  Lemma rows:      {s['before_lemma']:>9,} -> {s['after_lemma']:>9,}"
              f"  (-{d_lemma:,}, {pct:.1f}%)")
        print(f"  Concept links:   {s['before_lc']:>9,} -> {s['after_lc']:>9,}"
              f"  (-{d_lc:,})")
        print(f"  form_index:      {s['before_fi']:>9,} -> {s['after_fi']:>9,}"
              f"  (-{d_fi:,})")
        print(f"  lemma_relation:  {s['before_lr']:>9,} -> {s['after_lr']:>9,}"
              f"  (-{d_lr:,})")
        # Per-table row counts after export (B8 table breakdown).
        tc = s.get("table_counts", {})
        if tc:
            print(f"  --- row counts after export ---")
            for tbl, cnt in tc.items():
                if cnt >= 0:
                    print(f"    {tbl:<25} {cnt:>10,}")

    s = base_stats
    base_flag = "OK" if s["after_mb"] <= _BUDGET_BASE_MB else f"OVER BUDGET ({_BUDGET_BASE_MB:.0f} MB)"
    if s["after_mb"] > _BUDGET_BASE_MB:
        all_pass = False
    d_concept = s["before_concept"] - s["after_concept"]
    d_cc      = s["before_cc"]      - s["after_cc"]
    print(f"\nbase_app.db  {s['after_mb']:.1f} MB  [{base_flag}]"
          f"  (pending_link dropped; concepts filtered)")
    print(f"  Concept rows:    {s['before_concept']:>9,} -> {s['after_concept']:>9,}"
          f"  (-{d_concept:,})")
    print(f"  Cat. links:      {s['before_cc']:>9,} -> {s['after_cc']:>9,}"
          f"  (-{d_cc:,})")

    # Total on-disk footprint.
    total_mb = sum(p.stat().st_size for p in app_dir.glob("*.db")) / 1024 / 1024
    print(f"\nTotal app/ footprint: {total_mb:.1f} MB")
    print("Size budgets:", "ALL PASS" if all_pass else "SOME OVER BUDGET")
    print("=" * 60)
