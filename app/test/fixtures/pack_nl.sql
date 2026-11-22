-- Fixture data for pack_nl.db (Dutch dictionary pack, minimal v3).
--
-- Three headwords covering a key edge case:
--   - kunnen (verb, to be able to) — "kan" is a form of kunnen
--   - kan (noun, a can/jug) — homograph: same surface form as the verb form above
--   - zijn (verb, to be)
--
-- Homograph test: form_index has ('kan', kunnen_id, ...).
-- A search for "kan" should return the form-of result pointing to "kunnen",
-- NOT the headword "kan" noun — the form result lists the target lemma,
-- and the headword is separately shown in the headword results list.
-- Schema matches CLAUDE.md section 5.2 (v3).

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

INSERT INTO meta VALUES('lang',           'nl');
INSERT INTO meta VALUES('schema_version', '3');
INSERT INTO meta VALUES('build_date',     '2026-11-20');
INSERT INTO meta VALUES('build_id',       'fixture-2026-11-20');
INSERT INTO meta VALUES('mode',           'full');
INSERT INTO meta VALUES('sources',        'fixture');

-- ── Lemmas ───────────────────────────────────────────────────────────────────
-- IDs start at 401 to avoid collisions with existing packs.

INSERT INTO lemma VALUES(401, 'kunnen', 'kunnen', 'kunnen', NULL,NULL,'ˈkʏnə(n)', 'verb',NULL,NULL, 15,  1);
-- "kan" (noun) is a homograph: the form 'kan' also appears in form_index
-- pointing to kunnen (verb). Both are independent entries.
INSERT INTO lemma VALUES(402, 'kan',    'kan',    'kan',    NULL,NULL,'kɑn',      'noun','f','de',  800, 1);
INSERT INTO lemma VALUES(403, 'zijn',   'zijn',   'zijn',   NULL,NULL,'zɛɪ̯n',    'verb',NULL,NULL, 2,   1);

-- ── Lemma–concept links ───────────────────────────────────────────────────────

INSERT INTO lemma_concept VALUES(401, 55, 1);  -- kunnen → kunnen.verb (concept 55)
INSERT INTO lemma_concept VALUES(402, 56, 1);  -- kan (noun) → kan.noun.nl (concept 56)
INSERT INTO lemma_concept VALUES(403, 53, 1);  -- zijn → be.verb (concept 53, shared with EN "be" and DE "sein")

-- ── FTS population ────────────────────────────────────────────────────────────

INSERT INTO lemma_fts(rowid, text, text_unaccented, reading, romaji)
  SELECT id, text, text_unaccented, reading, romaji FROM lemma;

-- ── Form index ────────────────────────────────────────────────────────────────
-- Homograph edge case: "kan" is BOTH a noun headword (id=402) AND a verb form
-- of "kunnen" (id=401). The form_index row points to kunnen.
-- Search results should show: form-of result (kunnen) AND headword (kan noun).
INSERT INTO form_index VALUES('kan', 401, 'verb', '1st/3rd person singular present');
