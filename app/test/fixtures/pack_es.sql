-- Fixture data for pack_es.db (Spanish dictionary pack).
--
-- ~50 headwords covering edge cases for Spanish:
--   - ñ in headword text: año, niño, español, señor, mañana
--   - Gender and article (el/la) for every noun
--   - "banco" appears as noun (financial institution, same as EN "bank")
--   - Concept 50 (quaint.adj) intentionally absent → no es translation
-- Schema matches CLAUDE.md section 5.2.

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

INSERT INTO meta VALUES('lang',           'es');
INSERT INTO meta VALUES('schema_version', '3');
INSERT INTO meta VALUES('build_date',     '2026-11-18');
INSERT INTO meta VALUES('build_id',       'fixture-2026-11-20');
INSERT INTO meta VALUES('mode',           'full');
INSERT INTO meta VALUES('sources',        'fixture');

-- ── Lemmas ───────────────────────────────────────────────────────────────────
-- text_sort: lowercase, accented vowels stripped (á→a, é→e, í→i, ó→o, ú→u),
--            ñ kept as-is for sort (sorts after n in Spanish RAE ordering).
-- text_unaccented: same transformation applied to text for search.

-- A range — ñ edge case: año
INSERT INTO lemma VALUES(201, 'agua',       'agua',      'agua',      NULL,NULL,'ˈaɣwa',   'noun','f','el',   135, 1);
INSERT INTO lemma VALUES(202, 'amigo',      'amigo',     'amigo',     NULL,NULL,'aˈmiɣo',  'noun','m','el',   195, 1);
INSERT INTO lemma VALUES(203, 'año',        'año',       'ano',       NULL,NULL,'ˈaɲo',    'noun','m','el',   70,  1);

-- B range
INSERT INTO lemma VALUES(204, 'banco',      'banco',     'banco',     NULL,NULL,'ˈbaŋko',  'noun','m','el',   328, 1);
INSERT INTO lemma VALUES(205, 'boca',       'boca',      'boca',      NULL,NULL,'ˈboka',   'noun','f','la',   350, 1);

-- C range
INSERT INTO lemma VALUES(206, 'casa',       'casa',      'casa',      NULL,NULL,'ˈkasa',   'noun','f','la',   150, 1);
INSERT INTO lemma VALUES(207, 'comer',      'comer',     'comer',     NULL,NULL,'koˈmeɾ',  'verb',NULL,NULL,  285, 1);
INSERT INTO lemma VALUES(208, 'ciudad',     'ciudad',    'ciudad',    NULL,NULL,'θjuˈðað', 'noun','f','la',   175, 1);
INSERT INTO lemma VALUES(209, 'conocer',    'conocer',   'conocer',   NULL,NULL,'koˈnoθeɾ','verb',NULL,NULL,  32,  1);
INSERT INTO lemma VALUES(210, 'coche',      'coche',     'coche',     NULL,NULL,'ˈkotʃe',  'noun','m','el',   185, 1);

-- D range
INSERT INTO lemma VALUES(211, 'día',        'dia',       'dia',       NULL,NULL,'ˈdia',    'noun','m','el',   55,  1);
INSERT INTO lemma VALUES(212, 'dar',        'dar',       'dar',       NULL,NULL,'daɾ',     'verb',NULL,NULL,  35,  1);

-- E range — ñ: español
INSERT INTO lemma VALUES(213, 'español',    'espanol',   'espanol',   NULL,NULL,'espaˈɲol','adj', NULL,NULL,  310, 1);
INSERT INTO lemma VALUES(214, 'escuela',    'escuela',   'escuela',   NULL,NULL,'esˈkwela', 'noun','f','la',  215, 1);

-- G range
INSERT INTO lemma VALUES(215, 'gato',       'gato',      'gato',      NULL,NULL,'ˈɡato',   'noun','m','el',   390, 1);
INSERT INTO lemma VALUES(216, 'ir',         'ir',        'ir',        NULL,NULL,'iɾ',      'verb',NULL,NULL,  12,  1);

-- H range
INSERT INTO lemma VALUES(217, 'hablar',     'hablar',    'hablar',    NULL,NULL,'aˈβlaɾ',  'verb',NULL,NULL,  200, 1);
INSERT INTO lemma VALUES(218, 'hacer',      'hacer',     'hacer',     NULL,NULL,'aˈθeɾ',   'verb',NULL,NULL,  25,  1);
INSERT INTO lemma VALUES(219, 'hombre',     'hombre',    'hombre',    NULL,NULL,'ˈombɾe',  'noun','m','el',   90,  1);

-- L range
INSERT INTO lemma VALUES(220, 'libro',      'libro',     'libro',     NULL,NULL,'ˈliβɾo',  'noun','m','el',   210, 1);
INSERT INTO lemma VALUES(221, 'luz',        'luz',       'luz',       NULL,NULL,'luθ',     'noun','f','la',   118, 1);
INSERT INTO lemma VALUES(222, 'love',       'love',      'love',      NULL,NULL,'laβ',     'noun','f','la',   225, 1);  -- amor, but using amor below

-- actually use the correct word:
DELETE FROM lemma WHERE id = 222;
INSERT INTO lemma VALUES(222, 'amor',       'amor',      'amor',      NULL,NULL,'aˈmoɾ',   'noun','m','el',   225, 1);

-- M range — ñ: mañana
INSERT INTO lemma VALUES(223, 'mañana',     'mañana',    'manana',    NULL,NULL,'maˈɲana',  'noun','f','la',  200, 1);
INSERT INTO lemma VALUES(224, 'mano',       'mano',      'mano',      NULL,NULL,'ˈmano',   'noun','f','la',   160, 1);
INSERT INTO lemma VALUES(225, 'mesa',       'mesa',      'mesa',      NULL,NULL,'ˈmesa',   'noun','f','la',   295, 1);

-- N range — ñ: niño, noche
INSERT INTO lemma VALUES(226, 'niño',       'niño',      'nino',      NULL,NULL,'ˈniɲo',   'noun','m','el',   130, 1);
INSERT INTO lemma VALUES(227, 'nombre',     'nombre',    'nombre',    NULL,NULL,'ˈnombɾe', 'noun','m','el',   100, 1);
INSERT INTO lemma VALUES(228, 'noche',      'noche',     'noche',     NULL,NULL,'ˈnotʃe',  'noun','f','la',   170, 1);

-- O range
INSERT INTO lemma VALUES(229, 'ojo',        'ojo',       'ojo',       NULL,NULL,'ˈoxo',    'noun','m','el',   190, 1);

-- P range
INSERT INTO lemma VALUES(230, 'perro',      'perro',     'perro',     NULL,NULL,'ˈpero',   'noun','m','el',   345, 1);
INSERT INTO lemma VALUES(231, 'puerta',     'puerta',    'puerta',    NULL,NULL,'ˈpweɾta', 'noun','f','la',   265, 1);

-- S range — ñ: señor
INSERT INTO lemma VALUES(232, 'saber',      'saber',     'saber',     NULL,NULL,'saˈβeɾ',  'verb',NULL,NULL,  32,  1);
INSERT INTO lemma VALUES(233, 'señor',      'señor',     'senor',     NULL,NULL,'seˈɲoɾ',  'noun','m','el',   240, 1);

-- T range
INSERT INTO lemma VALUES(234, 'tiempo',     'tiempo',    'tiempo',    NULL,NULL,'ˈtjempo', 'noun','m','el',   60,  1);
INSERT INTO lemma VALUES(235, 'tomar',      'tomar',     'tomar',     NULL,NULL,'toˈmaɾ',  'verb',NULL,NULL,  20,  1);
INSERT INTO lemma VALUES(236, 'trabajo',    'trabajo',   'trabajo',   NULL,NULL,'tɾaˈβaxo','noun','m','el',   65,  1);

-- V range
INSERT INTO lemma VALUES(237, 'ventana',    'ventana',   'ventana',   NULL,NULL,'benˈtana', 'noun','f','la',  275, 1);
INSERT INTO lemma VALUES(238, 'ver',        'ver',       'ver',       NULL,NULL,'beɾ',     'verb',NULL,NULL,  10,  1);
INSERT INTO lemma VALUES(239, 'venir',      'venir',     'venir',     NULL,NULL,'beˈniɾ',  'verb',NULL,NULL,  22,  1);

-- W range (loanwords)
INSERT INTO lemma VALUES(240, 'web',        'web',       'web',       NULL,NULL,'web',     'noun','f','la',   400, 0);

-- Y range
INSERT INTO lemma VALUES(241, 'yo',         'yo',        'yo',        NULL,NULL,'ʝo',      'pron',NULL,NULL,  5,   1);

-- Z range
INSERT INTO lemma VALUES(242, 'zapato',     'zapato',    'zapato',    NULL,NULL,'θaˈpato', 'noun','m','el',   430, 1);

-- E range extra: "estar" (to be, state/location) — for form_index está test
INSERT INTO lemma VALUES(243, 'estar',      'estar',     'estar',     NULL,NULL,'esˈtaɾ',  'verb',NULL,NULL,  4,   1);

-- ── Lemma–concept links ───────────────────────────────────────────────────────

INSERT INTO lemma_concept VALUES(201, 5,  1);  -- agua → water.noun
INSERT INTO lemma_concept VALUES(202, 36, 1);  -- amigo → friend.noun
INSERT INTO lemma_concept VALUES(203, 46, 1);  -- año → year.noun
INSERT INTO lemma_concept VALUES(204, 1,  1);  -- banco → bank.noun.finance
INSERT INTO lemma_concept VALUES(206, 4,  1);  -- casa → house.noun
INSERT INTO lemma_concept VALUES(207, 6,  1);  -- comer → eat.verb
INSERT INTO lemma_concept VALUES(208, 31, 1);  -- ciudad → city.noun
INSERT INTO lemma_concept VALUES(209, 22, 1);  -- conocer → know.verb
INSERT INTO lemma_concept VALUES(210, 33, 1);  -- coche → car.noun
INSERT INTO lemma_concept VALUES(211, 14, 1);  -- día → day.noun
INSERT INTO lemma_concept VALUES(212, 28, 1);  -- dar → give.verb
INSERT INTO lemma_concept VALUES(214, 47, 1);  -- escuela → school.noun
INSERT INTO lemma_concept VALUES(215, 11, 1);  -- gato → cat.noun
INSERT INTO lemma_concept VALUES(216, 7,  1);  -- ir → go.verb
INSERT INTO lemma_concept VALUES(218, 27, 1);  -- hacer → make.verb
INSERT INTO lemma_concept VALUES(220, 12, 1);  -- libro → book.noun
INSERT INTO lemma_concept VALUES(221, 42, 1);  -- luz → light.noun
INSERT INTO lemma_concept VALUES(222, 8,  1);  -- amor → love.noun
INSERT INTO lemma_concept VALUES(224, 18, 1);  -- mano → hand.noun
INSERT INTO lemma_concept VALUES(225, 40, 1);  -- mesa → table.noun
INSERT INTO lemma_concept VALUES(226, 37, 1);  -- niño → child.noun
INSERT INTO lemma_concept VALUES(227, 48, 1);  -- nombre → name.noun
INSERT INTO lemma_concept VALUES(228, 15, 1);  -- noche → night.noun
INSERT INTO lemma_concept VALUES(229, 19, 1);  -- ojo → eye.noun
INSERT INTO lemma_concept VALUES(230, 10, 1);  -- perro → dog.noun
INSERT INTO lemma_concept VALUES(231, 38, 1);  -- puerta → door.noun
INSERT INTO lemma_concept VALUES(232, 22, 1);  -- saber → know.verb
INSERT INTO lemma_concept VALUES(234, 13, 1);  -- tiempo → time.noun
INSERT INTO lemma_concept VALUES(235, 30, 1);  -- tomar → take.verb
INSERT INTO lemma_concept VALUES(236, 16, 1);  -- trabajo → work.noun
INSERT INTO lemma_concept VALUES(237, 39, 1);  -- ventana → window.noun
INSERT INTO lemma_concept VALUES(238, 24, 1);  -- ver → see.verb
INSERT INTO lemma_concept VALUES(239, 25, 1);  -- venir → come.verb
INSERT INTO lemma_concept VALUES(243, 57, 1);  -- estar → estar.verb
-- Concept 50 (quaint.adj) intentionally NOT linked here

-- ── Examples ─────────────────────────────────────────────────────────────────

INSERT INTO example VALUES(301, 204, 1,
  'Fui al banco para abrir una cuenta.',
  'Tatoeba', '32001', 'FixtureAuthor');

INSERT INTO example VALUES(302, 206, 4,
  'Mi casa está cerca de la escuela.',
  'Tatoeba', '32002', 'FixtureAuthor');

-- ── Example translations ──────────────────────────────────────────────────────

INSERT INTO example_translation VALUES(301, 'en', 'I went to the bank to open an account.', '32001en');
INSERT INTO example_translation VALUES(301, 'de', 'Ich ging zur Bank, um ein Konto zu eröffnen.', '32001de');
INSERT INTO example_translation VALUES(302, 'en', 'My house is near the school.', '32002en');

-- ── FTS population ────────────────────────────────────────────────────────────

INSERT INTO lemma_fts(rowid, text, text_unaccented, reading, romaji)
  SELECT id, text, text_unaccented, reading, romaji FROM lemma;

-- ── Form index ────────────────────────────────────────────────────────────────
-- Common irregular Spanish forms:
--   "está" → lemma 243 (estar, verb, 3rd person singular present)
INSERT INTO form_index VALUES('está', 243, 'verb', '3rd person singular present');
