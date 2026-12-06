"""Validate generated SQLite databases for integrity and coverage.

Opens data-pipeline/out/base.db and each pack_<lang>.db and reports:
  - Row counts per table
  - % of core lemmas with at least one concept link
  - % of concepts with translations in each other pack
  - % of core lemmas with an example sentence
  - Orphan rows (referential integrity violations)
  - Concept distribution per core lemma row (Finding 5)
  - Inflected-form rows in core (Finding 5)
  - Headwords with identical concept sets across rows (Finding 5)
  - Example translation coverage (Finding 5)
  - Pair coverage matrix with warnings below 70% (Finding 5)
  - Writes out/review_<lang>.txt for manual sampling (Finding 5)

Exits with code 1 if any referential error is found (CLAUDE.md section 6 rule 4).

Architecture position: cli.py → validate.py → data-pipeline/out/*.db (read-only)
"""

from __future__ import annotations

import random
import sqlite3
import sys
from pathlib import Path

# Languages to validate (must match packs present in out/).
_PACK_LANGS: list[str] = [
    'en', 'de', 'es', 'fr', 'nl', 'it', 'ja',
    'zh', 'ko', 'vi', 'ru',
]

# Minimum acceptable pair coverage percentage before a warning is printed.
_PAIR_COVERAGE_WARN_THRESHOLD: float = 70.0

# Number of headwords written to the review file per language.
_REVIEW_SAMPLE_SIZE: int = 40

# Random seed for reproducible review samples.
_REVIEW_SEED: int = 42

# Maximum concepts shown per headword in the review file.
_REVIEW_MAX_CONCEPTS: int = 5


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


def _percentile(values: list[int], pct: float) -> float:
    """Return the *pct*-th percentile of a sorted list of integers.

    Uses the nearest-rank method.  Values must be non-empty.

    Args:
        values: Sorted list of integers.
        pct:    Percentile between 0 and 100.

    Returns:
        Float percentile value.
    """
    if not values:
        return 0.0
    idx = max(0, int(len(values) * pct / 100) - 1)
    return float(values[idx])


def _concept_distribution_report(conn: sqlite3.Connection) -> None:
    """Print concept-count distribution for all core lemma rows.

    Reports median, 90th percentile, rows with more than 20 concepts, and the
    top 10 rows by concept count.

    Args:
        conn: Open read-only connection to a pack_<lang>.db.
    """
    # Count concepts per core lemma row; include lemmas with zero concepts via LEFT JOIN.
    rows = conn.execute(
        """SELECT l.text, l.pos, l.id, COUNT(lc.concept_id) AS cnt
           FROM lemma l
           LEFT JOIN lemma_concept lc ON lc.lemma_id = l.id
           WHERE l.is_core = 1
           GROUP BY l.id
           ORDER BY cnt DESC"""
    ).fetchall()

    if not rows:
        print("  (no core lemmas)")
        return

    counts = sorted(r[3] for r in rows)
    median = _percentile(counts, 50)
    p90 = _percentile(counts, 90)
    over_20 = sum(1 for c in counts if c > 20)

    print(f"  Median concepts per row:   {median:.0f}")
    print(f"  90th percentile:           {p90:.0f}")
    print(f"  Rows with > 20 concepts:   {over_20:,} (should ideally be 0 after the fix)")
    print("  Top 10 rows by concept count:")
    for text, pos, _lid, cnt in rows[:10]:
        print(f"    {text} [{pos}]  {cnt} concepts")


def _inflected_core_report(conn: sqlite3.Connection) -> None:
    """Count core lemma rows whose text matches a form-of pattern.

    A simple heuristic: check whether the lemma has zero concept links and a
    non-NULL freq_rank, which is a symptom of an inflected form that slipped
    through.  The ideal target after Finding 1 is 0.

    In practice this reports lemma rows with no concept links in core, which
    is a proxy for form-of entries that were not filtered (since substantive
    lemmas always get concept links via build_base).

    Args:
        conn: Open read-only connection to a pack_<lang>.db.
    """
    # Core rows with no concept link: likely form-of entries that slipped through.
    n = conn.execute(
        """SELECT COUNT(*) FROM lemma l
           WHERE l.is_core = 1
             AND NOT EXISTS (SELECT 1 FROM lemma_concept lc WHERE lc.lemma_id = l.id)"""
    ).fetchone()[0]
    print(f"  Inflected-form rows in core (no concept link):  {n:,}  (target: 0)")


def _identical_concept_sets_report(conn: sqlite3.Connection) -> None:
    """Count headwords whose rows all share identical concept sets.

    A headword with two rows (noun + verb) having the same concepts is a sign
    of over-linking from Finding 3.  Result of zero is ideal.

    Args:
        conn: Open read-only connection to a pack_<lang>.db.
    """
    # Build a string representation of each row's concept set, grouped by headword.
    # For simplicity use GROUP_CONCAT which works across all SQLite versions.
    rows = conn.execute(
        """SELECT lower(l.text),
                  GROUP_CONCAT(lc.concept_id ORDER BY lc.concept_id) AS cset
           FROM lemma l
           JOIN lemma_concept lc ON lc.lemma_id = l.id
           WHERE l.is_core = 1
           GROUP BY l.id"""
    ).fetchall()

    # Map headword → set of distinct concept-set strings.
    hw_csets: dict[str, set[str]] = {}
    for hw, cset in rows:
        if cset:
            hw_csets.setdefault(hw, set()).add(cset)

    # Count headwords where all rows have the same concept set (only one distinct set).
    identical = sum(1 for csets in hw_csets.values() if len(csets) == 1)
    print(f"  Headwords with identical concept sets across rows:  {identical:,}")


def _example_translation_coverage(conn: sqlite3.Connection, langs: list[str]) -> None:
    """Print example translation coverage for core lemmas.

    For each language in *langs* reports what percentage of core lemmas that
    have an example sentence also have a translation for that language.

    Args:
        conn:  Open read-only connection to a pack_<lang>.db.
        langs: BCP-47 language codes to check coverage for.
    """
    # Total core lemmas that have at least one example sentence.
    total_with_ex = conn.execute(
        """SELECT COUNT(DISTINCT e.lemma_id) FROM example e
           JOIN lemma l ON l.id = e.lemma_id
           WHERE l.is_core = 1"""
    ).fetchone()[0]

    if not total_with_ex:
        print("  Example translation coverage: no core examples found.")
        return

    print("  Example translation coverage (core lemmas with examples):")
    for lang in langs:
        # Count how many examples have a translation in *lang*.
        with_trans = conn.execute(
            """SELECT COUNT(DISTINCT e.lemma_id)
               FROM example e
               JOIN lemma l ON l.id = e.lemma_id
               JOIN example_translation et ON et.example_id = e.id
               WHERE l.is_core = 1 AND et.lang = ?""",
            (lang,),
        ).fetchone()[0]
        pct = with_trans * 100.0 / total_with_ex
        print(f"    With {lang} translation:  {pct:.0f}%  ({with_trans:,} / {total_with_ex:,})")


def _pair_coverage_matrix(
    pack_conns: dict[str, sqlite3.Connection],
) -> list[str]:
    """Print a cross-language pair coverage matrix and return error strings.

    For each directed pair (src -> tgt) among all loaded packs reports:
      (a) % of src-core headwords with at least one translation in tgt (any word)
      (b) % of src-core headwords with at least one translation in tgt-core

    Returns a list of warning strings for pairs below _PAIR_COVERAGE_WARN_THRESHOLD.

    Args:
        pack_conns: {lang_code: open_connection} for each loaded pack.
    """
    print("Pair coverage matrix:")
    print("  (a) = % src-core headwords with any tgt word")
    print("  (b) = % src-core headwords with a tgt-CORE word")

    # Build per-language data structures once.
    # hw_concepts[lang] = {hw_lower: set(concept_ids)} for core headwords only.
    hw_concepts: dict[str, dict[str, set[int]]] = {}
    tgt_all_concepts: dict[str, set[int]] = {}
    tgt_core_concepts: dict[str, set[int]] = {}

    for lang, conn in pack_conns.items():
        # Map each core headword to its concept set.
        hw_map: dict[str, set[int]] = {}
        for text_lower, cid in conn.execute(
            """SELECT lower(l.text), lc.concept_id
               FROM lemma l JOIN lemma_concept lc ON lc.lemma_id = l.id
               WHERE l.is_core = 1"""
        ):
            hw_map.setdefault(text_lower, set()).add(cid)
        hw_concepts[lang] = hw_map

        # All concepts (any lemma).
        tgt_all_concepts[lang] = set(
            r[0] for r in conn.execute("SELECT DISTINCT concept_id FROM lemma_concept")
        )
        # Core-only concepts.
        tgt_core_concepts[lang] = set(
            r[0] for r in conn.execute(
                """SELECT DISTINCT lc.concept_id FROM lemma_concept lc
                   JOIN lemma l ON l.id = lc.lemma_id WHERE l.is_core = 1"""
            )
        )

    warnings: list[str] = []

    for src_lang in _PACK_LANGS:
        if src_lang not in hw_concepts:
            continue
        parts: list[str] = []
        for tgt_lang in _PACK_LANGS:
            if tgt_lang == src_lang or tgt_lang not in hw_concepts:
                continue
            src_hws = hw_concepts[src_lang]
            tgt_all = tgt_all_concepts[tgt_lang]
            tgt_core = tgt_core_concepts[tgt_lang]

            total_hw = len(src_hws)
            count_a = sum(1 for cids in src_hws.values() if cids & tgt_all)
            count_b = sum(1 for cids in src_hws.values() if cids & tgt_core)
            pct_a = count_a * 100.0 / max(total_hw, 1)
            pct_b = count_b * 100.0 / max(total_hw, 1)
            parts.append(f"  {src_lang}->{tgt_lang}: {pct_a:.0f}%a / {pct_b:.0f}%b")
            if pct_a < _PAIR_COVERAGE_WARN_THRESHOLD:
                warnings.append(
                    f"WARNING: {src_lang}->{tgt_lang} (a) {pct_a:.1f}% below "
                    f"{_PAIR_COVERAGE_WARN_THRESHOLD:.0f}%"
                )
        print("".join(parts))

    for w in warnings:
        print(f"  {w}")

    return warnings


def _write_core_top300(
    lang: str,
    pack_conn: sqlite3.Connection,
    out_dir: Path,
) -> None:
    """Write out/core_top300_<lang>.txt with the top-300 core headwords.

    Each line shows the best freq_rank for the headword, the headword string,
    all POS values (comma-separated), and the total concept count across rows.
    Sorted by best freq_rank ascending so rank-1 appears first.

    Args:
        lang:      BCP-47 language code.
        pack_conn: Open read-only connection to this language's pack.
        out_dir:   Directory where core_top300_<lang>.txt will be written.
    """
    rows = pack_conn.execute(
        """SELECT lower(l.text),
                  MIN(l.freq_rank),
                  GROUP_CONCAT(DISTINCT l.pos),
                  COUNT(DISTINCT lc.concept_id)
           FROM lemma l
           JOIN lemma_concept lc ON lc.lemma_id = l.id
           WHERE l.is_core = 1
           GROUP BY lower(l.text)
           ORDER BY MIN(l.freq_rank) ASC
           LIMIT 300"""
    ).fetchall()

    # Read build_id from the pack's meta table for traceability.
    meta_row = pack_conn.execute(
        "SELECT value FROM meta WHERE key = 'build_id'"
    ).fetchone()
    build_id = meta_row[0] if meta_row else "unknown"

    path = out_dir / f'core_top300_{lang}.txt'
    with path.open('w', encoding='utf-8') as fh:
        fh.write(f"build_id: {build_id}\n")
        fh.write(f"Core top 300 headwords: pack_{lang}.db\n")
        fh.write("=" * 70 + "\n\n")
        for hw, rank, pos_str, concept_cnt in rows:
            fh.write(f"  rank {rank:5}  {hw:<25s}  [{pos_str}]  concepts: {concept_cnt}\n")

    print(f"  Top-300 file written: {path}")


def _report_first_sense_heuristic(
    lang: str,
    pack_conn: sqlite3.Connection,
) -> None:
    """Print first-sense-primary heuristic stats stored in pack meta.

    build_pack writes three meta keys during the build:
      first_sense_heuristic_primary_total   — all first-sense-primary skips
      first_sense_heuristic_with_translations — those with secondary-sense
                                               translations
      first_sense_heuristic_samples          — comma-separated sample words

    These indicate how many entries were skipped where later senses could
    have contributed cross-language translations.

    Args:
        lang:      BCP-47 language code (for display only).
        pack_conn: Open read-only connection to the pack.
    """
    meta = dict(pack_conn.execute("SELECT key, value FROM meta").fetchall())
    total = meta.get('first_sense_heuristic_primary_total', 'n/a')
    with_trans = meta.get('first_sense_heuristic_with_translations', 'n/a')
    samples_raw = meta.get('first_sense_heuristic_samples', '')
    samples = samples_raw[:200] if samples_raw else '(none)'

    print(f"\nFirst-sense-primary heuristic (pack_{lang}.db):")
    print(f"  Entries caught by first-sense rule (not strict all-senses):  {total}")
    print(f"  Of those, with secondary senses that have translations:       {with_trans}")
    if samples_raw:
        print(f"  Samples (up to 30): {samples}")


def _write_review_file(
    lang: str,
    pack_conn: sqlite3.Connection,
    pack_conns: dict[str, sqlite3.Connection],
    base_conn: sqlite3.Connection,
    out_dir: Path,
) -> None:
    """Write a plain-text review file with 40 random core headwords.

    For each headword shows POS, up to 5 concepts with their glosses, and
    the translation text from each pack in {EN, DE, ES}.

    Args:
        lang:       The language being reviewed (source pack).
        pack_conn:  Open read-only connection to this language's pack.
        pack_conns: {lang_code: connection} for all loaded packs (for translations).
        base_conn:  Open read-only connection to base.db (for concept glosses).
        out_dir:    Directory where out/review_<lang>.txt will be written.
    """
    # Collect all distinct core headwords.
    headwords = pack_conn.execute(
        """SELECT DISTINCT lower(text) FROM lemma WHERE is_core = 1"""
    ).fetchall()
    headwords = [r[0] for r in headwords]

    # Pick 40 at random with a fixed seed for reproducibility.
    rng = random.Random(_REVIEW_SEED)
    sample = rng.sample(headwords, min(_REVIEW_SAMPLE_SIZE, len(headwords)))
    sample.sort()

    # Read build_id from the pack's meta table for traceability.
    meta_row = pack_conn.execute(
        "SELECT value FROM meta WHERE key = 'build_id'"
    ).fetchone()
    build_id = meta_row[0] if meta_row else "unknown"

    review_path = out_dir / f'review_{lang}.txt'
    with review_path.open('w', encoding='utf-8') as fh:
        fh.write(f"build_id: {build_id}\n")
        fh.write(f"Review sample for pack_{lang}.db — {len(sample)} core headwords\n")
        fh.write("=" * 70 + "\n\n")

        for hw in sample:
            # Fetch all rows for this headword (may be noun + verb etc.).
            lemma_rows = pack_conn.execute(
                "SELECT id, text, pos FROM lemma WHERE lower(text) = ? AND is_core = 1",
                (hw,),
            ).fetchall()

            for lemma_id, display_text, pos in lemma_rows:
                fh.write(f"=== {display_text} [{pos}] ===\n")

                # Fetch concept IDs for this row (up to _REVIEW_MAX_CONCEPTS).
                # concept table lives in base.db, not in the pack.
                concept_ids = pack_conn.execute(
                    """SELECT concept_id FROM lemma_concept
                       WHERE lemma_id = ?
                       ORDER BY sense_rank
                       LIMIT ?""",
                    (lemma_id, _REVIEW_MAX_CONCEPTS),
                ).fetchall()
                # Look up gloss and pos from base.db for each concept id.
                concepts = []
                for (cid,) in concept_ids:
                    row = base_conn.execute(
                        "SELECT id, gloss_en, pos FROM concept WHERE id = ?",
                        (cid,),
                    ).fetchone()
                    if row:
                        concepts.append(row)

                fh.write(f"  Concepts: {len(concepts)}\n")
                for concept_id, gloss_en, cpos in concepts:
                    fh.write(f"  {gloss_en} ({cpos})\n")

                    # Look up translations in each pack.
                    for tgt_lang, tgt_conn in pack_conns.items():
                        if tgt_lang == lang:
                            continue
                        # Find lemma text in target pack for this concept.
                        trans_row = tgt_conn.execute(
                            """SELECT l.text FROM lemma_concept lc
                               JOIN lemma l ON l.id = lc.lemma_id
                               WHERE lc.concept_id = ?
                               LIMIT 1""",
                            (concept_id,),
                        ).fetchone()
                        trans_text = trans_row[0] if trans_row else "(none)"
                        fh.write(f"    {tgt_lang.upper()}: {trans_text}\n")

                fh.write("\n")

    print(f"  Review file written: {review_path}")


def _write_category_quality_report(
    base_conn: sqlite3.Connection,
    pack_conns: dict[str, sqlite3.Connection],
    out_dir: Path,
) -> None:
    """Write out/category_quality.txt: category sizes, size-limit warnings,
    and coverage of the gold standard entries from curation/category_gold.csv.

    Size limit check: each category with >CATEGORY_SIZE_LIMIT fraction of all
    concepts is flagged.  Work and nature tend to be large; check and curate if
    they exceed the threshold.

    Gold coverage: for each gold entry (category, english_headword), look up
    whether the EN pack contains a core lemma for that headword and whether the
    corresponding concept(s) are assigned to the expected category.

    Args:
        base_conn:  Open read-only connection to base.db.
        pack_conns: {lang: connection} for all loaded packs.
        out_dir:    Directory for the output file and the curation folder.
    """
    from pipeline.category_mapper import CATEGORY_SIZE_LIMIT

    # --- Category sizes (concept counts per category) -------------------------

    total_concepts = base_conn.execute("SELECT COUNT(*) FROM concept").fetchone()[0]
    cat_rows = base_conn.execute(
        """SELECT c.key, c.sort_order,
                  COUNT(cc.concept_id) AS cnt
           FROM category c
           LEFT JOIN concept_category cc ON cc.category_id = c.id
           GROUP BY c.id
           ORDER BY c.sort_order"""
    ).fetchall()

    output_lines: list[str] = []
    output_lines.append("Category quality report")
    output_lines.append("=" * 70)
    output_lines.append(
        f"Total concepts in base.db: {total_concepts:,}  "
        f"(size limit flag: > {CATEGORY_SIZE_LIMIT * 100:.0f}% = "
        f"{int(CATEGORY_SIZE_LIMIT * total_concepts):,} concepts)"
    )
    output_lines.append("")
    output_lines.append(f"{'Category':<18} {'Concepts':>10} {'%Total':>8}  Status")
    output_lines.append("-" * 55)

    size_flags: list[str] = []
    for key, sort_order, cnt in cat_rows:
        pct = cnt * 100.0 / max(total_concepts, 1)
        flag = "LARGE" if pct > CATEGORY_SIZE_LIMIT * 100 else "ok"
        output_lines.append(f"  {key:<16} {cnt:>10,} {pct:>7.1f}%  {flag}")
        if flag == "LARGE":
            size_flags.append(f"  WARNING: {key} has {pct:.1f}% of concepts — review mapping rules")

    if size_flags:
        output_lines.append("")
        output_lines.extend(size_flags)

    # --- Pre-fetch concept_ids per category from base_conn (once, shared below) -
    # concept_category lives in base.db; pack DBs only have lemma/lemma_concept.
    # We fetch concept IDs per category here and load them into a TEMP table on
    # each pack connection so the join can run efficiently within one connection.
    cat_concept_ids: dict[str, list[int]] = {}
    for cat_key, _, cnt in cat_rows:
        if cnt == 0:
            cat_concept_ids[cat_key] = []
            continue
        ids = [row[0] for row in base_conn.execute(
            """SELECT cc.concept_id FROM concept_category cc
               JOIN category cat ON cat.id = cc.category_id
               WHERE cat.key = ?""",
            (cat_key,),
        ).fetchall()]
        cat_concept_ids[cat_key] = ids

    def _category_members(
        conn: sqlite3.Connection, cat_key: str, is_core_only: bool = True, limit: int = 40
    ) -> list[tuple[str, int]]:
        """Return (text, min_freq_rank) for core lemmas in the given category.

        Uses a TEMP table to pass concept IDs without hitting the SQLite 999-
        variable IN-clause limit.  TEMP tables are writable even on read-only
        main connections (they live in a separate temp file).

        Args:
            conn:         Pack connection.
            cat_key:      Category key string.
            is_core_only: When True, restrict to core lemmas only.
            limit:        Maximum rows to return.

        Returns:
            List of (lowercase_text, min_freq_rank) sorted by freq_rank ASC.
        """
        cids = cat_concept_ids.get(cat_key, [])
        if not cids:
            return []
        # Create/reset temp table for this category's concept IDs.
        conn.execute(
            "CREATE TEMP TABLE IF NOT EXISTS _cat_cids (cid INTEGER PRIMARY KEY)"
        )
        conn.execute("DELETE FROM _cat_cids")
        conn.executemany("INSERT OR IGNORE INTO _cat_cids(cid) VALUES (?)",
                         [(cid,) for cid in cids])
        core_clause = "AND l.is_core = 1" if is_core_only else ""
        return conn.execute(
            f"""SELECT DISTINCT lower(l.text), MIN(l.freq_rank)
                FROM lemma l
                JOIN lemma_concept lc ON lc.lemma_id = l.id
                JOIN _cat_cids t ON t.cid = lc.concept_id
                WHERE 1=1 {core_clause}
                GROUP BY lower(l.text)
                ORDER BY MIN(l.freq_rank) ASC
                LIMIT ?""",
            (limit,),
        ).fetchall()

    # --- First 40 core members of key categories (EN + DE) -------------------

    for lang in ('en', 'de'):
        if lang not in pack_conns:
            continue
        conn = pack_conns[lang]
        output_lines.append("")
        output_lines.append(f"First 40 core members per category ({lang.upper()}):")
        output_lines.append("-" * 55)
        for cat_key, _, cnt in cat_rows:
            members = _category_members(conn, cat_key, is_core_only=True, limit=40)
            if not members:
                continue
            words_str = ", ".join(w for w, _ in members)
            output_lines.append(f"  {cat_key} ({len(members)} shown): {words_str}")

    # --- Gold standard coverage (curation/category_gold.csv) -----------------

    gold_path = out_dir.parent / 'curation' / 'category_gold.csv'
    if gold_path.exists() and 'en' in pack_conns:
        en_conn = pack_conns['en']
        gold_entries: list[tuple[str, str]] = []
        for line in gold_path.read_text(encoding='utf-8').splitlines():
            line = line.strip()
            if not line or line.startswith('#'):
                continue
            parts = [p.strip() for p in line.split(',')]
            if len(parts) >= 2:
                gold_entries.append((parts[0], parts[1]))

        output_lines.append("")
        output_lines.append("Gold standard coverage (EN pack, all lemmas):")
        output_lines.append("-" * 55)

        # Group by category for a tidy report.
        from itertools import groupby
        gold_by_cat = {}
        for cat_key, hw in gold_entries:
            gold_by_cat.setdefault(cat_key, []).append(hw)

        total_gold = 0
        total_hit = 0
        for cat_key, hws in sorted(gold_by_cat.items()):
            hits = []
            misses = []
            cids = cat_concept_ids.get(cat_key, [])
            if not cids:
                # Category has no concepts at all — all gold entries miss.
                misses.extend(hws)
                total_gold += len(hws)
                pct = 0.0
                output_lines.append(
                    f"  {cat_key:<16}  0/{len(hws):<2}  ({pct:.0f}%)  "
                    f"miss: {', '.join(misses) if misses else '—'} (empty category)"
                )
                continue
            # Ensure temp table is populated for this category (may already be
            # set from the members loop above, but re-populate to be safe).
            en_conn.execute(
                "CREATE TEMP TABLE IF NOT EXISTS _cat_cids (cid INTEGER PRIMARY KEY)"
            )
            en_conn.execute("DELETE FROM _cat_cids")
            en_conn.executemany("INSERT OR IGNORE INTO _cat_cids(cid) VALUES (?)",
                                [(cid,) for cid in cids])
            for hw in hws:
                # Does EN pack have a core lemma for this word linked to the category?
                row = en_conn.execute(
                    # Gold words may be infrequent (outside core 3000) but still
                    # need the right category — check all lemmas, not just core.
                    """SELECT COUNT(*) FROM lemma l
                       JOIN lemma_concept lc ON lc.lemma_id = l.id
                       JOIN _cat_cids t ON t.cid = lc.concept_id
                       WHERE lower(l.text) = ?""",
                    (hw.lower(),),
                ).fetchone()[0]
                if row:
                    hits.append(hw)
                else:
                    misses.append(hw)
            pct = len(hits) * 100.0 / max(len(hws), 1)
            total_gold += len(hws)
            total_hit  += len(hits)
            output_lines.append(
                f"  {cat_key:<16} {len(hits):>2}/{len(hws):<2}  ({pct:.0f}%)  "
                f"miss: {', '.join(misses) if misses else '—'}"
            )

        overall_pct = total_hit * 100.0 / max(total_gold, 1)
        output_lines.append("")
        output_lines.append(
            f"  Overall gold precision: {total_hit}/{total_gold} ({overall_pct:.1f}%)"
        )
    else:
        output_lines.append("")
        output_lines.append("[SKIP] category_gold.csv not found or EN pack not loaded")

    # --- Write file and print summary to stdout ------------------------------

    report_path = out_dir / 'category_quality.txt'
    report_path.write_text('\n'.join(output_lines) + '\n', encoding='utf-8')
    print(f"  Category quality report written: {report_path}")

    # Print summary to stdout (sizes only, details are in the file).
    for key, _, cnt in cat_rows:
        pct = cnt * 100.0 / max(total_concepts, 1)
        flag = " <-- LARGE" if pct > CATEGORY_SIZE_LIMIT * 100 else ""
        print(f"  {key:<18} {cnt:>8,}  ({pct:.1f}%){flag}")


def run_validate(out_dir: Path) -> None:
    """Print a coverage report for all databases in *out_dir*.

    Reports are printed to stdout.  Exits with code 1 on the first
    referential integrity violation found.

    Args:
        out_dir: Directory containing base.db and pack_*.db files.
    """
    # Windows PowerShell and batch consoles commonly use cp1252, which cannot
    # encode Japanese, Korean, Chinese, Vietnamese, or Russian review text.
    # Configure UTF-8 for reporting so linguistic characters never abort validation.
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="backslashreplace")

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
    # base_conn stays open — needed later by _write_review_file for concept glosses.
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

        # Row counts for pack tables.
        for table in ('meta', 'lemma', 'lemma_concept', 'example',
                      'example_translation', 'form_index', 'lemma_relation'):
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

        # Orphan check: example_translation.example_id must exist in example.
        orphan_et = conn.execute(
            """SELECT COUNT(*) FROM example_translation et
               WHERE NOT EXISTS (SELECT 1 FROM example e WHERE e.id = et.example_id)"""
        ).fetchone()[0]
        if orphan_et:
            errors.append(
                f"pack_{lang}.db: {orphan_et} orphan rows in example_translation (bad example_id)"
            )

        # B11: form_index must not be empty for any language.
        fi_count = _count(conn, 'form_index')
        if fi_count == 0:
            errors.append(
                f"pack_{lang}.db: form_index is empty — inflected-form lookup will not work"
            )

        # What % of all concepts have a translation in this pack?
        concepts_covered = conn.execute(
            "SELECT COUNT(DISTINCT concept_id) FROM lemma_concept"
        ).fetchone()[0]
        pct_concepts = concepts_covered * 100.0 / max(total_concepts, 1)
        print(f"  concepts covered:          {concepts_covered:>10,}  "
              f"({pct_concepts:.1f}% of {total_concepts:,} total)")

        # --- Extended quality stats (Finding 5) ----------------------------

        print(f"\nConcept distribution per core lemma row (pack_{lang}.db):")
        _concept_distribution_report(conn)

        _inflected_core_report(conn)
        _identical_concept_sets_report(conn)

        print("\nExample translation coverage:")
        _example_translation_coverage(conn, _PACK_LANGS)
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

        # Pair coverage matrix using core lemmas only.
        print("=" * 60)
        pair_warnings = _pair_coverage_matrix(pack_conns)
        # pair_warnings are informational only (not added to errors list)
        print()

    # --- Orphan concept check ------------------------------------------------
    # A concept used by any DE/ES pack but not linked to ANY EN lemma is an
    # orphan: it means build_base created a concept from an entry that
    # build_pack.py skipped for EN.  This must not happen after the EntryFilter
    # is shared between both modules.
    print("=" * 60)
    print("Orphan concept check")
    print("=" * 60)
    if 'en' in pack_conns:
        en_concepts_all = set(
            r[0] for r in pack_conns['en'].execute(
                "SELECT DISTINCT concept_id FROM lemma_concept"
            )
        )
        for lang in ('de', 'es'):
            if lang not in pack_conns:
                continue
            lang_concepts = set(
                r[0] for r in pack_conns[lang].execute(
                    "SELECT DISTINCT concept_id FROM lemma_concept"
                )
            )
            orphans = lang_concepts - en_concepts_all
            if orphans:
                errors.append(
                    f"pack_{lang}.db: {len(orphans):,} concepts not linked by any EN lemma "
                    f"(orphans — build_base and build_pack filter must stay in sync)"
                )
                print(f"  pack_{lang}.db: FAIL — {len(orphans):,} orphan concepts")
            else:
                print(f"  pack_{lang}.db: OK — 0 orphan concepts")
    else:
        print("  [SKIP] pack_en.db not loaded, cannot check orphans")
    print()

    # --- First-sense-primary heuristic report --------------------------------

    print("=" * 60)
    print("First-sense-primary heuristic report")
    print("=" * 60)
    for lang, conn in pack_conns.items():
        _report_first_sense_heuristic(lang, conn)
    print()

    # --- Category quality report (size limit + gold coverage) ----------------

    print("=" * 60)
    print("Category quality report")
    print("=" * 60)
    _write_category_quality_report(base_conn, pack_conns, out_dir)
    print()

    # --- Write review files and top-300 lists --------------------------------

    print("=" * 60)
    print("Writing review files and core top-300 lists …")
    for lang, conn in pack_conns.items():
        _write_review_file(lang, conn, pack_conns, base_conn, out_dir)
        _write_core_top300(lang, conn, out_dir)
    print()

    for conn in pack_conns.values():
        conn.close()
    base_conn.close()

    # --- Summary ----------------------------------------------------------

    if errors:
        print("ERRORS FOUND:")
        for err in errors:
            print(f"  x {err}")
        sys.exit(1)
    else:
        print("All checks passed.")
