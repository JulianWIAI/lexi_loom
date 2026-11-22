-- Fixture data for pack_fr.db (French dictionary pack, minimal v3).
--
-- Three headwords covering basic French verbs and a noun:
--   - être (verb, to be) — with form_index entry "suis"
--   - avoir (verb, to have)
--   - bonjour (noun, greeting)
-- Schema matches CLAUDE.md section 5.2 (v3: includes form_index and lemma_relation).

CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT);

CREATE TABLE lemma(
  id INTEGER PRIMARY KEY,
  text TEXT NOT NULL,
  text_sort TEXT NOT NULL,
  text_unaccented TEXT NOT NULL,
  reading TEXT,
  romaji TEXT,
  ipa TEXT,
  pos TEXT,
  gender TEXT,
  article TEXT,
  freq_rank INTEGER,
  is_core INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE lemma_concept(
  lemma_id INTEGER,
  concept_id INTEGER,
  sense_rank INTEGER,
  PRIMARY KEY(lemma_id, concept_id)
);

CREATE TABLE example(
  id INTEGER PRIMARY KEY,
  lemma_id INTEGER NOT NULL,
  concept_id INTEGER,
  text TEXT NOT NULL,
  source TEXT,
  source_id TEXT,
  author TEXT
);

CREATE TABLE example_translation(
  example_id INTEGER NOT NULL,
  lang TEXT NOT NULL,
  text TEXT NOT NULL,
  source_id TEXT,
  PRIMARY KEY(example_id, lang)
);

CREATE VIRTUAL TABLE lemma_fts USING fts5(
  text, text_unaccented, reading, romaji,
  content='lemma', content_rowid='id', prefix='2 3 4'
);

-- Optional table: inflected surface forms → headword lemmas (schema v2+).
CREATE TABLE form_index(
  form      TEXT    NOT NULL,
  lemma_id  INTEGER NOT NULL,
  pos       TEXT,
  features  TEXT,
  PRIMARY KEY(form, lemma_id)
);
CREATE INDEX idx_form_index_form ON form_index(form);

-- Optional v3 table: synonym / antonym links between lemmas.
CREATE TABLE lemma_relation(
  lemma_id         INTEGER NOT NULL,
  relation         TEXT    NOT NULL,  -- 'syn' | 'ant'
  related_text     TEXT    NOT NULL,
  related_lemma_id INTEGER,
  sense_hint       TEXT,
  PRIMARY KEY(lemma_id, related_lemma_id, relation)
);
CREATE INDEX idx_lemma_relation_lemma ON lemma_relation(lemma_id);

CREATE INDEX idx_lemma_sort      ON lemma(is_core, text_sort);
CREATE INDEX idx_lemma_freq      ON lemma(freq_rank);
CREATE INDEX idx_lemma_text      ON lemma(text);
CREATE INDEX idx_lemma_concept_c ON lemma_concept(concept_id);
CREATE INDEX idx_example_lemma   ON example(lemma_id);

-- ── Meta ─────────────────────────────────────────────────────────────────────

INSERT INTO meta VALUES('lang',           'fr');
INSERT INTO meta VALUES('schema_version', '3');
INSERT INTO meta VALUES('build_date',     '2026-11-20');
INSERT INTO meta VALUES('build_id',       'fixture-2026-11-20');
INSERT INTO meta VALUES('mode',           'full');
INSERT INTO meta VALUES('sources',        'fixture');

-- ── Lemmas ───────────────────────────────────────────────────────────────────
-- Columns: id, text, text_sort, text_unaccented, reading, romaji, ipa,
--          pos, gender, article, freq_rank, is_core

-- IDs start at 301 to avoid collisions with pack_en (1–51), pack_de (101–151),
-- pack_es (201–243).
INSERT INTO lemma VALUES(301, 'être',    'etre',    'etre',    NULL,NULL,'ɛtʁ',    'verb',NULL,NULL, 1,  1);
INSERT INTO lemma VALUES(302, 'avoir',   'avoir',   'avoir',   NULL,NULL,'avwaʁ',  'verb',NULL,NULL, 2,  1);
INSERT INTO lemma VALUES(303, 'bonjour', 'bonjour', 'bonjour', NULL,NULL,'bɔ̃ʒuʁ', 'noun','m','le',  50, 1);

-- ── Lemma–concept links ───────────────────────────────────────────────────────

INSERT INTO lemma_concept VALUES(301, 54, 1);  -- être → etre.verb (concept 54)
INSERT INTO lemma_concept VALUES(302, 28, 1);  -- avoir → give.verb (closest available; placeholder)
INSERT INTO lemma_concept VALUES(303, 48, 1);  -- bonjour → name.noun (placeholder; no greeting concept in base)

-- ── FTS population ────────────────────────────────────────────────────────────

INSERT INTO lemma_fts(rowid, text, text_unaccented, reading, romaji)
  SELECT id, text, text_unaccented, reading, romaji FROM lemma;

-- ── Form index ────────────────────────────────────────────────────────────────
-- Common irregular French forms:
--   "suis" → lemma 301 (être, verb, 1st person singular present)
INSERT INTO form_index VALUES('suis', 301, 'verb', '1st person singular present');
