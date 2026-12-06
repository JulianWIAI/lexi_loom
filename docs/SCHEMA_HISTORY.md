# SCHEMA_HISTORY.md — SQLite Schema Version History

The pipeline writes `schema_version` to the `meta` table of every database it
produces.  The app reads this value on startup and must refuse to open a pack
whose version it does not understand.

CLAUDE.md section 5 always reflects the **current** schema.  This file records
what changed between versions so the app team knows exactly which code paths to
update when moving to a new version.

---

## Version 1  (Phase 0 initial build — 2026-11-18)

Initial schema.  Applied to: `base.db`, `pack_<lang>.db`.

### base.db
| Table | Shape |
|-------|-------|
| `meta` | `(key, value)` — keys: `schema_version`, `build_date` |
| `language` | as in CLAUDE.md 5.1 |
| `concept` | as in CLAUDE.md 5.1 |
| `category`, `category_name`, `concept_category` | as in CLAUDE.md 5.1 |
| `pending_link` | `(lang_code, word_lower, concept_id)` — **no `pos`, no `entry_idx`** |

### pack_`<lang>`.db
| Table | Shape |
|-------|-------|
| `meta` | keys: `lang`, `schema_version`, `mode`, `build_date` — **no `sources` key** |
| `lemma` | as in CLAUDE.md 5.2 |
| `lemma_concept` | as in CLAUDE.md 5.2 |
| `example` | had **`translation_en TEXT`** column; **no `author`** column |
| `example_translation` | **did not exist** |
| `lemma_fts` | as in CLAUDE.md 5.2 |

---

## Version 2  (Phase 0C quality pass — 2026-11-18/19)

Applies to: `base.db`, `pack_<lang>.db`.  All files must be rebuilt together;
mixing v1 and v2 files is not supported.

### base.db — changes from v1
**`pending_link` table restructured** to narrow concept links to a specific
entry within `(word_lower, pos)`, preventing noun rows from receiving verb
concepts.

```sql
-- v1
CREATE TABLE pending_link (
    lang_code  TEXT NOT NULL,
    word_lower TEXT NOT NULL,
    concept_id INTEGER NOT NULL,
    PRIMARY KEY (lang_code, word_lower, concept_id)
);

-- v2
CREATE TABLE pending_link (
    lang_code  TEXT NOT NULL,
    word_lower TEXT NOT NULL,
    pos        TEXT NOT NULL,     -- NEW: part of speech of the source EN entry
    entry_idx  INTEGER NOT NULL,  -- NEW: 0-based index within (word_lower, pos)
    concept_id INTEGER NOT NULL,
    PRIMARY KEY (lang_code, word_lower, pos, entry_idx, concept_id)
);
CREATE INDEX idx_pending_link_lang_word
    ON pending_link(lang_code, word_lower, pos, entry_idx);  -- NEW index
```

`pending_link` is a **pipeline-only staging table** — it is dropped from
`base_app.db` by `export-app` and is never read by the app.  The app does not
need to handle this change.

### pack_`<lang>`.db — changes from v1

**1. `example` table: `translation_en` removed, `author` added**

```sql
-- v1
CREATE TABLE example (
    id             INTEGER PRIMARY KEY,
    lemma_id       INTEGER NOT NULL,
    concept_id     INTEGER,
    text           TEXT NOT NULL,
    source         TEXT,
    source_id      TEXT,
    translation_en TEXT      -- REMOVED in v2
);

-- v2
CREATE TABLE example (
    id         INTEGER PRIMARY KEY,
    lemma_id   INTEGER NOT NULL,
    concept_id INTEGER,
    text       TEXT NOT NULL,
    source     TEXT,
    source_id  TEXT,
    author     TEXT          -- NEW: Tatoeba sentence author (NULL when unavailable)
);
```

**App impact:** replace any read of `example.translation_en` with a query on
`example_translation` filtered by `lang`.

**2. `example_translation` table added** (new in v2)

```sql
CREATE TABLE example_translation (
    example_id INTEGER NOT NULL,
    lang       TEXT NOT NULL,   -- BCP-47 code, e.g. 'en', 'de'
    text       TEXT NOT NULL,
    source_id  TEXT,
    PRIMARY KEY (example_id, lang)
);
CREATE INDEX idx_example_translation ON example_translation(example_id);
```

**App impact:** to show a translation of an example sentence, query:
```sql
SELECT text FROM example_translation
WHERE example_id = ? AND lang = ?
```

**3. Pack `meta` table: `sources` key added**

```
sources = "kaikki_<lang>.jsonl.gz; tatoeba; freq_<lang>.txt"
```

**App impact:** none — the app does not use the `sources` key.

---

## Version 3  (Phase 0C Round 5b quality pass — 2026-11-20)

Applies to: `base.db`, `pack_<lang>.db`.  All files must be rebuilt together;
mixing v2 and v3 files is not supported.

### base.db — changes from v2

**`pending_link` table: `entry_idx INTEGER` replaced by `entry_key TEXT`**

The previous ordinal `entry_idx` (count of entries seen so far for a given
`(word_lower, pos)` pair) was fragile: any change to the form-of detector that
caused entries to be skipped differently would shift the index and misroute
concepts to the wrong lemma rows.  The new `entry_key` is a stable 12-hex-char
SHA-256 hash of `(word + pos + first_sense_gloss)` computed by
`entry_utils.stable_entry_key()`.  It is content-addressed rather than
positional, so concept assignments survive rebuild changes.

```sql
-- v2
CREATE TABLE pending_link (
    lang_code  TEXT NOT NULL,
    word_lower TEXT NOT NULL,
    pos        TEXT NOT NULL,
    entry_idx  INTEGER NOT NULL,   -- REMOVED: positional, unstable
    concept_id INTEGER NOT NULL,
    PRIMARY KEY (lang_code, word_lower, pos, entry_idx, concept_id)
);

-- v3
CREATE TABLE pending_link (
    lang_code  TEXT NOT NULL,
    word_lower TEXT NOT NULL,
    pos        TEXT NOT NULL,
    entry_key  TEXT NOT NULL,      -- NEW: stable hash of (word, pos, first_gloss)
    concept_id INTEGER NOT NULL,
    PRIMARY KEY (lang_code, word_lower, pos, entry_key, concept_id)
);
```

`pending_link` is a **pipeline-only staging table** — it is dropped from
`base_app.db` by `export-app` and is never read by the app.  The app does not
need to handle this change.

### pack_`<lang>`.db — changes from v2

The v3 `lemma.reading` and `lemma.romaji` columns retain their existing shape.
They now support language-specific lookup values: Japanese kana/Hepburn,
source-attested Mandarin Pinyin/tone-free Pinyin, Korean Hangul/Latin
romanization, Vietnamese native/diacritic-free spellings, and Russian
Cyrillic/Latin transliteration. This is a data-contract clarification, not a
schema-version change; unavailable source readings remain NULL.

**1. `form_index` table added** (new in v3)

Stores inflected and variant forms of core lemmas for app-side morphological
lookup.  Populated with all `forms[]` entries from core lemma Wiktextract
entries, plus the top-20k frequency strings that map to any core lemma.

```sql
CREATE TABLE form_index (
    form            TEXT NOT NULL,
    form_unaccented TEXT NOT NULL,
    lemma_id        INTEGER NOT NULL,
    pos             TEXT,     -- POS tag of this form (from Wiktextract forms[].tags)
    features        TEXT,     -- comma-separated morphological tags
    PRIMARY KEY (form, lemma_id),
    FOREIGN KEY (lemma_id) REFERENCES lemma(id)
);
CREATE INDEX idx_form_index_unaccented ON form_index(form_unaccented);
```

**App impact:** to find a lemma from an inflected form, query:
```sql
SELECT lemma_id FROM form_index
WHERE form_unaccented = text_unaccented(search_string)
```

**2. `lemma_relation` table added** (new in v3)

Stores synonym and antonym links extracted from Wiktionary sense data.
`related_lemma_id` is set to the matching `lemma.id` when found in this pack,
or `NULL` when the related word is not present.

```sql
CREATE TABLE lemma_relation (
    lemma_id         INTEGER NOT NULL,
    relation         TEXT NOT NULL,     -- 'syn' or 'ant'
    related_text     TEXT NOT NULL,
    related_lemma_id INTEGER,           -- NULL if not found in this pack
    sense_hint       TEXT,
    PRIMARY KEY (lemma_id, relation, related_text),
    FOREIGN KEY (lemma_id) REFERENCES lemma(id)
);
CREATE INDEX idx_lemma_relation_lemma ON lemma_relation(lemma_id, relation);
```

**App impact:** to show synonyms for a lemma:
```sql
SELECT related_text, related_lemma_id FROM lemma_relation
WHERE lemma_id = ? AND relation = 'syn'
```

---

## App compatibility rules

- The app must read `meta` as the **first** operation when opening any pack.
- If `schema_version` is unknown, refuse to open the pack with a clear error.
- The app must support the **current** version and may optionally support one
  previous version for in-place upgrades.
- The pipeline never writes packs of mixed versions in a single export run.

## User database version 10

The user database is separate from the dictionary-pack schema above.

**v9 → v10:** `vocab_entries` gains nullable `word_type` and
`example_sentence` columns for custom vocabulary cards. Existing entries are
preserved and receive `NULL` for both fields.
