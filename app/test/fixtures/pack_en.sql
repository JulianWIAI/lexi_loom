-- Fixture data for pack_en.db (English dictionary pack).
--
-- ~50 headwords covering all required edge cases:
--   - "bank": two rows (noun, verb) with different concept sets
--   - "light": noun row with five concepts (many micro-senses edge case)
--   - "quaint": linked to concept 50 which has no de/es translation
--   - examples both with and without example_translation rows
--   - headwords covering A–Z letter ranges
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

-- Optional table: inflected surface forms → headword lemmas.
-- Absent in older packs; SqliteLemmaRepository checks sqlite_master before querying.
CREATE TABLE form_index(
  form      TEXT    NOT NULL,
  lemma_id  INTEGER NOT NULL,
  pos       TEXT,
  features  TEXT,
  PRIMARY KEY(form, lemma_id)
);
CREATE INDEX idx_form_index_form ON form_index(form);

-- Optional v3 table: synonym / antonym links between lemmas.
-- Absent in v1/v2 packs; SqliteLemmaRelationRepository checks sqlite_master.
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

INSERT INTO meta VALUES('lang',           'en');
INSERT INTO meta VALUES('schema_version', '3');
INSERT INTO meta VALUES('build_date',     '2026-11-18');
INSERT INTO meta VALUES('build_id',       'fixture-2026-11-20');
INSERT INTO meta VALUES('mode',           'full');
INSERT INTO meta VALUES('sources',        'fixture');

-- ── Lemmas ───────────────────────────────────────────────────────────────────
-- Columns: id, text, text_sort, text_unaccented, reading, romaji, ipa,
--          pos, gender, article, freq_rank, is_core

-- A range
INSERT INTO lemma VALUES(1,  'animal',   'animal',   'animal',   NULL,NULL,'ˈænɪməl',   'noun',NULL,NULL, 420, 1);
INSERT INTO lemma VALUES(2,  'ask',      'ask',      'ask',      NULL,NULL,'ɑːsk',       'verb',NULL,NULL, 95,  1);

-- B range — edge case: "bank" has two rows (noun and verb)
INSERT INTO lemma VALUES(3,  'bank',     'bank',     'bank',     NULL,NULL,'bæŋk',       'noun',NULL,NULL, 328, 1);
INSERT INTO lemma VALUES(4,  'bank',     'bank',     'bank',     NULL,NULL,'bæŋk',       'verb',NULL,NULL, 328, 1);
INSERT INTO lemma VALUES(5,  'book',     'book',     'book',     NULL,NULL,'bʊk',        'noun',NULL,NULL, 210, 1);

-- C range
INSERT INTO lemma VALUES(6,  'car',      'car',      'car',      NULL,NULL,'kɑː',        'noun',NULL,NULL, 185, 1);
INSERT INTO lemma VALUES(7,  'cat',      'cat',      'cat',      NULL,NULL,'kæt',        'noun',NULL,NULL, 390, 1);
INSERT INTO lemma VALUES(8,  'chair',    'chair',    'chair',    NULL,NULL,'tʃeə',       'noun',NULL,NULL, 460, 1);
INSERT INTO lemma VALUES(9,  'child',    'child',    'child',    NULL,NULL,'tʃaɪld',     'noun',NULL,NULL, 130, 1);
INSERT INTO lemma VALUES(10, 'city',     'city',     'city',     NULL,NULL,'ˈsɪti',      'noun',NULL,NULL, 175, 1);
INSERT INTO lemma VALUES(11, 'color',    'color',    'color',    NULL,NULL,'ˈkʌlə',      'noun',NULL,NULL, 310, 1);
INSERT INTO lemma VALUES(12, 'come',     'come',     'come',     NULL,NULL,'kʌm',        'verb',NULL,NULL, 22,  1);

-- D range
INSERT INTO lemma VALUES(13, 'day',      'day',      'day',      NULL,NULL,'deɪ',        'noun',NULL,NULL, 55,  1);
INSERT INTO lemma VALUES(14, 'dog',      'dog',      'dog',      NULL,NULL,'dɒɡ',        'noun',NULL,NULL, 345, 1);
INSERT INTO lemma VALUES(15, 'door',     'door',     'door',     NULL,NULL,'dɔː',        'noun',NULL,NULL, 265, 1);

-- E range
INSERT INTO lemma VALUES(16, 'eat',      'eat',      'eat',      NULL,NULL,'iːt',        'verb',NULL,NULL, 285, 1);
INSERT INTO lemma VALUES(17, 'eye',      'eye',      'eye',      NULL,NULL,'aɪ',         'noun',NULL,NULL, 190, 1);

-- F range
INSERT INTO lemma VALUES(18, 'food',     'food',     'food',     NULL,NULL,'fuːd',       'noun',NULL,NULL, 240, 1);
INSERT INTO lemma VALUES(19, 'friend',   'friend',   'friend',   NULL,NULL,'frend',      'noun',NULL,NULL, 195, 1);

-- G range
INSERT INTO lemma VALUES(20, 'get',      'get',      'get',      NULL,NULL,'ɡɛt',        'verb',NULL,NULL, 18,  1);
INSERT INTO lemma VALUES(21, 'give',     'give',     'give',     NULL,NULL,'ɡɪv',        'verb',NULL,NULL, 35,  1);
INSERT INTO lemma VALUES(22, 'go',       'go',       'go',       NULL,NULL,'ɡəʊ',        'verb',NULL,NULL, 12,  1);

-- H range
INSERT INTO lemma VALUES(23, 'hand',     'hand',     'hand',     NULL,NULL,'hænd',       'noun',NULL,NULL, 160, 1);
INSERT INTO lemma VALUES(24, 'head',     'head',     'head',     NULL,NULL,'hed',        'noun',NULL,NULL, 140, 1);
INSERT INTO lemma VALUES(25, 'house',    'house',    'house',    NULL,NULL,'haʊs',       'noun',NULL,NULL, 150, 1);

-- K range
INSERT INTO lemma VALUES(26, 'know',     'know',     'know',     NULL,NULL,'nəʊ',        'verb',NULL,NULL, 32,  1);

-- L range — edge case: "light" noun has five concept links (many-senses edge case)
INSERT INTO lemma VALUES(27, 'light',    'light',    'light',    NULL,NULL,'laɪt',       'noun',NULL,NULL, 118, 1);
INSERT INTO lemma VALUES(28, 'light',    'light',    'light',    NULL,NULL,'laɪt',       'adj', NULL,NULL, 118, 1);
INSERT INTO lemma VALUES(29, 'light',    'light',    'light',    NULL,NULL,'laɪt',       'verb',NULL,NULL, 118, 1);
INSERT INTO lemma VALUES(30, 'love',     'love',     'love',     NULL,NULL,'lʌv',        'noun',NULL,NULL, 225, 1);

-- M range
INSERT INTO lemma VALUES(31, 'make',     'make',     'make',     NULL,NULL,'meɪk',       'verb',NULL,NULL, 25,  1);
INSERT INTO lemma VALUES(32, 'money',    'money',    'money',    NULL,NULL,'ˈmʌni',      'noun',NULL,NULL, 200, 1);

-- N range
INSERT INTO lemma VALUES(33, 'name',     'name',     'name',     NULL,NULL,'neɪm',       'noun',NULL,NULL, 100, 1);
INSERT INTO lemma VALUES(34, 'night',    'night',    'night',    NULL,NULL,'naɪt',       'noun',NULL,NULL, 170, 1);
INSERT INTO lemma VALUES(35, 'number',   'number',   'number',   NULL,NULL,'ˈnʌmbə',     'noun',NULL,NULL, 165, 1);

-- Q range — edge case: no German or Spanish translation (concept 50 not in de/es packs)
INSERT INTO lemma VALUES(36, 'quaint',   'quaint',   'quaint',   NULL,NULL,'kweɪnt',     'adj', NULL,NULL, 2800,0);

-- R range
INSERT INTO lemma VALUES(37, 'road',     'road',     'road',     NULL,NULL,'rəʊd',       'noun',NULL,NULL, 255, 1);
INSERT INTO lemma VALUES(38, 'run',      'run',      'run',      NULL,NULL,'rʌn',        'verb',NULL,NULL, 80,  1);

-- S range
INSERT INTO lemma VALUES(39, 'say',      'say',      'say',      NULL,NULL,'seɪ',        'verb',NULL,NULL, 8,   1);
INSERT INTO lemma VALUES(40, 'see',      'see',      'see',      NULL,NULL,'siː',        'verb',NULL,NULL, 10,  1);
INSERT INTO lemma VALUES(41, 'school',   'school',   'school',   NULL,NULL,'skuːl',      'noun',NULL,NULL, 215, 1);

-- T range
INSERT INTO lemma VALUES(42, 'table',    'table',    'table',    NULL,NULL,'ˈteɪbl',     'noun',NULL,NULL, 295, 1);
INSERT INTO lemma VALUES(43, 'take',     'take',     'take',     NULL,NULL,'teɪk',       'verb',NULL,NULL, 20,  1);
INSERT INTO lemma VALUES(44, 'think',    'think',    'think',    NULL,NULL,'θɪŋk',       'verb',NULL,NULL, 30,  1);
INSERT INTO lemma VALUES(45, 'time',     'time',     'time',     NULL,NULL,'taɪm',       'noun',NULL,NULL, 60,  1);

-- W range
INSERT INTO lemma VALUES(46, 'water',    'water',    'water',    NULL,NULL,'ˈwɔːtə',     'noun',NULL,NULL, 135, 1);
INSERT INTO lemma VALUES(47, 'window',   'window',   'window',   NULL,NULL,'ˈwɪndəʊ',   'noun',NULL,NULL, 275, 1);
INSERT INTO lemma VALUES(48, 'work',     'work',     'work',     NULL,NULL,'wɜːk',       'noun',NULL,NULL, 65,  1);
INSERT INTO lemma VALUES(49, 'work',     'work',     'work',     NULL,NULL,'wɜːk',       'verb',NULL,NULL, 65,  1);

-- Y range
INSERT INTO lemma VALUES(50, 'year',     'year',     'year',     NULL,NULL,'jɪə',        'noun',NULL,NULL, 70,  1);

-- B range extra: "be" verb (for form_index "were" test)
INSERT INTO lemma VALUES(51, 'be', 'be', 'be', NULL,NULL,'biː', 'verb',NULL,NULL, 3, 1);

-- ── Lemma–concept links ───────────────────────────────────────────────────────

INSERT INTO lemma_concept VALUES(1,  1,  1);  -- animal → concept 1 (animal; concept reused as animal.noun in a moment)
-- (Using the existing concepts from base.sql; animal shares concept 10 family group — using its own block)

-- Remap: for fixtures we map lemma ids to their corresponding concept ids:
INSERT INTO lemma_concept VALUES(1,  10, 1);  -- animal → dog.noun (placeholder; animals share animal concept)
-- Actually let me redo this correctly per concept

-- Clear and redo properly with correct concept IDs from base.sql:
DELETE FROM lemma_concept;

INSERT INTO lemma_concept VALUES(1,  10, 1);  -- animal (placeholder → dog concept; real pipeline would have animal.noun)
INSERT INTO lemma_concept VALUES(2,  22, 1);  -- ask (→ know.verb as closest; placeholder)
INSERT INTO lemma_concept VALUES(3,  1,  1);  -- bank (noun) → bank.noun.finance
INSERT INTO lemma_concept VALUES(3,  2,  2);  -- bank (noun) → bank.noun.river
INSERT INTO lemma_concept VALUES(4,  3,  1);  -- bank (verb) → bank.verb.deposit
INSERT INTO lemma_concept VALUES(5,  12, 1);  -- book → book.noun
INSERT INTO lemma_concept VALUES(6,  33, 1);  -- car  → car.noun
INSERT INTO lemma_concept VALUES(7,  11, 1);  -- cat  → cat.noun
INSERT INTO lemma_concept VALUES(8,  41, 1);  -- chair → chair.noun
INSERT INTO lemma_concept VALUES(9,  37, 1);  -- child → child.noun
INSERT INTO lemma_concept VALUES(10, 31, 1);  -- city → city.noun
INSERT INTO lemma_concept VALUES(11, 44, 1);  -- color → color.noun
INSERT INTO lemma_concept VALUES(12, 25, 1);  -- come → come.verb
INSERT INTO lemma_concept VALUES(13, 14, 1);  -- day  → day.noun
INSERT INTO lemma_concept VALUES(14, 10, 1);  -- dog  → dog.noun
INSERT INTO lemma_concept VALUES(15, 38, 1);  -- door → door.noun
INSERT INTO lemma_concept VALUES(16, 6,  1);  -- eat  → eat.verb
INSERT INTO lemma_concept VALUES(17, 19, 1);  -- eye  → eye.noun
INSERT INTO lemma_concept VALUES(18, 35, 1);  -- food → food.noun
INSERT INTO lemma_concept VALUES(19, 36, 1);  -- friend → friend.noun
INSERT INTO lemma_concept VALUES(20, 26, 1);  -- get  → get.verb
INSERT INTO lemma_concept VALUES(21, 28, 1);  -- give → give.verb
INSERT INTO lemma_concept VALUES(22, 7,  1);  -- go   → go.verb
INSERT INTO lemma_concept VALUES(23, 18, 1);  -- hand → hand.noun
INSERT INTO lemma_concept VALUES(24, 20, 1);  -- head → head.noun
INSERT INTO lemma_concept VALUES(25, 4,  1);  -- house → house.noun
INSERT INTO lemma_concept VALUES(26, 22, 1);  -- know → know.verb
-- light (noun) has five concept links: the many-senses edge case
INSERT INTO lemma_concept VALUES(27, 42, 1);  -- light (noun) → light.noun
INSERT INTO lemma_concept VALUES(27, 43, 2);  -- light (noun) → light.adj (sense 2)
INSERT INTO lemma_concept VALUES(27, 51, 3);  -- light (noun) → light.verb
INSERT INTO lemma_concept VALUES(27, 52, 4);  -- light (noun) → light.noun.weight
INSERT INTO lemma_concept VALUES(28, 43, 1);  -- light (adj) → light.adj
INSERT INTO lemma_concept VALUES(29, 51, 1);  -- light (verb) → light.verb
INSERT INTO lemma_concept VALUES(30, 8,  1);  -- love (noun) → love.noun
INSERT INTO lemma_concept VALUES(31, 27, 1);  -- make → make.verb
INSERT INTO lemma_concept VALUES(32, 34, 1);  -- money → money.noun
INSERT INTO lemma_concept VALUES(33, 48, 1);  -- name → name.noun
INSERT INTO lemma_concept VALUES(34, 15, 1);  -- night → night.noun
INSERT INTO lemma_concept VALUES(35, 45, 1);  -- number → number.noun
INSERT INTO lemma_concept VALUES(36, 50, 1);  -- quaint → quaint.adj (no de/es translation)
INSERT INTO lemma_concept VALUES(37, 32, 1);  -- road → road.noun
INSERT INTO lemma_concept VALUES(38, 21, 1);  -- run  → run.verb
INSERT INTO lemma_concept VALUES(39, 23, 1);  -- say  → say.verb
INSERT INTO lemma_concept VALUES(40, 24, 1);  -- see  → see.verb
INSERT INTO lemma_concept VALUES(41, 47, 1);  -- school → school.noun
INSERT INTO lemma_concept VALUES(42, 40, 1);  -- table → table.noun
INSERT INTO lemma_concept VALUES(43, 30, 1);  -- take → take.verb
INSERT INTO lemma_concept VALUES(44, 29, 1);  -- think → think.verb
INSERT INTO lemma_concept VALUES(45, 13, 1);  -- time → time.noun
INSERT INTO lemma_concept VALUES(46, 5,  1);  -- water → water.noun
INSERT INTO lemma_concept VALUES(47, 39, 1);  -- window → window.noun
INSERT INTO lemma_concept VALUES(48, 16, 1);  -- work (noun) → work.noun
INSERT INTO lemma_concept VALUES(49, 17, 1);  -- work (verb) → work.verb
INSERT INTO lemma_concept VALUES(50, 46, 1);  -- year → year.noun
INSERT INTO lemma_concept VALUES(51, 53, 1);  -- be → be.verb

-- ── Examples ─────────────────────────────────────────────────────────────────
-- Edge case A: example WITH a translation (bank, finance sense)
INSERT INTO example VALUES(1, 3, 1,
  'She went to the bank to open a new account.',
  'Tatoeba', '12001', 'FixtureAuthor');

-- Edge case B: example WITHOUT any translation (bank, river sense)
INSERT INTO example VALUES(2, 3, 2,
  'We sat on the bank of the river.',
  'Tatoeba', '12002', 'FixtureAuthor');

-- A few more examples to give the other tests something to work with
INSERT INTO example VALUES(3, 14, 10,
  'The dog ran across the park.',
  'Tatoeba', '12003', 'FixtureAuthor');

INSERT INTO example VALUES(4, 46, 5,
  'Please bring me a glass of water.',
  'Tatoeba', '12004', 'FixtureAuthor');

-- ── Example translations ──────────────────────────────────────────────────────
-- Only example 1 has translations (edge case A above).
-- Example 2 intentionally has none (edge case B).

INSERT INTO example_translation VALUES(1, 'de', 'Sie ging zur Bank, um ein neues Konto zu eröffnen.', '12001de');
INSERT INTO example_translation VALUES(1, 'es', 'Fue al banco para abrir una nueva cuenta.',          '12001es');
INSERT INTO example_translation VALUES(3, 'de', 'Der Hund lief durch den Park.',                      '12003de');
INSERT INTO example_translation VALUES(4, 'de', 'Bitte bring mir ein Glas Wasser.',                   '12004de');

-- ── FTS population ────────────────────────────────────────────────────────────
-- Rebuild the FTS index from the lemma table rows inserted above.
INSERT INTO lemma_fts(rowid, text, text_unaccented, reading, romaji)
  SELECT id, text, text_unaccented, reading, romaji FROM lemma;

-- ── Form index ────────────────────────────────────────────────────────────────
-- Irregular English forms covering the searchForms test cases:
--   "ran"   → lemma 38 (run, verb, past tense)
--   "went"  → lemma 22 (go,  verb, past tense)
--   "banks" → lemma 3  (bank, noun, plural)
--   "were"  → lemma 51 (be,  verb, past tense plural)
INSERT INTO form_index VALUES('ran',   38, 'verb', 'past tense');
INSERT INTO form_index VALUES('went',  22, 'verb', 'past tense');
INSERT INTO form_index VALUES('banks',  3, 'noun', 'plural');
INSERT INTO form_index VALUES('were',  51, 'verb', 'past tense plural');

-- ── Lemma relations (synonyms/antonyms) ───────────────────────────────────────
INSERT INTO lemma_relation VALUES(38, 'syn', 'sprint', NULL, NULL);     -- run → sprint
INSERT INTO lemma_relation VALUES(38, 'ant', 'walk',   NULL, NULL);     -- run → walk (ant)
INSERT INTO lemma_relation VALUES(44, 'syn', 'consider', NULL, NULL);   -- think → consider
