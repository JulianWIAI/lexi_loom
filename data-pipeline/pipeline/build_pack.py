"""Build pack_<lang>.db — a language-specific dictionary pack.

For each target language the pack contains:
  - lemma rows with text, sort key, search key, IPA, POS, gender, article
  - lemma_concept links (via pending_link table in base.db)
  - freq_rank and is_core flag (top 3000 lemmas with concept links)
  - example sentences from Tatoeba (one per lemma where available)
  - FTS5 full-text search index

Data sources per language:
  - EN: kaikki_en.jsonl.gz (English Wiktionary)
  - DE: kaikki_de.jsonl.gz (German Wiktionary)
  - ES: kaikki_es.jsonl.gz (Spanish Wiktionary)

Architecture position: cli.py → build_pack.py → data-pipeline/out/pack_<lang>.db
"""

from __future__ import annotations

import gzip
import json
import sqlite3
import sys
from datetime import datetime, timezone
from pathlib import Path

from pipeline.db_schema import SCHEMA_VERSION, create_pack_db, populate_fts
from pipeline.frequency_loader import load_frequency_file
from pipeline.normalizer import text_sort, text_unaccented
from pipeline.tatoeba_index import TatoebaIndex

# Number of lemmas marked is_core per language (most frequent with concept link).
CORE_SIZE: int = 3000

# All languages are extracted from the single English Wiktextract dump.
# English Wiktionary contains headword entries for many languages
# (e.g. the page "Bank (German)" gives lang_code='de' with IPA and gender).
# The separate DE/ES Wiktionary dumps returned 404; see docs/DECISIONS.md.
_DUMP_FILE: dict[str, str] = {
    'en': 'kaikki_en.jsonl.gz',
    'de': 'kaikki_en.jsonl.gz',
    'es': 'kaikki_en.jsonl.gz',
}

# Frequency file for each language (hermitdave/FrequencyWords).
_FREQ_FILE: dict[str, str] = {
    'en': 'freq_en.txt',
    'de': 'freq_de.txt',
    'es': 'freq_es.txt',
}

# Map language code to the article derived from each gender tag.
# Gender tags come from Wiktextract entry-level 'tags' field.
_GENDER_TO_ARTICLE: dict[str, dict[str, str]] = {
    'de': {'masculine': 'der', 'feminine': 'die', 'neuter': 'das'},
    'es': {'masculine': 'el', 'feminine': 'la'},
    'en': {},  # English has no grammatical articles stored per noun
    'fr': {'masculine': 'le', 'feminine': 'la'},
    'nl': {'masculine': 'de', 'feminine': 'de', 'neuter': 'het', 'common': 'de'},
    'it': {'masculine': 'il', 'feminine': 'la'},
}

# Map long gender tag names to single-letter codes stored in lemma.gender.
_GENDER_CODE: dict[str, str] = {
    'masculine': 'm',
    'feminine': 'f',
    'neuter': 'n',
    'common': 'c',
}

# Log progress every N lemmas inserted.
_PROGRESS_INTERVAL: int = 5_000


def _extract_ipa(entry: dict) -> str | None:
    """Return the first IPA pronunciation found in a Wiktextract entry.

    Args:
        entry: Parsed Wiktextract JSON object.

    Returns:
        IPA string or None.
    """
    for sound in entry.get('sounds', []):
        ipa = sound.get('ipa')
        if ipa:
            return ipa
    return None


def _extract_gender(entry: dict) -> tuple[str | None, str | None]:
    """Return (gender_code, article) from a Wiktextract entry.

    Looks for gender tags at the top-level 'tags' list first, then in the
    head_templates expansion string as a fallback for entries where the
    parser did not promote tags.

    Args:
        entry: Parsed Wiktextract JSON object.

    Returns:
        Tuple of (gender_code, article) where both may be None.
        gender_code is one of 'm', 'f', 'n', 'c'; article is e.g. 'der'.
    """
    lang = entry.get('lang_code', '')
    article_map = _GENDER_TO_ARTICLE.get(lang, {})

    # Primary source: top-level 'tags' list.
    for tag in entry.get('tags', []):
        code = _GENDER_CODE.get(tag)
        if code:
            article = article_map.get(tag)
            return code, article

    # Fallback: scan head_templates expansion for gender markers.
    # E.g. "Bank f" or "Haus n" in German head template expansions.
    for tmpl in entry.get('head_templates', []):
        expansion: str = tmpl.get('expansion', '')
        # German gender markers: ' m', ' f', ' n' at end of word or before comma.
        # Regex is explained: space + gender-letter + (end-of-string or comma/space).
        import re
        match = re.search(r'\b(masculine|feminine|neuter|common)\b', expansion, re.IGNORECASE)
        if match:
            tag = match.group(1).lower()
            code = _GENDER_CODE.get(tag)
            if code:
                article = article_map.get(tag)
                return code, article

    return None, None


def _stream_jsonl_gz(path: Path):
    """Yield parsed JSON objects from a gzip-compressed JSONL file.

    Skips blank lines and malformed JSON (e.g. from an interrupted download).

    Args:
        path: Path to a .jsonl.gz file.

    Yields:
        Parsed dict objects.
    """
    with gzip.open(path, 'rt', encoding='utf-8', errors='replace') as fh:
        try:
            for line in fh:
                line = line.strip()
                if not line:
                    continue
                try:
                    yield json.loads(line)
                except json.JSONDecodeError:
                    continue
        except (gzip.BadGzipFile, EOFError, OSError) as exc:
            print(f"\n  Warning: gzip ended with {exc}; data up to this point is usable.",
                  file=sys.stderr)


def _load_pending_links(base_conn: sqlite3.Connection, lang_code: str) -> dict[str, list[int]]:
    """Load all pending concept links for *lang_code* from base.db.

    Returns a dict mapping lowercase lemma text to a list of concept IDs.
    One lemma may map to multiple concepts (polysemy).

    Args:
        base_conn: Open read-only connection to base.db.
        lang_code: BCP-47 code, e.g. 'de'.

    Returns:
        Dict: {word_lower: [concept_id, ...]}
    """
    # This query retrieves all translation targets recorded during build_base
    # for the requested language.
    cur = base_conn.execute(
        "SELECT word_lower, concept_id FROM pending_link WHERE lang_code = ?",
        (lang_code,),
    )
    result: dict[str, list[int]] = {}
    for word_lower, concept_id in cur:
        result.setdefault(word_lower, []).append(concept_id)
    return result


def run_build_pack(
    lang_code: str,
    raw_dir: Path,
    out_dir: Path,
    tatoeba: TatoebaIndex | None = None,
) -> None:
    """Build data-pipeline/out/pack_<lang>.db.

    Steps:
    1. Stream the language-specific Wiktextract dump and insert lemma rows.
    2. Load pending_link from base.db and insert lemma_concept rows.
    3. Set freq_rank from the hermitdave frequency list.
    4. Mark is_core = 1 for the top CORE_SIZE lemmas with concept links.
    5. Attach one Tatoeba example sentence per lemma where available.
    6. Rebuild the FTS5 lemma_fts index.

    Args:
        lang_code: BCP-47 language code, e.g. 'en', 'de', 'es'.
        raw_dir:   Directory containing Wiktextract dumps, freq files.
        out_dir:   Directory where pack_<lang>.db will be written.
        tatoeba:   Pre-loaded TatoebaIndex (shared across language builds to
                   avoid loading sentences.csv multiple times). If None, a new
                   TatoebaIndex is loaded automatically.

    Raises:
        ValueError:        If lang_code is not supported.
        FileNotFoundError: If required raw files are missing.
    """
    if lang_code not in _DUMP_FILE:
        raise ValueError(
            f"Unsupported language: {lang_code!r}. "
            f"Supported: {sorted(_DUMP_FILE)}"
        )

    dump_path = raw_dir / _DUMP_FILE[lang_code]
    freq_path = raw_dir / _FREQ_FILE[lang_code]
    base_path = out_dir / 'base.db'

    for p in (dump_path, freq_path, base_path):
        if not p.exists():
            raise FileNotFoundError(
                f"Required file not found: {p}\n"
                "Run 'python main.py fetch' and 'python main.py build-base' first."
            )

    out_dir.mkdir(parents=True, exist_ok=True)
    pack_path = out_dir / f'pack_{lang_code}.db'

    if pack_path.exists():
        pack_path.unlink()
        print(f"Removed stale {pack_path}")

    print(f"Building {pack_path} …")

    # --- Open databases ---------------------------------------------------

    # base.db is opened read-only via URI to prevent accidental writes.
    base_conn = sqlite3.connect(f"file:{base_path}?mode=ro", uri=True)
    pack_conn = sqlite3.connect(pack_path)

    try:
        create_pack_db(pack_conn)
        cur = pack_conn.cursor()

        build_date = datetime.now(timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ')
        # Write pack metadata.
        cur.executemany(
            "INSERT INTO meta(key, value) VALUES (?, ?)",
            [
                ("lang", lang_code),
                ("schema_version", SCHEMA_VERSION),
                ("mode", "full"),
                ("build_date", build_date),
                ("sources", f"kaikki_{lang_code}.jsonl.gz; tatoeba; freq_{lang_code}.txt"),
            ],
        )

        # --- Step 1: load pending concept links ----------------------------

        print(f"  Loading pending links for '{lang_code}' from base.db …")
        # pending_links: {word_lower: [concept_id, ...]}
        pending_links = _load_pending_links(base_conn, lang_code)
        print(f"  {len(pending_links):,} unique lemma strings with concept links.")

        # --- Step 2: load frequency ranks ----------------------------------

        print(f"  Loading frequency file {freq_path.name} …")
        freq_map = load_frequency_file(freq_path)
        print(f"  {len(freq_map):,} words in frequency list.")

        # --- Step 3: stream Wiktextract dump and insert lemmas -------------

        print(f"  Streaming {dump_path.name} …")
        lemma_count = 0
        linked_count = 0

        # Buffer (lemma_id, concept_id, sense_rank) for batch insert.
        lc_buffer: list[tuple[int, int, int]] = []

        for entry in _stream_jsonl_gz(dump_path):
            # Filter to the target language only.
            if entry.get('lang_code') != lang_code:
                continue
            word = entry.get('word', '').strip()
            pos = entry.get('pos', '').strip()
            if not word or not pos:
                continue

            ipa = _extract_ipa(entry)
            gender_code, article = _extract_gender(entry)
            freq_rank = freq_map.get(word.lower())

            # Compute sort and search keys.
            t_sort = text_sort(word, lang_code)
            t_unaccented = text_unaccented(word)

            # Insert the lemma row (is_core set later after all lemmas loaded).
            cur.execute(
                """INSERT INTO lemma
                   (text, text_sort, text_unaccented, reading, romaji,
                    ipa, pos, gender, article, freq_rank, is_core)
                   VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0)""",
                (word, t_sort, t_unaccented, None, None,
                 ipa, pos, gender_code, article, freq_rank),
            )
            lemma_id = cur.lastrowid
            lemma_count += 1

            # Look up concept links for this lemma.
            concept_ids = pending_links.get(word.lower(), [])
            for rank, cid in enumerate(concept_ids, start=1):
                lc_buffer.append((lemma_id, cid, rank))
                linked_count += 1

            if lemma_count % _PROGRESS_INTERVAL == 0:
                # Batch insert concept links.
                _flush_lc(cur, lc_buffer)
                lc_buffer.clear()
                pack_conn.commit()
                print(f"  {lemma_count:,} lemmas, {linked_count:,} concept links …",
                      end='\r', flush=True)

        _flush_lc(cur, lc_buffer)
        pack_conn.commit()
        print(f"\n  Inserted {lemma_count:,} lemmas, "
              f"{linked_count:,} concept links ({linked_count/max(lemma_count,1)*100:.1f}% linked).")

        # --- Step 4: mark is_core -----------------------------------------

        print(f"  Marking top {CORE_SIZE:,} linked lemmas as core …")
        # Select the CORE_SIZE lemmas that have a concept link, ordered by
        # frequency rank (ascending: rank 1 = most frequent).  Lemmas with
        # NULL freq_rank sort after those with a numeric rank.
        cur.execute(
            f"""UPDATE lemma SET is_core = 1
                WHERE id IN (
                    SELECT DISTINCT l.id
                    FROM lemma l
                    JOIN lemma_concept lc ON lc.lemma_id = l.id
                    ORDER BY l.freq_rank ASC NULLS LAST
                    LIMIT {CORE_SIZE}
                )"""
        )
        core_marked = cur.rowcount
        pack_conn.commit()
        print(f"  {core_marked:,} lemmas marked is_core = 1.")

        # --- Step 5: example sentences from Tatoeba -----------------------

        # Load Tatoeba if the caller did not supply a pre-loaded instance.
        if tatoeba is None:
            tatoeba = TatoebaIndex()
            sentences_path = raw_dir / 'tatoeba_sentences.csv'
            links_path = raw_dir / 'tatoeba_links.csv'
            if sentences_path.exists() and links_path.exists():
                tatoeba.load(sentences_path, links_path, [lang_code, 'en'])
            else:
                print("  Tatoeba files not found — skipping example sentences.")
                tatoeba = None

        if tatoeba is not None:
            print("  Attaching example sentences …")
            ex_buffer: list[tuple] = []
            cur2 = pack_conn.cursor()
            # Iterate only core lemmas to keep example attachment fast.
            cur2.execute(
                "SELECT id, text_unaccented FROM lemma WHERE is_core = 1"
            )
            rows = cur2.fetchall()
            ex_count = 0
            for lemma_id, t_unaccented in rows:
                result = tatoeba.find_example(lang_code, t_unaccented)
                if result:
                    text, translation_en, source_id = result
                    ex_buffer.append(
                        (lemma_id, None, text, translation_en, 'tatoeba', source_id)
                    )
                    ex_count += 1

            cur2.executemany(
                """INSERT INTO example
                   (lemma_id, concept_id, text, translation_en, source, source_id)
                   VALUES (?, ?, ?, ?, ?, ?)""",
                ex_buffer,
            )
            pack_conn.commit()
            print(f"  {ex_count:,} example sentences attached "
                  f"({ex_count/max(CORE_SIZE,1)*100:.1f}% of core).")

        # --- Step 6: rebuild FTS index ------------------------------------

        print("  Rebuilding FTS index …")
        populate_fts(pack_conn)
        print("  FTS index ready.")

    finally:
        base_conn.close()
        pack_conn.close()

    print(f"pack_{lang_code}.db written to {pack_path}")


def _flush_lc(
    cur: sqlite3.Cursor,
    lc_buffer: list[tuple[int, int, int]],
) -> None:
    """Batch-insert lemma_concept rows.

    Uses INSERT OR IGNORE to handle rare duplicate (lemma_id, concept_id) pairs
    arising from two Wiktextract entries with the same headword and POS.

    Args:
        cur:       SQLite cursor on the pack database.
        lc_buffer: List of (lemma_id, concept_id, sense_rank) tuples.
    """
    if lc_buffer:
        cur.executemany(
            """INSERT OR IGNORE INTO lemma_concept(lemma_id, concept_id, sense_rank)
               VALUES (?, ?, ?)""",
            lc_buffer,
        )
