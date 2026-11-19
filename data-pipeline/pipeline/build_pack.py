"""Build pack_<lang>.db — a language-specific dictionary pack.

For each target language the pack contains:
  - lemma rows with text, sort key, search key, IPA, POS, gender, article
  - lemma_concept links (via pending_link table in base.db, per entry)
  - freq_rank and is_core flag (top 3000 headwords with concept links)
  - example sentences from Tatoeba with example_translation rows
  - FTS5 full-text search index

Data sources per language:
  - EN: kaikki_en.jsonl.gz (English Wiktionary)
  - DE: kaikki_en.jsonl.gz (German entries in English Wiktionary)
  - ES: kaikki_en.jsonl.gz (Spanish entries in English Wiktionary)

Finding 1: form-of entries (inflected forms) are excluded from lemma rows.
           Their frequency counts are rolled up into the target lemma.
Finding 2: is_core is set per headword (grouped by lower(text)), not per row.
Finding 3: concept links are looked up by (word_lower, pos, entry_idx) so that
           noun rows receive only noun concepts.
Finding 4: examples use the new TatoebaIndex.find_example signature and store
           translations in example_translation rows.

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
from pipeline.entry_filter import EntryFilter
from pipeline.form_of_detector import is_form_of, is_first_sense_primary
from pipeline.frequency_loader import load_frequency_file
from pipeline.normalizer import text_sort, text_unaccented
from pipeline.tatoeba_index import TatoebaIndex

# Number of distinct headwords marked is_core per language.
CORE_SIZE: int = 3000

# All languages are extracted from the single English Wiktextract dump.
# English Wiktionary contains headword entries for many languages
# (e.g. the page "Bank (German)" gives lang_code='de' with IPA and gender).
# The separate DE/ES Wiktionary dumps returned 404; see docs/DECISIONS.md.
_DUMP_FILE: dict[str, str] = {
    'en': 'kaikki_en.jsonl.gz',
    'de': 'kaikki_en.jsonl.gz',
    'es': 'kaikki_en.jsonl.gz',
    'fr': 'kaikki_en.jsonl.gz',
    'nl': 'kaikki_en.jsonl.gz',
    'it': 'kaikki_en.jsonl.gz',
}

# Frequency file for each language (hermitdave/FrequencyWords).
_FREQ_FILE: dict[str, str] = {
    'en': 'freq_en.txt',
    'de': 'freq_de.txt',
    'es': 'freq_es.txt',
    'fr': 'freq_fr.txt',
    'nl': 'freq_nl.txt',
    'it': 'freq_it.txt',
}

# Map language code to the article derived from each gender tag.
# Gender tags come from Wiktextract entry-level 'tags' field.
_GENDER_TO_ARTICLE: dict[str, dict[str, str]] = {
    'de': {'masculine': 'der', 'feminine': 'die', 'neuter': 'das'},
    'es': {'masculine': 'el', 'feminine': 'la'},
    'en': {},  # English has no grammatical articles stored per noun
    'fr': {'masculine': 'le', 'feminine': 'la'},
    'nl': {'masculine': 'de', 'feminine': 'de', 'neuter': 'het', 'common': 'de'},
    # Italian: article choice (il/lo/l'/la/i/gli/le) depends on phonological
    # context, not gender alone — not derivable from Wiktextract tags.
    # Store gender only; leave article NULL.  See DECISIONS.md.
    'it': {},
}

# Map long gender tag names to single-letter codes stored in lemma.gender.
_GENDER_CODE: dict[str, str] = {
    'masculine': 'm',
    'feminine': 'f',
    'neuter': 'n',
    'common': 'c',
}

# Content POS values that count toward the 3000 core headword limit.
# Non-content parts of speech (names, symbols, affixes, contractions,
# punctuation) are excluded so that core selection focuses on vocabulary words.
_CONTENT_POS: frozenset[str] = frozenset({
    'noun', 'verb', 'adj', 'adv', 'phrase', 'intj', 'pron',
    'prep', 'prep_phrase', 'proverb', 'num', 'conj', 'det',
    'particle', 'article', 'postp', 'adv_phrase',
})

# Log progress every N lemmas inserted.
_PROGRESS_INTERVAL: int = 5_000

# Sense tags that mark a sense as belonging to a restricted register.
# A core headword is excluded when EVERY sense across ALL its surviving entries
# carries at least one of these tags (Rule A2).  Colloquial and informal do NOT
# restrict core eligibility — only these five registers do.
_RESTRICTED_REGISTER_TAGS: frozenset[str] = frozenset({
    'obsolete', 'archaic', 'dialectal', 'nonstandard', 'internet',
})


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
        import re
        # Regex matches whole-word gender words in the expansion string.
        match = re.search(r'\b(masculine|feminine|neuter|common)\b', expansion, re.IGNORECASE)
        if match:
            tag = match.group(1).lower()
            code = _GENDER_CODE.get(tag)
            if code:
                article = article_map.get(tag)
                return code, article

    return None, None


def _load_core_exclusions(curation_dir: Path, lang_code: str) -> set[str]:
    """Load manual core-exclusion words for *lang_code* from core_exclusions.txt.

    The file lives at curation/core_exclusions.txt relative to the pipeline
    root.  Each non-comment, non-blank line must be tab-separated:
        word<TAB>lang<TAB>reason

    Only rows whose lang column matches *lang_code* are returned.

    Args:
        curation_dir: Directory containing core_exclusions.txt.
        lang_code:    BCP-47 code of the pack being built, e.g. 'en'.

    Returns:
        Lowercased set of headword strings to exclude from core.
    """
    path = curation_dir / 'core_exclusions.txt'
    if not path.exists():
        return set()
    result: set[str] = set()
    for raw_line in path.read_text(encoding='utf-8').splitlines():
        line = raw_line.strip()
        if not line or line.startswith('#'):
            continue
        parts = line.split('\t')
        if len(parts) >= 2 and parts[1].strip() == lang_code:
            word = parts[0].strip().lower()
            if word:
                result.add(word)
    return result


def _compute_apostrophe_exclusions(valid_entries: list[tuple[dict, int]]) -> set[str]:
    """Return headword strings that start or end with an apostrophe (Rule A1).

    Apostrophe-initial or -final headwords are contractions, clitics or
    fragments (e.g. 's, 't, 'm, 're, 'll, 've, 'd, l', d').  They must not
    be selected as core headwords regardless of frequency.

    Args:
        valid_entries: List of (entry_dict, entry_idx) from Pass 2.

    Returns:
        Lowercased set of headword strings to exclude from core.
    """
    excluded: set[str] = set()
    for entry, _ in valid_entries:
        w = entry.get('word', '').lower()
        if w and (w.startswith("'") or w.endswith("'")):
            excluded.add(w)
    return excluded


def _compute_restricted_headwords(valid_entries: list[tuple[dict, int]]) -> set[str]:
    """Return headwords where every sense across all entries is restricted (Rule A2).

    A headword is restricted when ALL senses of ALL its surviving (non-form-of)
    entries carry at least one tag from _RESTRICTED_REGISTER_TAGS (obsolete,
    archaic, dialectal, nonstandard, internet).  Senses tagged only as
    colloquial or informal are NOT restricted.

    Matching is performed against structured sense tags only — gloss text is
    not examined to avoid false positives (e.g. the word 'internet' has the
    string 'internet' in its glosses but its sense tags are not restricted).

    Args:
        valid_entries: List of (entry_dict, entry_idx) from Pass 2.

    Returns:
        Lowercased set of headword strings to exclude from core.
    """
    # Track per word whether we have found at least one unrestricted sense.
    # Initialise to False on first encounter; set True as soon as one clear
    # (un-restricted) sense is found so we can short-circuit remaining entries.
    word_has_unrestricted: dict[str, bool] = {}

    for entry, _ in valid_entries:
        w = entry.get('word', '').lower()
        if not w:
            continue
        if word_has_unrestricted.get(w, False):
            continue   # already found an unrestricted sense for this word

        if w not in word_has_unrestricted:
            word_has_unrestricted[w] = False

        for sense in entry.get('senses', []):
            sense_tags = set(sense.get('tags', []))
            if not (sense_tags & _RESTRICTED_REGISTER_TAGS):
                # This sense carries no restricted register tag.
                word_has_unrestricted[w] = True
                break

    return {w for w, has_unr in word_has_unrestricted.items() if not has_unr}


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


def _load_pending_links(
    base_conn: sqlite3.Connection,
    lang_code: str,
) -> dict[tuple[str, str, int], list[int]]:
    """Load all pending concept links for *lang_code* from base.db.

    Returns a dict keyed by (word_lower, pos, entry_idx) mapping to a list of
    concept IDs.  This granularity means noun rows in the pack will only receive
    noun concepts, and verb rows will only receive verb concepts.

    For DE/ES packs, entry_idx is always 0 for all translation targets because
    the target-language dump order is independent of the English dump order.

    Args:
        base_conn: Open read-only connection to base.db.
        lang_code: BCP-47 code, e.g. 'de'.

    Returns:
        Dict: {(word_lower, pos, entry_idx): [concept_id, ...]}
    """
    # Retrieve all pending links for the requested language with per-entry keys.
    cur = base_conn.execute(
        "SELECT word_lower, pos, entry_idx, concept_id FROM pending_link WHERE lang_code = ?",
        (lang_code,),
    )
    result: dict[tuple[str, str, int], list[int]] = {}
    for word_lower, pos, entry_idx, concept_id in cur:
        key = (word_lower, pos, entry_idx)
        result.setdefault(key, []).append(concept_id)
    return result


def _recompute_freq_ranks(
    raw_freq: dict[str, tuple[int, int]],
    form_of_map: dict[str, str],
    lemma_words: set[str] | None = None,
) -> dict[str, int]:
    """Adjust frequency counts for form-of words and return new rank mapping.

    For each form-of word found in the frequency list, its count is added to
    the target lemma's count.  Ranks are then recomputed from the adjusted
    counts (rank 1 = highest count).

    Args:
        raw_freq:     {word_lower: (rank, count)} from load_frequency_file.
        form_of_map:  {form_lower: target_lemma_lower} from is_form_of detection.
        lemma_words:  Set of word strings that have at least one non-form-of entry.
                      A word in this set keeps its freq_rank even if it also appears
                      in form_of_map (via a different POS entry).

    Returns:
        {word_lower: adjusted_rank} with ranks starting at 1 for form-of targets.
        Words not in raw_freq are absent from the returned dict.
    """
    # Default to empty set so callers that do not pass lemma_words still work.
    if lemma_words is None:
        lemma_words = set()

    # Build adjusted count dict starting from the raw counts.
    adjusted: dict[str, int] = {w: cnt for w, (_, cnt) in raw_freq.items()}

    # Roll up form-of counts into their target lemmas.
    for form_word, target_lemma in form_of_map.items():
        form_count = raw_freq.get(form_word, (0, 0))[1]
        if form_count and target_lemma in adjusted:
            adjusted[target_lemma] += form_count
        # Only remove words that have no real lemma entry of their own.
        # Words like 'banco' (also a noun) must keep their freq_rank.
        if form_word not in lemma_words:
            adjusted.pop(form_word, None)

    # Recompute ranks: sort descending by count, assign 1-based ranks.
    sorted_words = sorted(adjusted.items(), key=lambda kv: kv[1], reverse=True)
    return {word: rank for rank, (word, _) in enumerate(sorted_words, start=1)}


def run_build_pack(
    lang_code: str,
    raw_dir: Path,
    out_dir: Path,
    tatoeba: TatoebaIndex | None = None,
) -> None:
    """Build data-pipeline/out/pack_<lang>.db.

    Steps:
    1. Load frequency data and detect form-of entries to build adjusted ranks.
    2. Stream the language-specific Wiktextract dump; skip form-of entries and
       insert lemma rows.
    3. Load pending_link from base.db and insert lemma_concept rows per entry.
    4. Mark is_core = 1 for the top CORE_SIZE distinct headwords with concept links.
    5. Attach one Tatoeba example sentence per core lemma where available, and
       store translations in example_translation rows.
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

        # --- Step 1: load frequency data and build form-of map ---------------

        print(f"  Loading frequency file {freq_path.name} …")
        # raw_freq: {word_lower: (rank, count)}
        raw_freq = load_frequency_file(freq_path)
        print(f"  {len(raw_freq):,} words in frequency list.")

        # form_of_map populated during the streaming pass below.
        # Maps form_lower -> target_lemma_lower for entries that are purely
        # grammatical inflections with no substantive definition.
        form_of_map: dict[str, str] = {}

        # --- Step 2: stream Wiktextract dump (two-pass form-of detection) -----

        print(f"  Streaming {dump_path.name} to detect form-of entries …")

        # Pass 1: ingest every lang-filtered entry so EntryFilter has the
        # complete forms map before we decide which entries to skip.  This
        # mirrors the pre-scan in build_base.py and prevents the case where an
        # entry's word appears in a later entry's forms list but was already
        # evaluated by should_skip() with an incomplete map.
        ef = EntryFilter()
        for entry in _stream_jsonl_gz(dump_path):
            if entry.get('lang_code') != lang_code:
                continue
            ef.ingest(entry)

        # Pass 2: apply the now-complete filter and assign entry_idx.
        # Skipped entries do NOT consume an entry_idx slot — matching the
        # convention in build_base.py so the pending_link keys align exactly.
        form_of_count = 0
        entry_counters_pack: dict[tuple[str, str], int] = {}
        # Collect valid entries for the insertion loop below.
        valid_entries: list[tuple[dict, int]] = []  # (entry, entry_idx)

        # Track entries skipped by the first-sense-primary heuristic that also
        # have at least one secondary sense with translations.  Stored in pack
        # meta for the validate report (potential coverage-loss indicator).
        heuristic_primary_total = 0   # all first-sense-primary skips
        heuristic_with_trans: list[str] = []  # those with secondary translations

        for entry in _stream_jsonl_gz(dump_path):
            if entry.get('lang_code') != lang_code:
                continue
            word = entry.get('word', '').strip()
            pos = entry.get('pos', '').strip()
            if not word or not pos:
                continue

            skip, target = ef.should_skip(entry)
            if skip:
                if target:
                    form_of_map[word.lower()] = target
                form_of_count += 1

                # Check whether this skip was caused only by first-sense-primary.
                if is_first_sense_primary(entry):
                    heuristic_primary_total += 1
                    senses = entry.get('senses', [])
                    if any(s.get('translations', []) for s in senses[1:]):
                        heuristic_with_trans.append(word.lower())

                continue

            # Increment entry_idx AFTER the skip check so that skipped entries
            # do not advance the counter — keeping parity with build_base.py.
            entry_key = (word.lower(), pos)
            entry_idx = entry_counters_pack.get(entry_key, 0)
            entry_counters_pack[entry_key] = entry_idx + 1
            valid_entries.append((entry, entry_idx))

        print(f"  Excluded {form_of_count:,} entries (form-of gloss or forms-list rule).")

        # Merge forms-list-only entries into form_of_map for frequency rollup.
        # These are words the EntryFilter knows as pure inflected forms but that
        # were never encountered as headwords (so their target was not set above).
        for f_word, f_target in ef.fo_map.items():
            form_of_map.setdefault(f_word, f_target)

        # Build lemma_words from entries that survived the filter.
        lemma_words: set[str] = {e.get('word', '').lower() for e, _ in valid_entries}

        # Build the adjusted frequency map after collecting form_of_map.
        freq_map = _recompute_freq_ranks(raw_freq, form_of_map, lemma_words)

        # Count how many distinct lemmas received rolled-up frequency.
        rolled_up = sum(
            1 for form_word, target in form_of_map.items()
            if raw_freq.get(form_word, (0, 0))[1] and target in freq_map
        )
        print(f"  Rolled up frequency for {rolled_up:,} distinct lemmas "
              f"from {form_of_count:,} form-of entries.")

        # --- Step 2b: compute core exclusion sets (Rules A1, A2, manual) ------

        # Rule A1: headwords whose text starts or ends with an apostrophe.
        apostrophe_excl = _compute_apostrophe_exclusions(valid_entries)

        # Rule A2: headwords whose every sense across all entries carries a
        # restricted register tag.  Uses structured sense tags only.
        restricted_excl = _compute_restricted_headwords(valid_entries)

        # Manual exclusions from curation/core_exclusions.txt.
        curation_dir = raw_dir.parent / 'curation'
        manual_excl = _load_core_exclusions(curation_dir, lang_code)

        core_excluded: set[str] = apostrophe_excl | restricted_excl | manual_excl

        print(f"  Core exclusions: {len(apostrophe_excl)} apostrophe (Rule A1), "
              f"{len(restricted_excl)} restricted-register (Rule A2), "
              f"{len(manual_excl)} manual — {len(core_excluded)} total.")

        # Persist the exclusion set in a temporary table so the core CTE can
        # reference it without passing potentially thousands of SQL parameters.
        pack_conn.execute(
            "CREATE TEMP TABLE IF NOT EXISTS core_excl(hw TEXT PRIMARY KEY)"
        )
        if core_excluded:
            pack_conn.executemany(
                "INSERT OR IGNORE INTO core_excl VALUES (?)",
                [(w,) for w in core_excluded],
            )

        # --- Step 3: load pending concept links ------------------------------

        print(f"  Loading pending links for '{lang_code}' from base.db …")
        # pending_links: {(word_lower, pos, entry_idx): [concept_id, ...]}
        pending_links = _load_pending_links(base_conn, lang_code)
        print(f"  {len(pending_links):,} unique (word, pos, entry_idx) keys with concept links.")

        # --- Step 4: insert lemma rows and concept links ---------------------

        print(f"  Inserting {len(valid_entries):,} lemma rows …")
        lemma_count = 0
        linked_count = 0

        # Buffer (lemma_id, concept_id, sense_rank) for batch insert.
        lc_buffer: list[tuple[int, int, int]] = []

        for entry, entry_idx in valid_entries:
            word = entry.get('word', '').strip()
            pos = entry.get('pos', '').strip()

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

            # Look up concept links for this specific entry (word, pos, entry_idx).
            concept_ids = pending_links.get((word.lower(), pos, entry_idx), [])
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

        # --- Step 4b: drop lemma rows with no concept link --------------------------
        # Rows that carry zero concept links cannot be shown in the word-detail screen
        # and must not be counted toward the 3000 core headwords.
        print("  Removing lemma rows with no concept link …")
        no_concept_count = pack_conn.execute(
            """SELECT COUNT(*) FROM lemma
               WHERE NOT EXISTS (SELECT 1 FROM lemma_concept lc WHERE lc.lemma_id = lemma.id)"""
        ).fetchone()[0]
        pack_conn.execute(
            """DELETE FROM lemma
               WHERE NOT EXISTS (SELECT 1 FROM lemma_concept lc WHERE lc.lemma_id = lemma.id)"""
        )
        pack_conn.commit()
        remaining_lemmas = pack_conn.execute("SELECT COUNT(*) FROM lemma").fetchone()[0]
        print(f"  Dropped {no_concept_count:,} concept-less rows; {remaining_lemmas:,} remain.")

        # --- Step 5: mark is_core per headword -------------------------------

        print(f"  Marking top {CORE_SIZE:,} headwords as core …")

        # Build a dynamic placeholder list for content POS values.
        pos_placeholders = ','.join('?' * len(_CONTENT_POS))
        content_pos_list = list(_CONTENT_POS)

        # Step 5a: select the 3000 most frequent HEADWORDS (grouped by lower(text)).
        # A headword qualifies only if it has at least one content-POS row with a
        # concept link.  Take the minimum freq_rank (best rank) across all
        # content-POS rows of that headword; NULLs sort last.
        # Headwords in core_excl (Rules A1, A2, manual) are excluded before
        # the LIMIT so they never displace genuine vocabulary words.
        # Step 5b: mark every row of those headwords (including non-content POS rows).
        cur.execute(
            f"""UPDATE lemma SET is_core = 1
                WHERE lower(text) IN (
                    -- CTE: find the 3000 most frequent eligible headword strings
                    WITH core_headwords AS (
                        SELECT lower(l.text) AS hw
                        FROM lemma l
                        JOIN lemma_concept lc ON lc.lemma_id = l.id
                        WHERE l.pos IN ({pos_placeholders})
                          AND l.freq_rank IS NOT NULL
                          AND lower(l.text) NOT IN (SELECT hw FROM core_excl)
                        GROUP BY lower(l.text)
                        ORDER BY MIN(l.freq_rank) ASC
                        LIMIT {CORE_SIZE}
                    )
                    SELECT hw FROM core_headwords
                )""",
            content_pos_list,
        )
        core_rows = cur.rowcount

        # Count distinct headwords marked core.
        core_hw_count = pack_conn.execute(
            "SELECT COUNT(DISTINCT lower(text)) FROM lemma WHERE is_core = 1"
        ).fetchone()[0]

        # Find the maximum freq_rank among core headwords (using the best rank per hw).
        max_core_rank = pack_conn.execute(
            """SELECT MAX(min_rank) FROM (
                   SELECT MIN(freq_rank) AS min_rank
                   FROM lemma
                   WHERE is_core = 1 AND freq_rank IS NOT NULL
                   GROUP BY lower(text)
               )"""
        ).fetchone()[0]

        # Verify "bank" is marked core (should be for EN pack).
        bank_core = pack_conn.execute(
            "SELECT MAX(is_core) FROM lemma WHERE lower(text) = 'bank'"
        ).fetchone()[0]

        pack_conn.commit()
        print(f"  Marked {core_hw_count:,} distinct headwords as core ({core_rows:,} total rows).")
        print(f"  Max freq_rank of core headwords: {max_core_rank}.")
        print(f"  bank is_core: {bank_core}.")

        # --- Step 5 measurement: potential form-lookup table size -------------------
        # Count raw form rows from forms lists of core lemma entries.  This gives the
        # upper-bound size of a future lemma_form search table (not created yet).
        core_words_set: set[str] = set(
            r[0].lower()
            for r in pack_conn.execute("SELECT DISTINCT lower(text) FROM lemma WHERE is_core=1")
        )
        form_row_estimate = sum(
            len([f for f in entry.get('forms', []) if f.get('form', '').strip()])
            for entry, _ in valid_entries
            if entry.get('word', '').lower() in core_words_set
        )
        print(f"  Form-table estimate (core entries, raw): {form_row_estimate:,} rows.")

        # --- Step 6: example sentences from Tatoeba --------------------------

        # Load Tatoeba if the caller did not supply a pre-loaded instance.
        if tatoeba is None:
            tatoeba = TatoebaIndex()
            sentences_path = raw_dir / 'tatoeba_sentences.csv'
            links_path = raw_dir / 'tatoeba_links.csv'
            if sentences_path.exists() and links_path.exists():
                tatoeba.load(sentences_path, links_path,
                             [lang_code, 'en', 'de', 'es', 'fr', 'nl', 'it'])
            else:
                print("  Tatoeba files not found — skipping example sentences.")
                tatoeba = None

        if tatoeba is not None:
            print("  Attaching example sentences …")
            ex_buffer: list[tuple] = []
            # Buffer for (example_id placeholder, lang, text, source_id).
            # We use two separate inserts: one for example, one for example_translation.
            cur2 = pack_conn.cursor()
            # Iterate only core lemmas to keep example attachment fast.
            cur2.execute(
                "SELECT id, text, text_unaccented FROM lemma WHERE is_core = 1"
            )
            rows = cur2.fetchall()
            ex_count = 0
            for lemma_id, lemma_text, t_unaccented in rows:
                result = tatoeba.find_example(lang_code, lemma_text, t_unaccented)
                if result:
                    sent_text, translations, source_id, author = result
                    # Insert the example row (author is NULL pending sentences_detailed).
                    cur2.execute(
                        """INSERT INTO example
                           (lemma_id, concept_id, text, source, source_id, author)
                           VALUES (?, ?, ?, ?, ?, ?)""",
                        (lemma_id, None, sent_text, 'tatoeba', source_id, author),
                    )
                    example_id = cur2.lastrowid
                    ex_count += 1

                    # Insert one example_translation row per available language.
                    for trans_lang, trans_text in translations.items():
                        cur2.execute(
                            """INSERT OR IGNORE INTO example_translation
                               (example_id, lang, text, source_id)
                               VALUES (?, ?, ?, ?)""",
                            (example_id, trans_lang, trans_text, None),
                        )

            pack_conn.commit()
            print(f"  {ex_count:,} example sentences attached "
                  f"({ex_count/max(CORE_SIZE,1)*100:.1f}% of core).")

        # --- Step 7: rebuild FTS index ----------------------------------------

        print("  Rebuilding FTS index …")
        populate_fts(pack_conn)
        print("  FTS index ready.")

        # --- Step 8: store first-sense-primary heuristic stats in meta --------
        # validate.py reads these to report potential secondary-sense coverage
        # loss caused by the first-sense-primary heuristic.
        heuristic_samples = ','.join(sorted(set(heuristic_with_trans))[:30])
        cur.executemany(
            "INSERT OR IGNORE INTO meta(key, value) VALUES (?, ?)",
            [
                ('first_sense_heuristic_primary_total', str(heuristic_primary_total)),
                ('first_sense_heuristic_with_translations',
                 str(len(heuristic_with_trans))),
                ('first_sense_heuristic_samples', heuristic_samples),
            ],
        )
        pack_conn.commit()
        print(f"  First-sense-primary heuristic: {heuristic_primary_total} entries "
              f"total, {len(heuristic_with_trans)} with secondary-sense translations.")

        # --- Step 9: compact the database -----------------------------------
        # VACUUM reclaims space from deleted rows (concept-less rows, dropped
        # duplicates) and rewrites the file into a minimal contiguous layout.
        # Must run after all commits and before close.
        print("  Compacting database …")
        pack_conn.execute("VACUUM")
        size_mb = pack_path.stat().st_size / 1024 / 1024
        print(f"  Compacted. Final size: {size_mb:.1f} MB")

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
            # Insert lemma-to-concept links; ignore duplicates.
            """INSERT OR IGNORE INTO lemma_concept(lemma_id, concept_id, sense_rank)
               VALUES (?, ?, ?)""",
            lc_buffer,
        )
