"""Build pack_<lang>.db — a language-specific dictionary pack.

For each target language the pack contains:
  - lemma rows with text, sort key, search key, IPA, POS, gender, article
  - lemma_concept links (via pending_link table in base.db, per entry)
  - freq_rank and is_core flag (top 3000 headwords with concept links)
  - example sentences from Tatoeba with example_translation rows
  - form_index rows for inflected-form lookup of core lemmas
  - lemma_relation rows for synonym and antonym links
  - FTS5 full-text search index

Data sources per language:
  - EN: kaikki_en.jsonl.gz (English Wiktionary)
  - DE: kaikki_en.jsonl.gz (German entries in English Wiktionary)
  - ES: kaikki_en.jsonl.gz (Spanish entries in English Wiktionary)

Finding 1: form-of entries (inflected forms) are excluded from lemma rows.
           Their frequency counts are rolled up into the target lemma.
Finding 2: is_core is set per headword (grouped by lower(text)), not per row.
Finding 3: concept links are looked up by (word_lower, pos, entry_key) so that
           noun rows receive only noun concepts.
Finding 4: examples use the new TatoebaIndex.find_example signature and store
           translations in example_translation rows.
Finding 5 (R5b): form_of_map is multi-valued; winner per form is selected by
           U score so that erano→essere wins over erano→sonare etc.
Finding 6 (R5b): stable entry_key (hash of word+pos+first_gloss) replaces the
           ordinal entry_idx to prevent concept-shift bugs after form-of changes.

Architecture position: cli.py → build_pack.py → data-pipeline/out/pack_<lang>.db
"""

from __future__ import annotations

import csv
import gzip
import json
import sqlite3
import sys
import time
import uuid
from datetime import datetime, timezone
from pathlib import Path

from pipeline.db_schema import SCHEMA_VERSION, create_pack_db, populate_fts
from pipeline.entry_filter import EntryFilter
from pipeline.entry_utils import stable_entry_key
from pipeline.form_of_detector import is_form_of, is_first_sense_primary
from pipeline.frequency_loader import load_frequency_file
from pipeline.normalizer import text_sort, text_unaccented
from pipeline.romaji_converter import extract_reading, extract_romaji
from pipeline.script_romanizer import (
    extract_reading as extract_script_reading,
    extract_romanization as extract_script_romanization,
)
from pipeline.tatoeba_index import TatoebaIndex

# Number of distinct headwords marked is_core per language.
CORE_SIZE: int = 3000

# Minimum share of a form-word's count that a parent must demonstrate via its
# own unambiguous evidence (own raw count + unambiguous form counts) before it
# receives rollup credit from an ambiguous form-word (one that also has an
# independent headword).  Set to 10 % — a parent that "owns" less than 10 % of
# the disputed form's mass is likely not the dominant sense.
FREQ_ROLLUP_MIN_OWN_SHARE: float = 0.10

# When an ambiguous form IS credited to a parent, the independent headword's
# adjusted count is capped at max(U(indep), CAP_FLOOR * form_count) to prevent
# double-counting (both parent and independent headword accumulating the same mass).
AMBIG_INDEP_CAP_FLOOR: float = 0.02

# R8-specific cap floor: used when a word is BOTH an independent headword AND a
# form-of key (e.g. FR "est" = noun "east" + form of "être").  Its raw frequency
# is overwhelmingly from the verb conjugation, so the cap must be much tighter
# than the general floor to push it below rank 300.  At 0.5%, "est" drops from
# rank ~1 (inflated) to rank ~400, well outside the core top-300.
R8_INDEP_CAP_FLOOR: float = 0.005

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
    'ja': 'kaikki_en.jsonl.gz',
    'zh': 'kaikki_en.jsonl.gz',
    'ko': 'kaikki_en.jsonl.gz',
    'vi': 'kaikki_en.jsonl.gz',
    'ru': 'kaikki_en.jsonl.gz',
}

# Frequency file for each language (hermitdave/FrequencyWords).
_FREQ_FILE: dict[str, str] = {
    'en': 'freq_en.txt',
    'de': 'freq_de.txt',
    'es': 'freq_es.txt',
    'fr': 'freq_fr.txt',
    'nl': 'freq_nl.txt',
    'it': 'freq_it.txt',
    # Japanese: OpenSubtitles-based, pre-segmented by MeCab (hermitdave 2016).
    # Top entries are single-kana particles; usable at the word level after
    # those are filtered by entry-level POS/content checks.
    'ja': 'freq_ja.txt',
    'zh': 'freq_zh_cn.txt',
    'ko': 'freq_ko.txt',
    'vi': 'freq_vi.txt',
    'ru': 'freq_ru.txt',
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
    # Japanese: no grammatical gender or articles.
    'ja': {},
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


def _compute_apostrophe_exclusions(valid_entries: list[tuple[dict, str]]) -> set[str]:
    """Return headword strings that start or end with an apostrophe (Rule A1).

    Apostrophe-initial or -final headwords are contractions, clitics or
    fragments (e.g. 's, 't, 'm, 're, 'll, 've, 'd, l', d').  They must not
    be selected as core headwords regardless of frequency.

    Args:
        valid_entries: List of (entry_dict, entry_key) from Pass 2.

    Returns:
        Lowercased set of headword strings to exclude from core.
    """
    excluded: set[str] = set()
    for entry, _ in valid_entries:
        w = entry.get('word', '').lower()
        if w and (w.startswith("'") or w.endswith("'")):
            excluded.add(w)
    return excluded


def _compute_restricted_headwords(valid_entries: list[tuple[dict, str]]) -> set[str]:
    """Return headwords where every sense across all entries is restricted (Rule A2).

    A headword is restricted when ALL senses of ALL its surviving (non-form-of)
    entries carry at least one tag from _RESTRICTED_REGISTER_TAGS (obsolete,
    archaic, dialectal, nonstandard, internet).  Senses tagged only as
    colloquial or informal are NOT restricted.

    Matching is performed against structured sense tags only — gloss text is
    not examined to avoid false positives (e.g. the word 'internet' has the
    string 'internet' in its glosses but its sense tags are not restricted).

    Args:
        valid_entries: List of (entry_dict, entry_key) from Pass 2.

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


# Dot-headword whitelist: common abbreviation/title entries that may appear
# in core despite containing a period.  Add per-language exceptions here.
_DOT_HEADWORD_WHITELIST: frozenset[str] = frozenset({
    # English titles and abbreviations.
    'mr.', 'mrs.', 'ms.', 'dr.', 'no.',
    # French.
    'm.',
    # Spanish/Italian.
    'sr.', 'sra.', 'dr.', 'dra.', 'sig.', 'dott.',
})


def _compute_dot_exclusions(valid_entries: list[tuple[dict, str]]) -> set[str]:
    """Return headwords containing '.' that are not on the dot whitelist (Rule R4).

    Title abbreviations (Mr., Mrs., Dr., etc.) are whitelisted.  All other
    headwords containing a period are excluded from core because they are
    typically typographic variants, initialisms or noise entries.

    Args:
        valid_entries: List of (entry_dict, entry_key) from Pass 2.

    Returns:
        Lowercased set of headword strings to exclude from core.
    """
    excluded: set[str] = set()
    for entry, _ in valid_entries:
        w = entry.get('word', '')
        wl = w.lower()
        if '.' in wl and wl not in _DOT_HEADWORD_WHITELIST:
            excluded.add(wl)
    return excluded


# Single-letter core whitelist per language.  Every single-codepoint headword
# NOT listed here is excluded from core (Rule R5).
_SINGLE_LETTER_CORE_WHITELIST: dict[str, frozenset[str]] = {
    'en': frozenset({'a', 'i'}),
    'es': frozenset({'a', 'e', 'o', 'u', 'y'}),
    'fr': frozenset({'a', 'à', 'y'}),
    'it': frozenset({'a', 'e', 'o'}),
    'nl': frozenset({'u'}),
    'de': frozenset(),
}


def _compute_single_letter_exclusions(
    valid_entries: list[tuple[dict, str]],
    lang_code: str,
) -> set[str]:
    """Return single-character headwords not on the per-language whitelist (Rule R5).

    Abbreviation headwords such as 'e', 's', 'N' have no vocabulary learning
    value and distort core selection.  Legitimate single-letter words (Spanish
    'y', French 'à') are explicitly whitelisted per language.

    Args:
        valid_entries: List of (entry_dict, entry_key) from Pass 2.
        lang_code:     BCP-47 code of the pack being built.

    Returns:
        Lowercased set of headword strings to exclude from core.
    """
    whitelist = _SINGLE_LETTER_CORE_WHITELIST.get(lang_code, frozenset())
    excluded: set[str] = set()
    for entry, _ in valid_entries:
        w = entry.get('word', '')
        wl = w.lower()
        # len() counts Unicode code points; a single accented letter is length 1.
        if len(wl) == 1 and wl not in whitelist:
            excluded.add(wl)
    return excluded


def _load_closed_class_forcelist(
    curation_dir: Path,
    lang_code: str,
) -> list[tuple[str, str, str]]:
    """Load closed-class forcelist entries for *lang_code*.

    The file lives at curation/closed_class_forcelist.txt.  Each non-comment,
    non-blank line is tab-separated:
        word<TAB>lang<TAB>pos<TAB>parent_lemma

    Only rows whose lang column matches *lang_code* are returned.

    Args:
        curation_dir:  Directory containing closed_class_forcelist.txt.
        lang_code:     BCP-47 code, e.g. 'fr'.

    Returns:
        List of (word, pos, parent_lemma_lower) tuples.
    """
    path = curation_dir / 'closed_class_forcelist.txt'
    if not path.exists():
        return []
    result: list[tuple[str, str, str]] = []
    for raw_line in path.read_text(encoding='utf-8').splitlines():
        line = raw_line.strip()
        if not line or line.startswith('#'):
            continue
        parts = [p.strip() for p in line.split('\t')]
        if len(parts) >= 4 and parts[1] == lang_code:
            word, _, pos, parent = parts[0], parts[1], parts[2], parts[3]
            if word and pos and parent:
                result.append((word, pos, parent.lower()))
    return result


def _insert_forcelist_entries(
    pack_conn: sqlite3.Connection,
    raw_freq: dict[str, tuple[int, int]],
    lang_code: str,
    curation_dir: Path,
) -> int:
    """Insert closed-class forcelist entries that survive no other route.

    These are purely grammatical forms (articles, contracted prepositions,
    pronouns) that are excluded by the form-of rules but are nonetheless
    among the most frequent words in the language and must appear in the pack
    so learners can look them up.

    Each entry receives concept links copied from its parent lemma's best-ranked
    row, so it appears with meaningful translations in the app.  Entries that
    already have at least one lemma row in the pack (added by an earlier step)
    are skipped.

    Args:
        pack_conn:   Open connection to the pack database (read-write).
        raw_freq:    {word_lower: (rank, count)} frequency map.
        lang_code:   BCP-47 code of the pack.
        curation_dir: Directory containing closed_class_forcelist.txt.

    Returns:
        Number of new lemma rows inserted.
    """
    forcelist = _load_closed_class_forcelist(curation_dir, lang_code)
    if not forcelist:
        return 0

    inserted = 0
    for word, pos, parent_lower in forcelist:
        # Skip if any lemma row for this word already exists.
        existing = pack_conn.execute(
            "SELECT id FROM lemma WHERE lower(text) = lower(?) LIMIT 1",
            (word,),
        ).fetchone()
        if existing:
            continue

        # Look up parent's concept links (use best-ranked parent row).
        parent_concepts = pack_conn.execute(
            """SELECT lc.concept_id, lc.sense_rank
               FROM lemma_concept lc
               JOIN lemma l ON l.id = lc.lemma_id
               WHERE lower(l.text) = lower(?)
               ORDER BY l.freq_rank ASC NULLS LAST, lc.sense_rank ASC""",
            (parent_lower,),
        ).fetchall()
        if not parent_concepts:
            # Parent not in pack — skip; we cannot manufacture a translation.
            continue

        freq_entry = raw_freq.get(word.lower(), (None, 0))
        freq_rank = freq_entry[0]  # may be None if word absent from freq file

        t_sort = text_sort(word, lang_code)
        t_unaccented = text_unaccented(word)

        pack_conn.execute(
            """INSERT INTO lemma
               (text, text_sort, text_unaccented, reading, romaji,
                ipa, pos, gender, article, freq_rank, is_core)
               VALUES (?, ?, ?, NULL, NULL, NULL, ?, NULL, NULL, ?, 0)""",
            (word, t_sort, t_unaccented, pos, freq_rank),
        )
        lemma_id = pack_conn.execute("SELECT last_insert_rowid()").fetchone()[0]

        pack_conn.executemany(
            """INSERT OR IGNORE INTO lemma_concept(lemma_id, concept_id, sense_rank)
               VALUES (?, ?, ?)""",
            [(lemma_id, cid, sr) for cid, sr in parent_concepts],
        )
        inserted += 1

    if inserted:
        pack_conn.commit()
    return inserted


def _check_top300_coverage(
    pack_conn: sqlite3.Connection,
    raw_freq: dict[str, tuple[int, int]],
    lang_code: str,
) -> list[str]:
    """Check that every top-300 raw-frequency string has a headword in the pack.

    For each of the 300 most frequent strings in the raw frequency file, verify
    that at least one lemma row exists (case-insensitive match on text).  Returns
    a list of missing strings so the caller can fail the build or warn.

    Args:
        pack_conn: Open connection to the finished pack database.
        raw_freq:  {word_lower: (rank, count)} from load_frequency_file.
        lang_code: BCP-47 code — used only for logging.

    Returns:
        List of missing word strings (empty if all covered).
    """
    # Sort by rank to get the top 300 strings.
    top300 = sorted(raw_freq.items(), key=lambda kv: kv[1][0])[:300]
    missing: list[str] = []
    for word_lower, (rank, _) in top300:
        exists = pack_conn.execute(
            "SELECT 1 FROM lemma WHERE lower(text) = lower(?) LIMIT 1",
            (word_lower,),
        ).fetchone()
        if not exists:
            missing.append(f"rank={rank} {word_lower!r}")
    return missing


def _read_existing_core(pack_path: Path) -> set[str]:
    """Read the current core headword set from an existing pack, if it exists.

    Used to compare before/after a rebuild and report which headwords entered
    or left core.

    Args:
        pack_path: Path to the pack database (may not exist).

    Returns:
        Set of lowercased headword strings currently marked is_core = 1,
        or an empty set if the pack does not exist.
    """
    if not pack_path.exists():
        return set()
    try:
        con = sqlite3.connect(f"file:{pack_path}?mode=ro", uri=True)
        rows = con.execute("SELECT lower(text) FROM lemma WHERE is_core = 1").fetchall()
        con.close()
        return {r[0] for r in rows}
    except sqlite3.Error:
        return set()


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
) -> dict[tuple[str, str, str], list[int]]:
    """Load all pending concept links for *lang_code* from base.db.

    Returns a dict keyed by (word_lower, pos, entry_key) mapping to a list of
    concept IDs.  This granularity means noun rows in the pack will only receive
    noun concepts, and verb rows will only receive verb concepts.

    For DE/ES/FR/NL/IT packs, entry_key is "0" for all translation targets
    because the target-language dump order is independent of the English dump.

    Args:
        base_conn: Open read-only connection to base.db.
        lang_code: BCP-47 code, e.g. 'de'.

    Returns:
        Dict: {(word_lower, pos, entry_key): [concept_id, ...]}
    """
    # Retrieve all pending links for the requested language.
    cur = base_conn.execute(
        "SELECT word_lower, pos, entry_key, concept_id FROM pending_link WHERE lang_code = ?",
        (lang_code,),
    )
    result: dict[tuple[str, str, str], list[int]] = {}
    for word_lower, pos, ek, concept_id in cur:
        key = (word_lower, pos, ek)
        result.setdefault(key, []).append(concept_id)
    return result


def _load_homograph_priors(
    curation_dir: Path,
    lang_code: str,
) -> dict[str, str]:
    """Load manual winner overrides for ambiguous form → lemma assignments.

    File: curation/homograph_priors.csv
    Format: lang,string,primary_lemma,primary_share
    Returns: {form_lower: primary_lemma_lower} for the given lang_code only.
    Lines starting with '#' are comments and are ignored.

    Args:
        curation_dir: Directory containing homograph_priors.csv.
        lang_code:    BCP-47 code, e.g. 'de'.

    Returns:
        Dict mapping lowercase form string to lowercase primary lemma.
    """
    path = curation_dir / 'homograph_priors.csv'
    if not path.exists():
        return {}
    result: dict[str, str] = {}
    for line in path.read_text(encoding='utf-8').splitlines():
        line = line.strip()
        if not line or line.startswith('#'):
            continue
        parts = [p.strip() for p in line.split(',')]
        if len(parts) >= 3 and parts[0] == lang_code:
            form = parts[1].lower()
            lemma = parts[2].lower()
            if form and lemma:
                result[form] = lemma
    return result


def _resolve_fo_winners(
    fo_multi: dict[str, list[str]],
    raw_freq: dict[str, tuple[int, int]],
    lemma_words: set[str],
    priors: dict[str, str],
) -> tuple[dict[str, str], dict[str, int], set[str]]:
    """Resolve the multi-valued form→targets map to a single winner per form.

    Winner selection priority:
    1. Single candidate: use it directly.
    2. Manual override in priors (curation/homograph_priors.csv): use specified.
    3. Highest U score among candidates.  U(lemma) = lemma's own raw count +
       counts from its unambiguous forms (forms with exactly one candidate).
    4. Ties: more frequent lemma (higher raw count) wins.

    This resolves cases like:
      waren → {Ware, sein}: U(sein) >> U(Ware) → winner = sein  ✓
      sono  → {suonare, essere}: U(essere) >> U(suonare) → winner = essere  ✓
      suis  → {suivre, être}: U(être) >> U(suivre) → winner = être  ✓
      weiß  → {wissen, weißen}: U(wissen) > U(weißen) → winner = wissen  ✓

    Args:
        fo_multi:    Multi-valued map: form_lower → [candidate_lemma_lower, ...].
        raw_freq:    {word_lower: (rank, count)} from load_frequency_file.
        lemma_words: Set of words with at least one independent headword entry.
        priors:      Manual overrides: {form_lower: winner_lemma_lower}.

    Returns:
        Tuple of:
          - form_of_map: single-valued {form_lower: winner_lemma_lower}
          - u_counts: {candidate_lower: U_score} used to pick winners
          - borderline_forms: set of forms where the top-2 U ratio is < 3.0,
            the form has >1 candidate, and the form is not in priors.  These
            forms receive proportional frequency credit instead of winner-takes-all
            in _recompute_freq_ranks.
    """
    # Phase 1: compute U(p) for each candidate lemma.
    # U(p) = p's own raw count + counts from p's UNAMBIGUOUS forms
    # (forms that have exactly one distinct candidate and that candidate is p).
    u_counts: dict[str, int] = {}

    for form, targets in fo_multi.items():
        unique = list(dict.fromkeys(targets))  # deduplicate, preserve order
        if len(unique) == 1 and form not in lemma_words:
            # Unambiguous form that is NOT an independent headword: credit the
            # target.  Lemma-words forms (independent headwords) keep their own
            # frequency via the guard in _recompute_freq_ranks and must NOT
            # inflate the U score of their target — otherwise the inflated U
            # cascades to wrong winners for other ambiguous forms (e.g. 'caso'
            # having 148k count would inflate U(casar) so it wins 'casados'
            # over 'casado', misattributing frequency).
            cnt = raw_freq.get(form, (0, 0))[1]
            u_counts[unique[0]] = u_counts.get(unique[0], 0) + cnt

    # Add every candidate's own raw count — iterate a set to count each once.
    # Using a set here (not iterating fo_multi.items()) prevents inflating
    # u_counts when the same candidate appears under multiple forms.
    #
    # Exception (R8 — independent homograph cap): when a candidate string is
    # ALSO present in fo_multi as a form-of key (e.g. FR "est" = noun "east"
    # AND form of "être"), its raw count is dominated by the parent-form usage.
    # Adding that count to U would inflate U("est") to 7M, making it appear as
    # frequent as "être" itself and poisoning winner selection for other forms.
    # Instead, give it only a small floor so the candidate stays in the race
    # without stealing mass from the real winner.
    all_cands: set[str] = {t for targets in fo_multi.values() for t in targets}
    for cand in all_cands:
        if cand in fo_multi:
            # R8: own string is itself a form-of key — cap instead of adding.
            # Use the tighter R8_INDEP_CAP_FLOOR (0.5%) to keep these words
            # out of core top-300 even when their raw count is very high.
            form_count = raw_freq.get(cand, (0, 0))[1]
            floor_val = max(1, int(R8_INDEP_CAP_FLOOR * form_count))
            u_counts[cand] = max(u_counts.get(cand, 0), floor_val)
        else:
            own = raw_freq.get(cand, (0, 0))[1]
            u_counts[cand] = u_counts.get(cand, 0) + own

    # Phase 2: resolve each entry to a single winner.
    result: dict[str, str] = {}
    # Borderline forms: ambiguous (>1 candidate), not in priors, U ratio < 3:1.
    # These receive proportional credit in _recompute_freq_ranks.
    borderline_forms: set[str] = set()

    for form, targets in fo_multi.items():
        unique = list(dict.fromkeys(targets))
        if len(unique) == 1:
            result[form] = unique[0]
        elif form in priors and priors[form] in unique:
            # Manual override wins if the specified lemma is a valid candidate.
            result[form] = priors[form]
        else:
            # Pick the candidate with the highest U score; break ties by raw freq.
            winner = max(unique, key=lambda t: (u_counts.get(t, 0), raw_freq.get(t, (0, 0))[1]))
            result[form] = winner
            # Check whether the top-2 U ratio is below the confidence threshold.
            # Forms below 3:1 are ambiguous enough to warrant proportional credit.
            ranked = sorted(unique, key=lambda t: u_counts.get(t, 0), reverse=True)
            u_top = u_counts.get(ranked[0], 0)
            u_second = u_counts.get(ranked[1], 0) if len(ranked) > 1 else 0
            ratio = u_top / u_second if u_second > 0 else float('inf')
            if ratio < 3.0:
                borderline_forms.add(form)

    return result, u_counts, borderline_forms


def _recompute_freq_ranks(
    raw_freq: dict[str, tuple[int, int]],
    form_of_map: dict[str, str],
    lemma_words: set[str],
    *,
    fo_multi: dict[str, list[str]] | None = None,
    borderline_forms: set[str] | None = None,
    forced_redirects: set[str] | None = None,
    cap_noun_only: set[str] | None = None,
) -> dict[str, int]:
    """Adjust frequency counts for form-of words and return new rank mapping.

    For each form-of word found in the frequency list, its count is added to
    the target lemma's count under five conditions:

    R8 — Independent homograph in fo_multi (form IS in lemma_words AND IS in
        fo_multi):
        The form string is both a real headword AND a form-of key (e.g. FR "est"
        = noun "east" + form of "être").  Its raw frequency is dominated by the
        parent-form usage.  Cap the headword at R8_INDEP_CAP_FLOOR × count
        and credit the full count to the target.  Applied BEFORE the independent-
        headword guard so the guard never fires for these words.

    Independent headword (form IS in lemma_words AND NOT in fo_multi AND NOT a
        forced redirect AND NOT a capitalized-noun-only word):
        Keep full credit; do NOT redirect.  This prevents a rare lemma from
        inheriting mass from a common homograph (e.g. banco → bancar).

    Capitalized-noun-only form (R7 — form IS in lemma_words AND cap_noun_only):
        The noun's adjusted count is capped at AMBIG_INDEP_CAP_FLOOR × form_count
        to prevent the capitalized noun from absorbing verb frequency.  The verb
        (target) receives the credit unconditionally.

    Borderline proportional forms (form is in borderline_forms AND NOT in lemma_words):
        Instead of winner-takes-all, split the form's frequency proportionally
        among all candidates in fo_multi[form] by their own raw frequency weight.
        Falls back to winner-takes-all when total candidate raw frequency is 0.

    Unambiguous forms (form NOT in lemma_words, not borderline):
        Always credited to the parent. The form word is removed from the
        ranking so the parent's adjusted count captures the full usage.

    Args:
        raw_freq:         {word_lower: (rank, count)} from load_frequency_file.
        form_of_map:      {form_lower: target_lemma_lower} — single-valued, resolved.
        lemma_words:      Set of word strings with at least one non-form-of entry.
        fo_multi:         Multi-valued form map (needed for proportional credit).
                          Required when borderline_forms is non-empty.
        borderline_forms: Set of forms where U ratio < 3:1; receive proportional credit.
        forced_redirects: Forms that override the independent-headword guard:
                          even if the form is in lemma_words, it still redirects.
                          Used for closed-class overrides from form_overrides.csv.
        cap_noun_only:    Set of lowercase words where ALL entries are capitalized
                          nouns (R7 rule).  These share their lowercase spelling with
                          verb forms and need a frequency cap to prevent the noun
                          absorbing all the verb's frequency mass.

    Returns:
        {word_lower: adjusted_rank}, ranks starting at 1.
    """
    # Normalise optional parameters to empty collections.
    fo_multi_safe: dict[str, list[str]] = fo_multi if fo_multi is not None else {}
    borderline_forms_safe: set[str] = borderline_forms if borderline_forms is not None else set()
    forced_redirects_safe: set[str] = forced_redirects if forced_redirects is not None else set()
    cap_noun_only_param: set[str] = cap_noun_only if cap_noun_only is not None else set()

    # Phase 1: compute U(p) for all relevant words.
    # U(p) = p's own raw count + counts from p's UNAMBIGUOUS forms
    # (forms that map to p and have no independent headword).
    u_counts: dict[str, int] = {}

    for form_word, target in form_of_map.items():
        if form_word not in lemma_words:
            # Unambiguous: this form contributes its count to U(target).
            cnt = raw_freq.get(form_word, (0, 0))[1]
            u_counts[target] = u_counts.get(target, 0) + cnt

    # Add every word's own raw count (covers both targets and independent headwords).
    for word in lemma_words | set(form_of_map.values()):
        own = raw_freq.get(word, (0, 0))[1]
        u_counts[word] = u_counts.get(word, 0) + own

    # Phase 2: build adjusted count dict.
    adjusted: dict[str, int] = {w: cnt for w, (_, cnt) in raw_freq.items()}

    r7_cap_count = 0  # diagnostic counter for R7 caps applied

    for form_word, target in form_of_map.items():
        form_count = raw_freq.get(form_word, (0, 0))[1]
        if not form_count:
            continue

        # R7: capitalized-noun-only form shares lowercase with a verb form.
        # Apply before the independent-headword guard so the cap takes effect
        # even though the word is in lemma_words.
        if form_word in lemma_words and form_word in cap_noun_only_param:
            # Cap the noun's adjusted count at AMBIG_INDEP_CAP_FLOOR × form_count
            # to prevent the capitalized noun from absorbing verb frequency mass.
            cap = max(1, int(AMBIG_INDEP_CAP_FLOOR * form_count))
            adjusted[form_word] = min(adjusted.get(form_word, 0), cap)
            # Credit the verb (target) unconditionally.
            if target in adjusted:
                adjusted[target] += form_count
            r7_cap_count += 1
            continue

        # R8: independent homograph that is also in fo_multi.
        # e.g. FR "est" (noun "east") is in lemma_words AND in fo_multi (form of
        # "être").  Its raw freq is dominated by être conjugation, not by "east"
        # usage.  Cap the headword's adjusted count and credit the target so the
        # real parent climbs to its correct rank without the headword inflating.
        # Exception: if the word is also a forced redirect (form_overrides.csv),
        # skip R8 and fall through to the explicit forced-redirect block below,
        # which transfers the full count unconditionally.
        if form_word in lemma_words and form_word in fo_multi_safe:
            if forced_redirects is not None and form_word in forced_redirects_safe:
                pass  # fall through to forced-redirect logic
            else:
                cap = max(1, int(R8_INDEP_CAP_FLOOR * form_count))
                adjusted[form_word] = min(adjusted.get(form_word, 0), cap)
                if target in adjusted:
                    adjusted[target] += form_count
                continue

        # Item 3: independent headword guard.
        # If the form word is a real lemma and was NOT explicitly overridden via
        # form_overrides.csv, skip the redirect entirely — the word keeps its
        # full frequency credit and is not rolled up into the target.
        if form_word in lemma_words and (
            forced_redirects is None or form_word not in forced_redirects_safe
        ):
            continue

        # Borderline proportional credit (Item 2):
        # Forms where the U ratio between the top-2 candidates is < 3:1 are
        # ambiguous enough that winner-takes-all overclaims.  Split the form's
        # frequency among all candidates proportionally by their raw counts.
        if form_word in borderline_forms_safe and form_word not in lemma_words:
            unique_cands = list(dict.fromkeys(fo_multi_safe.get(form_word, [target])))
            total_cand_freq = sum(raw_freq.get(c, (0, 0))[1] for c in unique_cands)
            if total_cand_freq > 0:
                for cand in unique_cands:
                    cand_own = raw_freq.get(cand, (0, 0))[1]
                    credit = int(form_count * cand_own / total_cand_freq)
                    if cand in adjusted:
                        adjusted[cand] += credit
                # Remove the form itself from the ranking (it has no independent entry).
                adjusted.pop(form_word, None)
                continue
            # Fall through to winner-takes-all when total candidate raw freq is 0.

        if form_word not in lemma_words:
            # Unambiguous form (or borderline with zero candidate freq):
            # credit parent unconditionally, remove form from ranking.
            if target in adjusted:
                adjusted[target] += form_count
            adjusted.pop(form_word, None)
        else:
            # Ambiguous form that was forced (via form_overrides.csv) while
            # the word is also an independent headword.  Transfer the full
            # count to the target and remove the form from adjusted entirely
            # (identical to the non-lemma path above).  The word's lemma row
            # survives with no freq_rank, putting it outside core — which is
            # correct when the override exists because the independent noun is
            # rare and the raw count is dominated by verb conjugation.
            if target in adjusted:
                adjusted[target] += form_count
            adjusted.pop(form_word, None)

    if r7_cap_count:
        print(f"  R7 cap: {r7_cap_count} capitalized-noun forms capped.")

    # Recompute ranks: sort descending by count, assign 1-based ranks.
    sorted_words = sorted(adjusted.items(), key=lambda kv: kv[1], reverse=True)
    return {word: rank for rank, (word, _) in enumerate(sorted_words, start=1)}


def _write_homograph_report(
    fo_multi: dict[str, list[str]],
    raw_freq: dict[str, tuple[int, int]],
    resolved: dict[str, str],
    out_dir: Path,
    lang_code: str,
    lemma_words: set[str] | None = None,
) -> None:
    """Write homograph report and auto-fill homograph_priors.csv.

    For each form with two or more candidates, computes U scores and reports:
    - Auto-filled (ratio >= 3:1): written to curation/homograph_priors.csv if
      not already present.
    - Borderline (ratio < 3:1): written to out/homograph_report_<lang>.txt for
      manual review (40 entries per language sorted by frequency).

    Args:
        fo_multi:    Multi-valued map: form → [candidate, ...].
        raw_freq:    {word_lower: (rank, count)}.
        resolved:    Single-valued winner map from _resolve_fo_winners().
        out_dir:     Output directory for the report file.
        lang_code:   BCP-47 code for labelling.
        lemma_words: Set of independent headword strings (lowercase).  When
                     supplied, the Phase-1 U computation applies the same
                     lemma_words guard as _resolve_fo_winners so displayed U
                     scores exactly match the resolver's U scores.
    """
    # Recompute U for reporting using the identical logic as _resolve_fo_winners,
    # including the lemma_words guard so reported U values match actual winners.
    lemma_words_safe: set[str] = lemma_words if lemma_words is not None else set()
    u_counts: dict[str, int] = {}
    for form, targets in fo_multi.items():
        unique = list(dict.fromkeys(targets))
        if len(unique) == 1 and form not in lemma_words_safe:
            cnt = raw_freq.get(form, (0, 0))[1]
            u_counts[unique[0]] = u_counts.get(unique[0], 0) + cnt
    # Add each candidate's own raw count exactly once (set-based iteration).
    # Apply the same R8 independent-homograph cap as _resolve_fo_winners so
    # displayed U scores exactly match the resolver's decision.
    all_cands: set[str] = {t for targets in fo_multi.values() for t in targets}
    for cand in all_cands:
        if cand in fo_multi:
            # R8: own string is a form-of key — cap instead of adding own count.
            form_count = raw_freq.get(cand, (0, 0))[1]
            floor_val = max(1, int(R8_INDEP_CAP_FLOOR * form_count))
            u_counts[cand] = max(u_counts.get(cand, 0), floor_val)
        else:
            own = raw_freq.get(cand, (0, 0))[1]
            u_counts[cand] = u_counts.get(cand, 0) + own

    # Collect all ambiguous forms (>1 distinct candidate) sorted by frequency.
    # Skip forms with zero count — they cannot affect core selection.
    ambig_forms: list[tuple[int, str, list[str]]] = []
    for form, targets in fo_multi.items():
        unique = list(dict.fromkeys(targets))
        if len(unique) < 2:
            continue
        form_count = raw_freq.get(form, (0, 0))[1]
        if not form_count:
            # Zero-count forms are noise — omit from report.
            continue
        ambig_forms.append((form_count, form, unique))
    ambig_forms.sort(reverse=True)  # most frequent first

    priors_path = out_dir.parent / 'curation' / 'homograph_priors.csv'

    # Load existing priors to avoid duplicates.
    existing_priors: set[tuple[str, str]] = set()
    if priors_path.exists():
        for line in priors_path.read_text(encoding='utf-8').splitlines():
            if line.strip() and not line.startswith('#'):
                parts = [p.strip() for p in line.split(',')]
                if len(parts) >= 3:
                    existing_priors.add((parts[0], parts[1].lower()))

    auto_rows: list[str] = []
    borderline: list[tuple[int, str, list[str], float]] = []

    for form_count, form, unique in ambig_forms:
        # Sort candidates by U score descending to find winner and runner-up.
        ranked = sorted(unique, key=lambda t: u_counts.get(t, 0), reverse=True)
        u_top = u_counts.get(ranked[0], 0)
        u_second = u_counts.get(ranked[1], 0) if len(ranked) > 1 else 0
        ratio = u_top / u_second if u_second > 0 else float('inf')

        winner = resolved.get(form, ranked[0])
        share = u_top / (u_top + u_second) if (u_top + u_second) > 0 else 1.0

        if ratio >= 3.0:
            # Auto-fill with the U-score winner if not already in priors.
            if (lang_code, form) not in existing_priors:
                auto_rows.append(f"{lang_code},{form},{winner},{share:.2f}")
        else:
            borderline.append((form_count, form, ranked, ratio))

    # Append new auto rows to the priors file.
    if auto_rows:
        with priors_path.open('a', encoding='utf-8') as fh:
            for row in auto_rows:
                fh.write(row + '\n')

    # Write borderline report for manual review (up to 40 per language).
    report_path = out_dir / f'homograph_report_{lang_code}.txt'
    with report_path.open('w', encoding='utf-8') as fh:
        fh.write(f"# Homograph borderline report — {lang_code.upper()} "
                 f"(U ratio < 3:1 — requires manual review)\n")
        fh.write(f"# Format: form | winner | candidates with U scores\n\n")
        for form_count, form, ranked, ratio in borderline[:40]:
            cand_str = ', '.join(
                f"{t}(U={u_counts.get(t,0):,})" for t in ranked[:3]
            )
            winner = resolved.get(form, ranked[0])
            fh.write(f"{form:20s} | winner={winner:20s} | ratio={ratio:.1f} | "
                     f"count={form_count:,} | {cand_str}\n")


def _load_form_overrides(curation_dir: Path, lang_code: str) -> dict[str, list[str]]:
    """Load closed-class form→lemma overrides for *lang_code* from form_overrides.csv.

    Overrides are applied before U scoring: when a form appears in this file,
    its candidate set in fo_multi is replaced with the specified targets.  A
    single target makes the form unambiguous; multiple targets limit the
    candidate set for proportional credit.  An empty target list (2-column row)
    means "keep own frequency": the form is removed from fo_multi entirely so
    its frequency is never rolled up into any lemma.  This is useful for
    reflexive-clitic verb forms (e.g. casarse) that would otherwise inflate
    their base verb's rank.

    File format (CSV, may contain comment lines starting with '#'):
        lang,form[,target1[,target2,...]]

    Two-column format (no targets) = "keep own frequency" / exempt from redirect.

    Args:
        curation_dir: Directory containing form_overrides.csv.
        lang_code:    BCP-47 code of the pack being built, e.g. 'de'.

    Returns:
        Dict mapping lowercase form string to list of lowercase target strings.
        Empty list means "exempt from redirect".
        Returns {} if the file does not exist (graceful degradation).
    """
    path = curation_dir / 'form_overrides.csv'
    if not path.exists():
        return {}
    result: dict[str, list[str]] = {}
    for raw_line in path.read_text(encoding='utf-8').splitlines():
        line = raw_line.strip()
        # Skip comments and blank lines.
        if not line or line.startswith('#'):
            continue
        parts = [p.strip() for p in line.split(',')]
        # Format: lang,form[,target1[,target2,...]]
        if len(parts) >= 2 and parts[0] == lang_code:
            form = parts[1].lower()
            targets = [t.lower() for t in parts[2:] if t.strip()]
            if form:
                result[form] = targets  # empty targets = "exempt from redirect"
    return result


def _load_homograph_gold(curation_dir: Path) -> list[tuple[str, str, str]]:
    """Load homograph gold standard entries for regression testing.

    File format (CSV, may contain comment lines starting with '#'):
        lang,form,expected_lemma

    Each row asserts that *form* should be assigned to *expected_lemma* by
    the form-of resolution pipeline.  Used by _check_homograph_gold to print
    PASS/FAIL for each entry after a build.

    Args:
        curation_dir: Directory containing homograph_gold.csv.

    Returns:
        List of (lang, form, expected_lemma) tuples.
        Returns [] if the file does not exist (graceful degradation).
    """
    path = curation_dir / 'homograph_gold.csv'
    if not path.exists():
        return []
    entries: list[tuple[str, str, str]] = []
    for raw_line in path.read_text(encoding='utf-8').splitlines():
        line = raw_line.strip()
        if not line or line.startswith('#'):
            continue
        parts = [p.strip() for p in line.split(',')]
        if len(parts) >= 3:
            lang, form, expected = parts[0], parts[1].lower(), parts[2].lower()
            if lang and form and expected:
                entries.append((lang, form, expected))
    return entries


# Verbs that must NOT appear in the top-400 of the ES frequency map.
# These are verb infinitives that the pipeline might incorrectly promote if
# Spanish plural nouns (casas, cosas…) lose their frequency mass to the verb.
_ES_VERB_RANK_CHECK: frozenset[str] = frozenset({
    'casar', 'coser', 'unir', 'idear', 'nombrar',
    'tardar', 'maldecir', 'armar',
})


def _check_homograph_gold(
    form_of_map: dict[str, str],
    gold_entries: list[tuple[str, str, str]],
    lang_code: str,
    freq_map: dict[str, int],
) -> None:
    """Print PASS/FAIL for each gold-standard homograph assignment.

    For each (lang, form, expected_lemma) tuple where lang == lang_code,
    checks whether form_of_map assigns form to expected_lemma.  Prints a
    summary table and lists any failures.

    For ES, also checks that none of the verbs in _ES_VERB_RANK_CHECK appear
    in the top-400 of freq_map — a sign that plural noun mass leaked into verbs.

    Args:
        form_of_map:  Single-valued resolved form→lemma map from _resolve_fo_winners.
        gold_entries: List of (lang, form, expected_lemma) from _load_homograph_gold.
        lang_code:    BCP-47 code of the pack being built.
        freq_map:     {word_lower: adjusted_rank} from _recompute_freq_ranks.
    """
    relevant = [(f, exp) for (lg, f, exp) in gold_entries if lg == lang_code]
    if not relevant:
        return

    passes: list[str] = []
    failures: list[tuple[str, str, str, int]] = []  # (form, expected, got, count)
    for form, expected in relevant:
        got = form_of_map.get(form, '<absent>')
        if got == expected:
            passes.append(form)
        else:
            failures.append((form, expected, got, 0))

    total = len(relevant)
    print(f"  Gold check ({total} entries): {len(passes)} pass, {len(failures)} fail.")
    for form, expected, got, _ in failures:
        print(f"    FAIL: form={form} expected={expected} got={got}")

    # ES-specific: none of the verb lemmas should rank in top 400.
    if lang_code == 'es':
        verb_issues: list[tuple[str, int]] = []
        for verb in sorted(_ES_VERB_RANK_CHECK):
            rank = freq_map.get(verb, 99999)
            if rank <= 400:
                verb_issues.append((verb, rank))
        if verb_issues:
            print(f"  WARNING: {len(verb_issues)} ES verb(s) in top-400 "
                  f"(plural nouns may have leaked frequency to verbs):")
            for verb, rank in verb_issues:
                print(f"    {verb} rank={rank}")
        else:
            print("  ES top-400 verb check: OK (no problematic verbs in top 400).")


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
    6. Populate form_index with inflected forms of core lemmas.
    7. Populate lemma_relation with synonyms and antonyms from Wiktionary.
    8. Rebuild the FTS5 lemma_fts index.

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

    # Capture current core set for before/after comparison at build end.
    old_core = _read_existing_core(pack_path)

    if pack_path.exists():
        pack_path.unlink()
        print(f"Removed stale {pack_path}")

    # Inherit build_id from base.db so the app's cross-pack consistency check
    # (checkDebugBuildIds) passes when all packs are sideloaded together.
    # Fall back to a local timestamp+UUID if base.db has no build_id (fixtures).
    _base_meta_conn = sqlite3.connect(f"file:{base_path}?mode=ro", uri=True)
    _base_id_row = _base_meta_conn.execute(
        "SELECT value FROM meta WHERE key='build_id'"
    ).fetchone()
    _base_meta_conn.close()
    build_id = (
        _base_id_row[0]
        if _base_id_row
        else f"{datetime.now(timezone.utc).strftime('%Y%m%d_%H%M%S')}_{uuid.uuid4().hex[:8]}"
    )

    # Per-phase timings recorded in a dict: phase_name -> elapsed_seconds.
    _phase_times: dict[str, float] = {}
    _phase_start = time.perf_counter()

    def _end_phase(name: str) -> None:
        """Record elapsed time for a named phase."""
        now = time.perf_counter()
        _phase_times[name] = now - _phase_start
        # Reset the start reference by mutating the closure variable directly
        # is not possible in Python 2 style; use a list as a mutable container.

    # We track phase timing with a simple list-wrapped counter to allow
    # mutation inside nested functions.
    _t: list[float] = [time.perf_counter()]

    def _tick(name: str) -> None:
        """Record elapsed time for phase *name* and reset the lap timer."""
        _phase_times[name] = time.perf_counter() - _t[0]
        _t[0] = time.perf_counter()

    print(f"Building {pack_path} …  build_id={build_id}")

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
                ("build_id", build_id),
                ("sources", f"kaikki_{lang_code}.jsonl.gz; tatoeba; freq_{lang_code}.txt"),
            ],
        )
        _tick("open_db")

        # --- Step 1: load frequency data and build form-of map ---------------

        print(f"  Loading frequency file {freq_path.name} …")
        # raw_freq: {word_lower: (rank, count)}
        raw_freq = load_frequency_file(freq_path)
        print(f"  {len(raw_freq):,} words in frequency list.")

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
            # Skip Japanese transcription stubs in pass 1 too so they never
            # appear in ef's forms map as candidates.
            if lang_code == 'ja' and entry.get('pos') == 'romanization':
                continue
            ef.ingest(entry)

        curation_dir = raw_dir.parent / 'curation'

        # Pass 2: apply the now-complete filter and assign stable entry keys.
        # Skipped entries do NOT consume an entry_key — matching the
        # convention in build_base.py so the pending_link keys align exactly.
        form_of_count = 0
        # Multi-valued form map: form_lower → [target_lemma_lower, ...].
        # Both gloss-based (from should_skip) and forms-list (from ef.fo_map_multi)
        # entries are merged here before winner selection.
        fo_multi: dict[str, list[str]] = {}
        # Collect valid entries for the insertion loop below.
        # Tuple: (entry_dict, entry_key_string)
        valid_entries: list[tuple[dict, str]] = []

        # Track entries skipped by the first-sense-primary heuristic that also
        # have at least one secondary sense with translations.  Stored in pack
        # meta for the validate report (potential coverage-loss indicator).
        heuristic_primary_total = 0   # all first-sense-primary skips
        heuristic_with_trans: list[str] = []  # those with secondary translations

        # R7: track capitalized-noun-only words during Pass 2 streaming.
        # A word is cap-noun-only when ALL entries for it in this language are
        # both capitalized (word[0].isupper()) AND have POS == 'noun'.
        # These share their lowercase form with verb inflections (e.g. German
        # "schloss" lowercase could be the verb form AND "Schloss" the noun).
        # True = still potentially cap-noun-only; False = disqualified.
        cap_noun_tracker: dict[str, bool] = {}

        for entry in _stream_jsonl_gz(dump_path):
            if entry.get('lang_code') != lang_code:
                continue
            word = entry.get('word', '').strip()
            pos = entry.get('pos', '').strip()
            if not word or not pos:
                continue

            # Japanese-only: 'romanization' POS entries are transcription stubs
            # (e.g. 'neko → ねこ') that have no independent lexical content.
            # Exclude them before any further processing.
            if lang_code == 'ja' and pos == 'romanization':
                continue

            # Update cap_noun_tracker for every entry (skipped or not).
            wl = word.lower()
            if word[0].isupper() and pos == 'noun':
                # Capitalized noun: mark as potentially cap-noun-only on first
                # encounter; leave True for subsequent capitalized noun entries.
                if wl not in cap_noun_tracker:
                    cap_noun_tracker[wl] = True
            else:
                # Any entry that is NOT a capitalized noun disqualifies the word.
                cap_noun_tracker[wl] = False

            skip, target = ef.should_skip(entry)
            if skip:
                # Collect gloss-based form-of targets for multi-valued resolution.
                if target:
                    fo_multi.setdefault(word.lower(), []).append(target)
                form_of_count += 1

                # Check whether this skip was caused only by first-sense-primary.
                if is_first_sense_primary(entry):
                    heuristic_primary_total += 1
                    senses = entry.get('senses', [])
                    if any(s.get('translations', []) for s in senses[1:]):
                        heuristic_with_trans.append(word.lower())

                continue

            # Compute stable entry key (must match build_base.py exactly).
            first_gloss = ""
            for s in entry.get('senses', []):
                gs = s.get('glosses', [])
                if gs and gs[0].strip():
                    first_gloss = gs[0].strip()
                    break
            ek = stable_entry_key(word, pos, first_gloss)
            valid_entries.append((entry, ek))

        print(f"  Excluded {form_of_count:,} entries (form-of gloss or forms-list rule).")
        _tick("form_of_scan")

        # Build the R7 cap-noun-only set from the tracker.
        cap_noun_only: set[str] = {wl for wl, ok in cap_noun_tracker.items() if ok}

        # Merge forms-list multi-valued map (all pure-inflected forms from ef).
        for f_word, candidates in ef.fo_map_multi.items():
            for cand in candidates:
                fo_multi.setdefault(f_word, []).append(cand)

        # Build lemma_words from entries that survived the filter.
        lemma_words: set[str] = {e.get('word', '').lower() for e, _ in valid_entries}

        # Apply form_overrides.csv before U scoring: replace candidate sets for
        # closed-class forms (e.g. de: mir→ich, es: fue→[ser,ir]).
        # Two-column entries (no targets) exempt the form from any redirect so
        # its frequency is not rolled up into a lemma (e.g. reflexive clitics
        # casarse/casarme that would otherwise inflate U(casar)).
        form_overrides = _load_form_overrides(curation_dir, lang_code)
        # Track which forms were explicitly overridden so _recompute_freq_ranks
        # can apply forced-redirect logic even when the form is in lemma_words.
        forced_redirects: set[str] = set()
        n_redirect = 0
        n_exempt = 0
        for form_ov, targets_ov in form_overrides.items():
            if targets_ov:
                fo_multi[form_ov] = targets_ov  # replace candidates with override targets
                forced_redirects.add(form_ov)
                n_redirect += 1
            else:
                # Empty target = "keep own frequency": remove from redirect map.
                fo_multi.pop(form_ov, None)
                n_exempt += 1
        if form_overrides:
            parts_msg = []
            if n_redirect:
                parts_msg.append(f"{n_redirect} redirect(s)")
            if n_exempt:
                parts_msg.append(f"{n_exempt} exempt(s)")
            print(f"  Applied {', '.join(parts_msg)} from form_overrides.csv.")

        # Resolve multi-valued fo_multi to single-valued form_of_map using U scores.
        priors = _load_homograph_priors(curation_dir, lang_code)
        form_of_map, _winner_u_counts, borderline_forms = _resolve_fo_winners(
            fo_multi, raw_freq, lemma_words, priors
        )
        print(f"  Form-of map: {len(form_of_map):,} entries resolved "
              f"({sum(1 for t in fo_multi.values() if len(set(t)) > 1):,} ambiguous forms, "
              f"{len(borderline_forms)} borderline).")

        # Build the adjusted frequency map after resolving form_of_map.
        freq_map = _recompute_freq_ranks(
            raw_freq, form_of_map, lemma_words,
            fo_multi=fo_multi,
            borderline_forms=borderline_forms,
            forced_redirects=forced_redirects,
            cap_noun_only=cap_noun_only,
        )

        # Run gold-standard homograph regression check.
        gold_entries = _load_homograph_gold(curation_dir)
        _check_homograph_gold(form_of_map, gold_entries, lang_code, freq_map)

        # Count how many distinct lemmas received rolled-up frequency.
        rolled_up = sum(
            1 for form_word, target in form_of_map.items()
            if raw_freq.get(form_word, (0, 0))[1] and target in freq_map
        )
        print(f"  Rolled up frequency for {rolled_up:,} distinct lemmas "
              f"from {form_of_count:,} form-of entries.")

        # Write homograph report and auto-fill priors for resolved ambiguous forms.
        # Pass lemma_words so reported U scores match _resolve_fo_winners exactly.
        _write_homograph_report(fo_multi, raw_freq, form_of_map, out_dir, lang_code,
                                lemma_words=lemma_words)

        # --- Step 2b: compute core exclusion sets (Rules A1, A2, manual) ------

        # Rule A1: headwords whose text starts or ends with an apostrophe.
        apostrophe_excl = _compute_apostrophe_exclusions(valid_entries)

        # Rule A2: headwords whose every sense across all entries carries a
        # restricted register tag.  Uses structured sense tags only.
        restricted_excl = _compute_restricted_headwords(valid_entries)

        # Rule R4: headwords containing '.' not on the title/abbreviation whitelist.
        dot_excl = _compute_dot_exclusions(valid_entries)

        # Rule R5: single-character headwords not on the per-language whitelist.
        single_letter_excl = _compute_single_letter_exclusions(valid_entries, lang_code)

        # Manual exclusions from curation/core_exclusions.txt.
        manual_excl = _load_core_exclusions(curation_dir, lang_code)

        core_excluded: set[str] = (apostrophe_excl | restricted_excl | manual_excl
                                   | dot_excl | single_letter_excl)

        print(f"  Core exclusions: {len(apostrophe_excl)} apostrophe (R-A1), "
              f"{len(restricted_excl)} restricted (R-A2), "
              f"{len(dot_excl)} dot (R-R4), "
              f"{len(single_letter_excl)} single-letter (R-R5), "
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
        # pending_links: {(word_lower, pos, entry_key): [concept_id, ...]}
        pending_links = _load_pending_links(base_conn, lang_code)
        print(f"  {len(pending_links):,} unique (word, pos, entry_key) keys with concept links.")
        _tick("pending_links")

        # --- Step 4: insert lemma rows and concept links ---------------------

        print(f"  Inserting {len(valid_entries):,} lemma rows …")
        lemma_count = 0
        linked_count = 0

        # Buffer (lemma_id, concept_id, sense_rank) for batch insert.
        lc_buffer: list[tuple[int, int, int]] = []
        # Relations buffer: (lemma_id, relation, related_text, None, sense_hint).
        rel_buffer: list[tuple[int, str, str, None, str | None]] = []

        # Map (word_lower, pos, entry_key) → lemma_id for form_index population.
        entry_to_lemma: dict[tuple[str, str, str], int] = {}

        for entry, ek in valid_entries:
            word = entry.get('word', '').strip()
            pos = entry.get('pos', '').strip()

            ipa = _extract_ipa(entry)
            gender_code, article = _extract_gender(entry)
            freq_rank = freq_map.get(word.lower())

            # Keep each language's reading and romanization tied to its source
            # script so native, Latin, and combined UI modes share one sort key.
            if lang_code == 'ja':
                reading = extract_reading(entry)
                romaji = extract_romaji(entry, reading)
                # Gojuon sort: sort key is the hiragana reading (katakana
                # converted) so entries order by pronunciation, not kanji.
                t_sort = text_sort(word, lang_code, reading=reading)
                # FTS search key: hiragana reading for kana-based lookup; fall
                # back to the word string (kana headwords are their own reading).
                t_unaccented = reading if reading else word.lower()
            elif lang_code in {'zh', 'ko', 'vi', 'ru'}:
                reading = extract_script_reading(entry, lang_code)
                romaji = extract_script_romanization(lang_code, reading)
                t_sort = text_sort(word, lang_code, reading=reading)
                t_unaccented = text_unaccented(word)
            else:
                reading = None
                romaji = None
                t_sort = text_sort(word, lang_code)
                t_unaccented = text_unaccented(word)

            # Insert the lemma row (is_core set later after all lemmas loaded).
            cur.execute(
                """INSERT INTO lemma
                   (text, text_sort, text_unaccented, reading, romaji,
                    ipa, pos, gender, article, freq_rank, is_core)
                   VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0)""",
                (word, t_sort, t_unaccented, reading, romaji,
                 ipa, pos, gender_code, article, freq_rank),
            )
            lemma_id = cur.lastrowid
            lemma_count += 1
            entry_to_lemma[(word.lower(), pos, ek)] = lemma_id

            # For non-EN packs, target-language entries use entry_key="0".
            # For EN, use the stable entry key computed from this entry.
            lookup_ek = ek if lang_code == 'en' else '0'
            concept_ids = pending_links.get((word.lower(), pos, lookup_ek), [])
            for rank, cid in enumerate(concept_ids, start=1):
                lc_buffer.append((lemma_id, cid, rank))
                linked_count += 1

            # Collect synonym and antonym links from sense data.
            for sense in entry.get('senses', []):
                for syn in sense.get('synonyms', []):
                    syn_text = syn.get('word', '').strip()
                    if syn_text and ' ' not in syn_text:
                        rel_buffer.append((lemma_id, 'syn', syn_text, None, None))
                for ant in sense.get('antonyms', []):
                    ant_text = ant.get('word', '').strip()
                    if ant_text and ' ' not in ant_text:
                        rel_buffer.append((lemma_id, 'ant', ant_text, None, None))

            if lemma_count % _PROGRESS_INTERVAL == 0:
                # Batch insert concept links.
                _flush_lc(cur, lc_buffer)
                lc_buffer.clear()
                pack_conn.commit()
                print(f"  {lemma_count:,} lemmas, {linked_count:,} concept links …",
                      end='\r', flush=True)

        _flush_lc(cur, lc_buffer)
        lc_buffer.clear()
        pack_conn.commit()
        print(f"\n  Inserted {lemma_count:,} lemmas, "
              f"{linked_count:,} concept links ({linked_count/max(lemma_count,1)*100:.1f}% linked).")
        _tick("lemma_insert")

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

        # Filter rel_buffer and entry_to_lemma to only surviving lemma IDs.
        # lemma rows deleted in Step 4b would cause FK failures on relation insert.
        surviving_ids: set[int] = {
            r[0] for r in pack_conn.execute("SELECT id FROM lemma").fetchall()
        }
        rel_buffer = [t for t in rel_buffer if t[0] in surviving_ids]
        entry_to_lemma = {k: v for k, v in entry_to_lemma.items() if v in surviving_ids}

        # --- Step 4c: insert closed-class forcelist entries (Rule R3) --------
        # These are purely form-of words (articles, contracted preps, pronouns)
        # that would otherwise be absent from the pack.  Each is given the
        # concept links of its parent lemma so the app can show translations.
        print("  Inserting closed-class forcelist entries …")
        forcelist_count = _insert_forcelist_entries(
            pack_conn, raw_freq, lang_code, curation_dir,
        )
        print(f"  {forcelist_count} forcelist entries inserted.")
        _tick("concept_drop_forcelist")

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

        # Report entries entering/leaving core vs. the previous build.
        if old_core:
            new_core_rows = pack_conn.execute(
                "SELECT lower(text) FROM lemma WHERE is_core = 1"
            ).fetchall()
            new_core: set[str] = {r[0] for r in new_core_rows}
            entered = sorted(new_core - old_core)
            left = sorted(old_core - new_core)
            print(f"  Core changes vs. previous build: "
                  f"+{len(entered)} entered, -{len(left)} left.")
            if entered:
                sample = ', '.join(entered[:20])
                print(f"    Entered: {sample}"
                      + (" ..." if len(entered) > 20 else ""))
            if left:
                sample = ', '.join(left[:20])
                print(f"    Left:    {sample}"
                      + (" ..." if len(left) > 20 else ""))
            # Write full diff to out/<lang>_core_diff.txt for the report.
            diff_path = out_dir / f'{lang_code}_core_diff.txt'
            with diff_path.open('w', encoding='utf-8') as fh:
                fh.write(f"# Core diff for {lang_code.upper()} — R5b rebuild\n")
                fh.write(f"# +{len(entered)} entered, -{len(left)} left\n\n")
                fh.write("ENTERED CORE:\n")
                for w in entered:
                    fh.write(f"  + {w}\n")
                fh.write("\nLEFT CORE:\n")
                for w in left:
                    fh.write(f"  - {w}\n")
            print(f"  Full diff written to {diff_path.name}")

        # --- Step 5b: form_index — inflected forms of core lemmas ----------------
        # Populate form_index with all forms[] entries from core lemma entries,
        # plus top-frequency raw strings that are form-of a core lemma.

        print("  Populating form_index …")
        core_words_set: set[str] = set(
            r[0].lower()
            for r in pack_conn.execute("SELECT DISTINCT lower(text) FROM lemma WHERE is_core=1")
        )

        fi_buffer: list[tuple[str, str, int, str | None, str | None]] = []
        fi_count = 0
        for entry, ek in valid_entries:
            word_lower = entry.get('word', '').lower()
            pos = entry.get('pos', '').strip()
            if word_lower not in core_words_set:
                continue
            lemma_id = entry_to_lemma.get((word_lower, pos, ek))
            if lemma_id is None:
                continue
            # Verify the lemma row still exists (may have been deleted for no concepts).
            if not pack_conn.execute("SELECT 1 FROM lemma WHERE id=?", (lemma_id,)).fetchone():
                continue

            for form_obj in entry.get('forms', []):
                form_text = form_obj.get('form', '').strip()
                # Skip multi-word forms, sentinels, and the headword itself.
                if not form_text or ' ' in form_text or form_text.lower() == word_lower:
                    continue
                tags = form_obj.get('tags', [])
                # POS tag: first tag that looks like a POS (not a morphological feature).
                # We store the whole tag list as features.
                features = ','.join(tags) if tags else None
                form_ua = text_unaccented(form_text)
                fi_buffer.append((form_text, form_ua, lemma_id, pos, features))

        # Also add top-20k raw-frequency strings that are form-of a core lemma
        # (via the resolved form_of_map) but are not already in fi_buffer.
        top20k = sorted(raw_freq.items(), key=lambda kv: kv[1][0])[:20000]
        already_forms: set[str] = {r[0].lower() for r in fi_buffer}
        for word_lower, (rank, _) in top20k:
            if word_lower in already_forms:
                continue
            target = form_of_map.get(word_lower)
            if not target or target not in core_words_set:
                continue
            # Find a lemma_id for the target.
            row = pack_conn.execute(
                "SELECT id FROM lemma WHERE lower(text) = ? AND is_core = 1 LIMIT 1",
                (target,),
            ).fetchone()
            if row:
                form_ua = text_unaccented(word_lower)
                fi_buffer.append((word_lower, form_ua, row[0], None, None))

        if fi_buffer:
            pack_conn.executemany(
                """INSERT OR IGNORE INTO form_index
                   (form, form_unaccented, lemma_id, pos, features)
                   VALUES (?, ?, ?, ?, ?)""",
                fi_buffer,
            )
            fi_count = pack_conn.execute("SELECT COUNT(*) FROM form_index").fetchone()[0]
        pack_conn.commit()
        print(f"  form_index: {fi_count:,} rows.")
        _tick("form_index")

        # --- Step 5c: lemma_relation — synonyms and antonyms -----------------

        print("  Populating lemma_relation …")
        # Flush the relation buffer collected during Step 4.
        # Deduplicate: INSERT OR IGNORE handles (lemma_id, relation, related_text) PK.
        if rel_buffer:
            pack_conn.executemany(
                """INSERT OR IGNORE INTO lemma_relation
                   (lemma_id, relation, related_text, related_lemma_id, sense_hint)
                   VALUES (?, ?, ?, ?, ?)""",
                rel_buffer,
            )

        # Resolve related_lemma_id: look up each related_text in the lemma table.
        # A temporary index on lower(text) is essential — without it the correlated
        # subquery becomes O(relations × lemmas), which takes hours for large packs.
        pack_conn.execute(
            "CREATE INDEX IF NOT EXISTS _tmp_lemma_lower_text ON lemma(lower(text))"
        )
        pack_conn.execute(
            """UPDATE lemma_relation
               SET related_lemma_id = (
                   SELECT l.id FROM lemma l
                   WHERE lower(l.text) = lower(lemma_relation.related_text)
                   LIMIT 1
               )
               WHERE related_lemma_id IS NULL"""
        )
        pack_conn.execute("DROP INDEX IF EXISTS _tmp_lemma_lower_text")
        pack_conn.commit()

        syn_count = pack_conn.execute(
            "SELECT COUNT(*) FROM lemma_relation WHERE relation='syn'"
        ).fetchone()[0]
        ant_count = pack_conn.execute(
            "SELECT COUNT(*) FROM lemma_relation WHERE relation='ant'"
        ).fetchone()[0]
        syn_resolved = pack_conn.execute(
            "SELECT COUNT(*) FROM lemma_relation WHERE relation='syn' AND related_lemma_id IS NOT NULL"
        ).fetchone()[0]
        print(f"  lemma_relation: {syn_count:,} synonyms ({syn_resolved:,} resolved), "
              f"{ant_count:,} antonyms.")
        _tick("lemma_relation")

        # --- Step 5 measurement: potential form-lookup table size -------------------
        # Count raw form rows from forms lists of core lemma entries.  This gives the
        # upper-bound size of a future lemma_form search table (not created yet).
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
                             [lang_code, 'en', 'de', 'es', 'fr', 'nl', 'it',
                              'zh', 'ko', 'vi', 'ru'])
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
        _tick("examples")

        # --- Step 7: rebuild FTS index ----------------------------------------

        print("  Rebuilding FTS index …")
        populate_fts(pack_conn)
        print("  FTS index ready.")
        _tick("fts")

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
        _tick("vacuum")

        # --- Step 10: R3 top-300 safeguard ------------------------------------
        print("  Checking top-300 raw-frequency coverage …")
        missing = _check_top300_coverage(pack_conn, raw_freq, lang_code)
        if missing:
            print(f"  WARNING: {len(missing)} top-300 string(s) have no headword in pack:")
            for m in missing[:20]:
                # Windows console encodings may not implement every Unicode
                # script.  Backslashreplace keeps diagnostics useful without
                # aborting a valid database build.
                safe_m = m.encode(sys.stdout.encoding or 'utf-8', errors='backslashreplace').decode(
                    sys.stdout.encoding or 'utf-8',
                    errors='replace',
                )
                print(f"    {safe_m}")
        else:
            print("  Top-300 coverage: all present.")

    finally:
        base_conn.close()
        pack_conn.close()

    # Print per-phase timing summary.
    total_s = sum(_phase_times.values())
    print(f"\nBuild timings for {lang_code}  (build_id={build_id}):")
    for phase, s in _phase_times.items():
        print(f"  {phase:<28} {s:6.1f}s")
    print(f"  {'TOTAL':<28} {total_s:6.1f}s")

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
