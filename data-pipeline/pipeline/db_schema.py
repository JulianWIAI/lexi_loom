"""SQLite schema creation for base.db and pack_<lang>.db.

Encapsulates all CREATE TABLE / CREATE INDEX / CREATE VIRTUAL TABLE statements
so that build_base.py and build_pack.py stay focused on data transformation.

The schemas must match CLAUDE.md section 5 exactly.  Any change here is a
schema version bump and requires updating the meta.schema_version value in
the calling module.

Architecture position: imported by build_base.py and build_pack.py.
"""

import sqlite3

# Schema version written to meta.schema_version in both database types.
# Increment this whenever any table definition changes.
# Version 2: pending_link gains (pos, entry_idx) columns for per-entry concept
#            linking; example drops translation_en and gains author;
#            example_translation table added.
# Version 3: pending_link.entry_idx (INTEGER ordinal) replaced by entry_key
#            (TEXT stable hash of word+pos+first_gloss) so concept assignments
#            survive form-of detector updates without shifting; form_index and
#            lemma_relation tables added to pack schema.
SCHEMA_VERSION: str = "3"


def create_base_db(conn: sqlite3.Connection) -> None:
    """Create all tables and indexes for base.db.

    Applies the schema from CLAUDE.md section 5.1.  Drops nothing; assumes
    the database file was just created and is empty.

    Args:
        conn: Open SQLite connection to the new base.db file.
    """
    cur = conn.cursor()

    # Enforce foreign key constraints at the connection level.
    cur.execute("PRAGMA foreign_keys = ON")

    # meta: key-value store for database metadata (schema_version, build_date).
    cur.execute("""
        CREATE TABLE meta (
            key   TEXT PRIMARY KEY,
            value TEXT
        )
    """)

    # language: one row per supported language. sort_mode distinguishes
    # Latin-script A-Z ordering from Japanese gojuon ordering.
    cur.execute("""
        CREATE TABLE language (
            code        TEXT PRIMARY KEY,  -- BCP-47 code, e.g. 'en', 'de'
            name_en     TEXT,              -- English name, e.g. 'German'
            name_native TEXT,              -- Native name, e.g. 'Deutsch'
            script      TEXT,              -- Script name, e.g. 'Latin', 'Kana'
            tts_locale  TEXT,              -- Default TTS locale, e.g. 'de-DE'
            sort_mode   TEXT               -- 'alpha' or 'gojuon' (Japanese)
        )
    """)

    # concept: one row per word sense, anchored to an English Wiktionary sense.
    # stable_key must remain stable across pipeline rebuilds so that favorites
    # (stored by concept_id path) survive re-fetches.
    cur.execute("""
        CREATE TABLE concept (
            id         INTEGER PRIMARY KEY,
            stable_key TEXT UNIQUE NOT NULL,  -- 'en:{word}:{pos}:{gloss_hash}'
            gloss_en   TEXT,                  -- English gloss / definition
            pos        TEXT                   -- Part of speech, e.g. 'noun'
        )
    """)

    # category: curated thematic groups (~15 in Phase 0, ~30 in Phase 2).
    cur.execute("""
        CREATE TABLE category (
            id         INTEGER PRIMARY KEY,
            key        TEXT UNIQUE,  -- stable identifier, e.g. 'food'
            sort_order INTEGER,
            icon       TEXT          -- Material icon name shown in the app
        )
    """)

    # category_name: translated names for each category in each UI language.
    cur.execute("""
        CREATE TABLE category_name (
            category_id INTEGER,
            lang        TEXT,       -- BCP-47 UI language code
            name        TEXT,
            PRIMARY KEY (category_id, lang),
            FOREIGN KEY (category_id) REFERENCES category(id)
        )
    """)

    # concept_category: many-to-many between concepts and categories.
    cur.execute("""
        CREATE TABLE concept_category (
            concept_id  INTEGER,
            category_id INTEGER,
            PRIMARY KEY (concept_id, category_id),
            FOREIGN KEY (concept_id)  REFERENCES concept(id),
            FOREIGN KEY (category_id) REFERENCES category(id)
        )
    """)

    # pending_link: temporary staging table written by build_base.py and read
    # by build_pack.py to link target-language lemmas to their concepts.
    # (pos, entry_key) narrow the link to a specific entry within (word_lower, pos)
    # so that noun rows do not receive verb concepts and vice versa.
    # entry_key is a stable 12-hex-char hash of (word, pos, first_gloss) —
    # see entry_utils.stable_entry_key().  For non-EN translation targets the
    # sentinel value "0" is used because the target-language entry order is
    # independent of the English dump and only one entry per (word, pos) is
    # expected for those languages.
    cur.execute("""
        CREATE TABLE pending_link (
            lang_code  TEXT NOT NULL,     -- BCP-47 target language, e.g. 'de'
            word_lower TEXT NOT NULL,     -- lowercased lemma
            pos        TEXT NOT NULL,     -- part of speech of the source EN entry
            entry_key  TEXT NOT NULL,     -- stable hash; replaces ordinal entry_idx
            concept_id INTEGER NOT NULL,
            PRIMARY KEY (lang_code, word_lower, pos, entry_key, concept_id),
            FOREIGN KEY (concept_id) REFERENCES concept(id)
        )
    """)

    # Index for fast lookup of pending links during pack builds.
    cur.execute("""
        CREATE INDEX idx_pending_link_lang_word
            ON pending_link(lang_code, word_lower, pos, entry_key)
    """)

    conn.commit()


def create_pack_db(conn: sqlite3.Connection) -> None:
    """Create all tables, indexes, and the FTS virtual table for a language pack.

    Applies the schema from CLAUDE.md section 5.2.  Assumes the database file
    was just created and is empty.

    Args:
        conn: Open SQLite connection to the new pack_<lang>.db file.
    """
    cur = conn.cursor()

    cur.execute("PRAGMA foreign_keys = ON")

    # meta: key-value store (lang, schema_version, mode, sources).
    cur.execute("""
        CREATE TABLE meta (
            key   TEXT PRIMARY KEY,
            value TEXT
        )
    """)

    # lemma: one row per dictionary headword in this language.
    cur.execute("""
        CREATE TABLE lemma (
            id              INTEGER PRIMARY KEY,
            text            TEXT NOT NULL,     -- display form, e.g. 'Bank'
            text_sort       TEXT NOT NULL,     -- collation key, e.g. 'bank' (de: 'bank')
            text_unaccented TEXT NOT NULL,     -- search key, e.g. 'bank'
            reading         TEXT,              -- Native or source-attested phonetic reading
            romaji          TEXT,              -- Latin lookup form; name retained for schema compatibility
            ipa             TEXT,              -- IPA pronunciation, e.g. '/bæŋk/'
            pos             TEXT,              -- part of speech, e.g. 'noun'
            gender          TEXT,              -- m/f/n/c or NULL
            article         TEXT,              -- 'der'/'die'/'das', 'el'/'la', etc.; NULL for EN
            freq_rank       INTEGER,           -- 1 = most frequent; NULL if not in freq list
            is_core         INTEGER NOT NULL DEFAULT 0  -- 1 if in core 3000 set
        )
    """)

    # lemma_concept: many-to-many between lemmas and concepts in base.db.
    # sense_rank orders multiple concepts for the same lemma (polysemy).
    cur.execute("""
        CREATE TABLE lemma_concept (
            lemma_id   INTEGER NOT NULL,
            concept_id INTEGER NOT NULL,  -- references concept.id in base.db
            sense_rank INTEGER,           -- 1 = primary sense
            PRIMARY KEY (lemma_id, concept_id),
            FOREIGN KEY (lemma_id) REFERENCES lemma(id)
        )
    """)

    # example: one or more example sentences per lemma.
    # translation_en removed (Phase 0C): translations now live in example_translation.
    # author added for Tatoeba CC BY attribution; NULL when sentences_detailed not loaded.
    cur.execute("""
        CREATE TABLE example (
            id         INTEGER PRIMARY KEY,
            lemma_id   INTEGER NOT NULL,
            concept_id INTEGER,          -- optional sense association; NULL = general
            text       TEXT NOT NULL,    -- sentence in this language
            source     TEXT,             -- 'tatoeba'
            source_id  TEXT,             -- Tatoeba sentence_id as text
            author     TEXT,             -- Tatoeba author (NULL when sentences_detailed not available)
            FOREIGN KEY (lemma_id) REFERENCES lemma(id)
        )
    """)

    # example_translation: one row per (example, language) for Tatoeba translations.
    # Replaces the single translation_en column so all our languages are supported.
    cur.execute("""
        CREATE TABLE example_translation (
            example_id INTEGER NOT NULL,
            lang       TEXT NOT NULL,     -- BCP-47 language code, e.g. 'en', 'de'
            text       TEXT NOT NULL,     -- translated sentence text
            source_id  TEXT,              -- Tatoeba sentence_id of the translation
            PRIMARY KEY (example_id, lang)
        )
    """)

    # form_index: inflected and variant forms of core lemmas for app-side lookup.
    # Covers all forms[] from core lemma entries plus the top-20 k frequency
    # strings that map to any core lemma.  Allows the search bar and
    # future morphological lookup to find a lemma from any of its surface forms.
    cur.execute("""
        CREATE TABLE form_index (
            form            TEXT NOT NULL,
            form_unaccented TEXT NOT NULL,
            lemma_id        INTEGER NOT NULL,
            pos             TEXT,     -- POS tag of this form (from Wiktextract forms[].tags)
            features        TEXT,     -- comma-separated morphological tags, e.g. 'plural,nominative'
            PRIMARY KEY (form, lemma_id),
            FOREIGN KEY (lemma_id) REFERENCES lemma(id)
        )
    """)

    # lemma_relation: synonym and antonym links extracted from Wiktionary sense data.
    # related_lemma_id is set post-insert when a matching lemma row is found in
    # this pack; NULL when the related word is not in this pack.
    cur.execute("""
        CREATE TABLE lemma_relation (
            lemma_id         INTEGER NOT NULL,
            relation         TEXT NOT NULL,     -- 'syn' or 'ant'
            related_text     TEXT NOT NULL,     -- text as it appears in Wiktionary
            related_lemma_id INTEGER,           -- NULL if not found in this pack
            sense_hint       TEXT,              -- gloss hint if relation is sense-specific
            PRIMARY KEY (lemma_id, relation, related_text),
            FOREIGN KEY (lemma_id) REFERENCES lemma(id)
        )
    """)

    # lemma_fts: FTS5 content table for prefix-based accent-insensitive search.
    # prefix='2 3 4' indexes 2-, 3- and 4-character prefixes for fast prefix queries.
    # content='lemma' + content_rowid='id' mean FTS data is derived from lemma rows.
    cur.execute("""
        CREATE VIRTUAL TABLE lemma_fts USING fts5 (
            text,
            text_unaccented,
            reading,
            romaji,
            content='lemma',
            content_rowid='id',
            prefix='2 3 4'
        )
    """)

    # Indexes for the most common query patterns.

    # Browse A-Z (is_core filter + sort order).
    cur.execute("""
        CREATE INDEX idx_lemma_sort ON lemma(is_core, text_sort)
    """)

    # Cross-language lookup: find all lemmas for a given concept.
    cur.execute("""
        CREATE INDEX idx_lemma_concept_c ON lemma_concept(concept_id)
    """)

    # Example lookup by lemma.
    cur.execute("""
        CREATE INDEX idx_example_lemma ON example(lemma_id)
    """)

    # Translation lookup by example (used when rendering word detail cards).
    cur.execute("""
        CREATE INDEX idx_example_translation ON example_translation(example_id)
    """)

    # Form lookup by unaccented string for accent-insensitive morphological search.
    cur.execute("""
        CREATE INDEX idx_form_index_unaccented ON form_index(form_unaccented)
    """)

    # Relation lookup by lemma.
    cur.execute("""
        CREATE INDEX idx_lemma_relation_lemma ON lemma_relation(lemma_id, relation)
    """)

    # Frequency-band shelf queries (Explore screen Level 1–6 chips).
    # headwordsForLevel queries WHERE freq_rank BETWEEN ? AND ?.  Without this
    # index SQLite would do a full table scan for each of the 6 chips; with it
    # each query touches only ~500 rows.
    cur.execute("""
        CREATE INDEX idx_lemma_freq ON lemma(freq_rank)
    """)

    conn.commit()


def populate_fts(conn: sqlite3.Connection) -> None:
    """Rebuild the lemma_fts index from the current lemma table contents.

    Must be called after all lemma rows have been inserted into the pack.
    Uses the FTS5 'rebuild' command which re-reads the content table.

    Args:
        conn: Open SQLite connection to a pack_<lang>.db file.
    """
    # The 'rebuild' command re-indexes all rows from the content table (lemma).
    conn.execute("INSERT INTO lemma_fts(lemma_fts) VALUES('rebuild')")
    conn.commit()
