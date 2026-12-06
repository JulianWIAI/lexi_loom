"""Build base.db — the shared concept, category, and language database.

Streams the English Wiktextract dump line-by-line (never loading the full
~10 GB into RAM), creates one concept per English sense, and writes pending
translation links for German and Spanish so that build_pack.py can link
target-language lemmas to their concepts.

Output: data-pipeline/out/base.db

Architecture position: cli.py → build_base.py → data-pipeline/out/base.db
"""

from __future__ import annotations

import gzip
import hashlib
import json
import sqlite3
import sys
import uuid
from datetime import datetime, timezone
from pathlib import Path

from pipeline.category_mapper import get_all_categories, map_wikt_categories
from pipeline.wordnet_categories import get_wordnet_category, is_available as wn_is_available
from pipeline.db_schema import SCHEMA_VERSION, create_base_db
from pipeline.entry_filter import EntryFilter
from pipeline.entry_utils import stable_entry_key

# Languages we build packs for.  Only translation targets in this set get
# pending_link rows, so adding a language here and rebuilding base.db is the
# only change needed before running build-pack for that language.
_TARGET_LANGS: set[str] = {
    'en', 'de', 'es', 'fr', 'nl', 'it', 'ja',
    'zh', 'ko', 'vi', 'ru',
}

# Language metadata rows inserted into base.db.
_LANGUAGE_ROWS: list[dict] = [
    {
        "code": "en", "name_en": "English", "name_native": "English",
        "script": "Latin", "tts_locale": "en-GB", "sort_mode": "alpha",
    },
    {
        "code": "de", "name_en": "German", "name_native": "Deutsch",
        "script": "Latin", "tts_locale": "de-DE", "sort_mode": "alpha",
    },
    {
        "code": "es", "name_en": "Spanish", "name_native": "Español",
        "script": "Latin", "tts_locale": "es-ES", "sort_mode": "alpha",
    },
    # Phase 2 languages pre-registered so pack discovery works without code change.
    {
        "code": "fr", "name_en": "French", "name_native": "Français",
        "script": "Latin", "tts_locale": "fr-FR", "sort_mode": "alpha",
    },
    {
        "code": "nl", "name_en": "Dutch", "name_native": "Nederlands",
        "script": "Latin", "tts_locale": "nl-NL", "sort_mode": "alpha",
    },
    {
        "code": "it", "name_en": "Italian", "name_native": "Italiano",
        "script": "Latin", "tts_locale": "it-IT", "sort_mode": "alpha",
    },
    {
        "code": "ja", "name_en": "Japanese", "name_native": "日本語",
        "script": "Kana", "tts_locale": "ja-JP", "sort_mode": "gojuon",
    },
    {
        "code": "zh", "name_en": "Chinese", "name_native": "中文",
        "script": "Han", "tts_locale": "zh-CN", "sort_mode": "alpha",
    },
    {
        "code": "ko", "name_en": "Korean", "name_native": "한국어",
        "script": "Hangul", "tts_locale": "ko-KR", "sort_mode": "alpha",
    },
    {
        "code": "vi", "name_en": "Vietnamese", "name_native": "Tiếng Việt",
        "script": "Latin", "tts_locale": "vi-VN", "sort_mode": "alpha",
    },
    {
        "code": "ru", "name_en": "Russian", "name_native": "Русский",
        "script": "Cyrillic", "tts_locale": "ru-RU", "sort_mode": "alpha",
    },
]

# How often to print progress (every N concepts created).
_PROGRESS_INTERVAL: int = 10_000


def _stable_key(word: str, pos: str, gloss: str) -> str:
    """Generate a rebuild-stable concept identifier stored in concept.stable_key.

    Uses a SHA-256 hash of the English gloss truncated to 8 hex characters.
    This keeps the key short while making accidental collisions extremely
    unlikely across the ~1 M entries in English Wiktionary.

    Not to be confused with entry_utils.stable_entry_key(), which produces the
    per-entry key stored in pending_link.entry_key.

    Args:
        word:  English headword, e.g. 'bank'.
        pos:   Part of speech, e.g. 'noun'.
        gloss: First English gloss of the sense, e.g. 'A financial institution…'.

    Returns:
        String like 'en:bank:noun:a1b2c3d4'.
    """
    gloss_hash = hashlib.sha256(gloss.encode()).hexdigest()[:8]
    return f"en:{word}:{pos}:{gloss_hash}"


def _extract_ipa(entry: dict) -> str | None:
    """Return the first IPA pronunciation found in a Wiktextract entry.

    Looks in entry['sounds'][n]['ipa']; returns None if none is present.

    Args:
        entry: Parsed Wiktextract JSON object.

    Returns:
        IPA string (e.g. '/bæŋk/') or None.
    """
    for sound in entry.get('sounds', []):
        ipa = sound.get('ipa')
        if ipa:
            return ipa
    return None


def _stream_jsonl_gz(path: Path):
    """Yield parsed JSON objects from a gzip-compressed JSONL file.

    Skips lines that cannot be parsed as JSON (e.g. empty lines or truncated
    entries caused by an interrupted download).

    Args:
        path: Path to a .jsonl.gz file.

    Yields:
        Parsed dict objects, one per valid line.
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
            # CRC mismatch at EOF is benign when the file size matches
            # Content-Length — the data stream is intact, only the gzip
            # footer CRC disagrees (can happen after multi-part resumption).
            print(f"\n  Warning: gzip ended with {exc}; data up to this point is usable.",
                  file=sys.stderr)


def run_build_base(raw_dir: Path, out_dir: Path) -> None:
    """Stream the English Wiktextract dump and build base.db.

    Pass 1 — stream kaikki_en.jsonl.gz:
      - For each English entry (lang_code == 'en'), for each sense:
          * Create a concept row.
          * Insert a pending_link row for the English headword itself.
          * Insert pending_link rows for each DE/ES translation.
      - Assign concept_category rows using WordNet first (curated + hypernym),
        then Wiktionary structured categories as fallback.  Topics are not used.

    Args:
        raw_dir: Directory containing kaikki_en.jsonl.gz.
        out_dir: Directory where base.db will be written.

    Raises:
        FileNotFoundError: If kaikki_en.jsonl.gz is not in raw_dir.
        sqlite3.Error:     On any database write failure.
    """
    en_dump = raw_dir / 'kaikki_en.jsonl.gz'
    if not en_dump.exists():
        raise FileNotFoundError(
            f"Missing {en_dump}\nRun 'python main.py fetch' first."
        )

    out_dir.mkdir(parents=True, exist_ok=True)
    db_path = out_dir / 'base.db'

    # Remove any stale database before rebuilding so we start clean.
    if db_path.exists():
        db_path.unlink()
        print(f"Removed stale {db_path}")

    print(f"Creating {db_path} …")
    conn = sqlite3.connect(db_path)

    try:
        # Apply schema from db_schema.py (creates all tables and indexes).
        create_base_db(conn)
        cur = conn.cursor()

        # --- Insert static rows -------------------------------------------

        build_date = datetime.now(timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ')
        build_id = f"{datetime.now(timezone.utc).strftime('%Y%m%d_%H%M%S')}_{uuid.uuid4().hex[:8]}"
        # Write schema version, build timestamp, and unique run ID to meta.
        cur.executemany(
            "INSERT INTO meta(key, value) VALUES (?, ?)",
            [
                ("schema_version", SCHEMA_VERSION),
                ("build_date", build_date),
                ("build_id", build_id),
            ],
        )

        # Insert all language rows (all seven languages, not just Phase 0 three).
        cur.executemany(
            """INSERT INTO language(code, name_en, name_native, script, tts_locale, sort_mode)
               VALUES (:code, :name_en, :name_native, :script, :tts_locale, :sort_mode)""",
            _LANGUAGE_ROWS,
        )

        # Insert category rows and English category names.
        for cat in get_all_categories():
            cur.execute(
                "INSERT INTO category(key, sort_order, icon) VALUES (?, ?, ?)",
                (cat["key"], cat["sort_order"], cat["icon"]),
            )
            cat_id = cur.lastrowid
            cur.execute(
                "INSERT INTO category_name(category_id, lang, name) VALUES (?, ?, ?)",
                (cat_id, 'en', cat["name_en"]),
            )
        # Map category key → row id for concept_category insertion below.
        cur.execute("SELECT id, key FROM category")
        # Build a lookup dict: category key → integer id.
        cat_key_to_id: dict[str, int] = {row[1]: row[0] for row in cur.fetchall()}

        conn.commit()

        # Pre-scan pass: build EntryFilter so we can skip form-of EN entries
        # when creating concepts.  This keeps base.db free of concepts that
        # the packs will never link to (orphan concepts).
        print(f"  Pre-scanning EN entries to build entry filter …")
        ef = EntryFilter()
        for entry in _stream_jsonl_gz(en_dump):
            if entry.get('lang_code') != 'en':
                continue
            ef.ingest(entry)
        print(f"  Entry filter ready "
              f"({len(ef._non_fo_headwords):,} EN headwords, "
              f"{len(ef._forms_to_lemma):,} form strings).")

        # --- Stream English Wiktextract dump --------------------------------

        # Warn if WordNet is not available — categories will be incomplete.
        if not wn_is_available():
            print("  WARNING: NLTK WordNet not available. "
                  "Run: pip install nltk && python -m nltk.downloader wordnet")
        else:
            print("  WordNet available — primary categorizer (curated + hypernym rules).")

        print(f"Streaming {en_dump} (this may take 20–40 minutes) …")
        concept_count = 0
        link_count = 0
        skipped = 0

        # Collect concept_category pairs here and batch-insert every N concepts
        # to avoid holding a huge list in memory.
        cc_buffer: list[tuple[int, int]] = []
        # link_buffer holds (lang_code, word_lower, pos, entry_key, concept_id).
        link_buffer: list[tuple[str, str, str, str, int]] = []

        for entry in _stream_jsonl_gz(en_dump):
            # We only use entries from English Wiktionary for the concept pivot.
            if entry.get('lang_code') != 'en':
                skipped += 1
                continue

            word = entry.get('word', '').strip()
            pos = entry.get('pos', '').strip()
            if not word or not pos:
                skipped += 1
                continue

            # Skip entries the packs would not ship as lemma rows.
            skip, _target = ef.should_skip(entry)
            if skip:
                skipped += 1
                continue

            # Compute a stable entry key from (word, pos, first non-empty gloss).
            # This replaces the previous ordinal entry_idx so that changes to the
            # form-of detector do not shift concept assignments between builds.
            first_gloss = ""
            for s in entry.get('senses', []):
                gs = s.get('glosses', [])
                if gs and gs[0].strip():
                    first_gloss = gs[0].strip()
                    break
            entry_key = stable_entry_key(word, pos, first_gloss)

            # Translations in Wiktextract are at the ENTRY level, not per-sense.
            # Collect them once and attach to every concept from this entry.
            # Non-EN translation targets use the sentinel entry_key="0" because
            # the target-language dump order is independent of the English dump;
            # only one entry per (word, pos) is expected for those languages.
            entry_trans: list[tuple[str, str]] = []  # [(lang_code, word_lower), ...]
            for trans in entry.get('translations', []):
                lang = trans.get('code', '')
                if lang not in _TARGET_LANGS or lang == 'en':
                    continue
                trans_word = trans.get('word', '').strip()
                if trans_word:
                    entry_trans.append((lang, trans_word.lower()))

            for sense_idx, sense in enumerate(entry.get('senses', [])):
                glosses = sense.get('glosses', [])
                if not glosses:
                    continue
                gloss = glosses[0].strip()
                if not gloss:
                    continue

                key = _stable_key(word, pos, gloss)

                # INSERT OR IGNORE so that identical stable_keys from two
                # Wiktionary entries for the same word (rare but possible) do
                # not cause a UNIQUE violation.
                cur.execute(
                    "INSERT OR IGNORE INTO concept(stable_key, gloss_en, pos) VALUES (?, ?, ?)",
                    (key, gloss, pos),
                )
                if cur.rowcount == 0:
                    # Concept already existed (duplicate stable_key); skip linking.
                    continue

                concept_id = cur.lastrowid
                concept_count += 1

                # Assign categories from the sense.
                # Trust order (first match wins, topics intentionally excluded):
                #   1. WordNet curated lists + hypernym rules — most precise,
                #      not affected by noisy Wiktionary topic annotations.
                #   2. Wiktionary sense-level categories (senses[].categories) —
                #      exact structured category page titles like "en:Food and drink".
                # Topics (senses[].topics) are deliberately NOT used: they cause
                # false positives because cooking verbs, anatomy metaphors, etc.
                # pick up topic tags that pull common words into wrong categories.
                cat_keys: list[str] = []
                wn_cat = get_wordnet_category(word.lower(), pos)
                if wn_cat:
                    cat_keys = [wn_cat]

                if not cat_keys:
                    # Wiktionary structured categories as fallback.
                    # In the Kaikki/Wiktextract format these are plain strings
                    # like "en:Food and drink" or "en:Fruits".  Older dump versions
                    # used dicts with a "name" key; handle both defensively.
                    raw_cats = sense.get('categories', [])
                    wikt_cat_names: list[str] = []
                    for c in raw_cats:
                        if isinstance(c, str):
                            wikt_cat_names.append(c)
                        elif isinstance(c, dict):
                            name = c.get('name', '')
                            if name:
                                wikt_cat_names.append(name)
                    cat_keys = map_wikt_categories(wikt_cat_names)

                for cat_key in cat_keys:
                    cat_id = cat_key_to_id.get(cat_key)
                    if cat_id is not None:
                        cc_buffer.append((concept_id, cat_id))

                # Pending link for English itself: include pos and stable entry_key
                # so that build_pack.py can match the exact entry when streaming.
                link_buffer.append(('en', word.lower(), pos, entry_key, concept_id))

                # Attach entry-level translations to every sense/concept.
                # Translation targets use the sentinel "0" (see comment above).
                for lang, trans_word in entry_trans:
                    link_buffer.append((lang, trans_word, pos, '0', concept_id))
                    link_count += 1

                # Batch flush every _PROGRESS_INTERVAL concepts to bound memory use.
                if concept_count % _PROGRESS_INTERVAL == 0:
                    _flush_buffers(cur, cc_buffer, link_buffer)
                    cc_buffer.clear()
                    link_buffer.clear()
                    conn.commit()
                    print(f"  {concept_count:,} concepts, {link_count:,} pending links …",
                          end='\r', flush=True)

        # Final flush.
        _flush_buffers(cur, cc_buffer, link_buffer)
        conn.commit()
        print(f"\nDone: {concept_count:,} concepts, {link_count:,} pending links, "
              f"{skipped:,} non-EN entries skipped.")

    finally:
        conn.close()

    print(f"base.db written to {db_path}")


def _flush_buffers(
    cur: sqlite3.Cursor,
    cc_buffer: list[tuple[int, int]],
    link_buffer: list[tuple[str, str, str, str, int]],
) -> None:
    """Batch-insert buffered concept_category and pending_link rows.

    Uses INSERT OR IGNORE to handle the rare case where the same primary key
    appears twice (e.g. two Wiktionary entries with identical stable_key).

    Args:
        cur:         SQLite cursor.
        cc_buffer:   List of (concept_id, category_id) tuples.
        link_buffer: List of (lang_code, word_lower, pos, entry_key, concept_id) tuples.
    """
    if cc_buffer:
        cur.executemany(
            # Insert concept-to-category mappings; ignore duplicate pairs.
            "INSERT OR IGNORE INTO concept_category(concept_id, category_id) VALUES (?, ?)",
            cc_buffer,
        )
    if link_buffer:
        cur.executemany(
            # Insert pending translation links; entry_key is a stable content hash.
            "INSERT OR IGNORE INTO pending_link"
            "(lang_code, word_lower, pos, entry_key, concept_id) VALUES (?, ?, ?, ?, ?)",
            link_buffer,
        )
