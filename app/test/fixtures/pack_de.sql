-- Fixture data for pack_de.db (German dictionary pack).
--
-- ~50 headwords covering edge cases for German:
--   - Umlauts: ä, ö, ü in headword text and sort keys
--   - Gender and article (der/die/das) for every noun
--   - "Bank" (noun, two rows: die Bank = financial, das Bank = bench/river)
--   - "Hand" (die Hand) with an example
--   - "Schloss" is intentionally omitted (inflected-form edge case tested in
--     data-pipeline; fixture packs are headword-only by design)
--   - Concept 50 (quaint.adj) intentionally absent → no de translation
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
-- Absent in v1 packs; SqliteLemmaRepository checks sqlite_master before querying.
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

INSERT INTO meta VALUES('lang',           'de');
INSERT INTO meta VALUES('schema_version', '3');
INSERT INTO meta VALUES('build_date',     '2026-11-18');
INSERT INTO meta VALUES('build_id',       'fixture-2026-11-20');
INSERT INTO meta VALUES('mode',           'full');
INSERT INTO meta VALUES('sources',        'fixture');

-- ── Lemmas ───────────────────────────────────────────────────────────────────
-- text_sort:        lowercase, umlauts expanded (ä→ae, ö→oe, ü→ue, ß→ss) for A-Z ordering.
-- text_unaccented:  diacritics stripped to base letter (ä→a, ö→o, ü→u);
--                   non-decomposable chars also substituted (ß→ss, æ→ae, ø→o, œ→oe…)
--                   per the P1 normalizer fix.  NOT the same as text_sort for umlaut words
--                   (ü→u vs ü→ue), but identical for ß words (both →ss).

-- A range
INSERT INTO lemma VALUES(101, 'Auge',       'auge',      'auge',      NULL,NULL,'ˈaʊɡə',   'noun','n','das',  190, 1);
INSERT INTO lemma VALUES(102, 'Auto',       'auto',      'auto',      NULL,NULL,'ˈaʊto',   'noun','n','das',  185, 1);
INSERT INTO lemma VALUES(103, 'Arbeit',     'arbeit',    'arbeit',    NULL,NULL,'ˈarbaɪt', 'noun','f','die',  65,  1);

-- B range — edge case: "Bank" has two distinct noun rows (different gender/sense)
INSERT INTO lemma VALUES(104, 'Bank',       'bank',      'bank',      NULL,NULL,'baŋk',    'noun','f','die',  328, 1); -- financial
INSERT INTO lemma VALUES(105, 'Bank',       'bank',      'bank',      NULL,NULL,'baŋk',    'noun','n','das',  328, 1); -- bench/river
INSERT INTO lemma VALUES(106, 'Buch',       'buch',      'buch',      NULL,NULL,'buːx',    'noun','n','das',  210, 1);

-- C range
INSERT INTO lemma VALUES(107, 'Computer',   'computer',  'computer',  NULL,NULL,'kɔmˈpjuːtɐ','noun','m','der',300, 1);

-- D range
INSERT INTO lemma VALUES(108, 'denken',     'denken',    'denken',    NULL,NULL,'ˈdɛŋkən', 'verb',NULL,NULL,  30,  1);
INSERT INTO lemma VALUES(109, 'Ding',       'ding',      'ding',      NULL,NULL,'dɪŋ',     'noun','n','das',  150, 1);
INSERT INTO lemma VALUES(110, 'dort',       'dort',      'dort',      NULL,NULL,'dɔrt',    'adv', NULL,NULL,  120, 1);

-- E range
INSERT INTO lemma VALUES(111, 'essen',      'essen',     'essen',     NULL,NULL,'ˈɛsən',   'verb',NULL,NULL,  285, 1);
INSERT INTO lemma VALUES(112, 'Essen',      'essen',     'essen',     NULL,NULL,'ˈɛsən',   'noun','n','das',  285, 1);

-- F range
INSERT INTO lemma VALUES(113, 'Freund',     'freund',    'freund',    NULL,NULL,'fʁɔʏnt',  'noun','m','der',  195, 1);
INSERT INTO lemma VALUES(114, 'Frau',       'frau',      'frau',      NULL,NULL,'fʁaʊ',    'noun','f','die',  110, 1);

-- G range
INSERT INTO lemma VALUES(115, 'gehen',      'gehen',     'gehen',     NULL,NULL,'ˈɡeːən',  'verb',NULL,NULL,  12,  1);
INSERT INTO lemma VALUES(116, 'geben',      'geben',     'geben',     NULL,NULL,'ˈɡeːbən', 'verb',NULL,NULL,  35,  1);

-- H range — umlauts present in headwords below
INSERT INTO lemma VALUES(117, 'Hand',       'hand',      'hand',      NULL,NULL,'hant',    'noun','f','die',  160, 1);
INSERT INTO lemma VALUES(118, 'Haus',       'haus',      'haus',      NULL,NULL,'haʊs',    'noun','n','das',  150, 1);
INSERT INTO lemma VALUES(119, 'Hund',       'hund',      'hund',      NULL,NULL,'hʊnt',    'noun','m','der',  345, 1);

-- J range — umlaut edge case
INSERT INTO lemma VALUES(120, 'Jahr',       'jahr',      'jahr',      NULL,NULL,'jaːɐ̯',   'noun','n','das',  70,  1);

-- K range
INSERT INTO lemma VALUES(121, 'kommen',     'kommen',    'kommen',    NULL,NULL,'ˈkɔmən',  'verb',NULL,NULL,  22,  1);
INSERT INTO lemma VALUES(122, 'Kind',       'kind',      'kind',      NULL,NULL,'kɪnt',    'noun','n','das',  130, 1);
INSERT INTO lemma VALUES(123, 'Kopf',       'kopf',      'kopf',      NULL,NULL,'kɔpf',    'noun','m','der',  140, 1);
INSERT INTO lemma VALUES(124, 'Katze',      'katze',     'katze',     NULL,NULL,'ˈkatsə',  'noun','f','die',  390, 1);

-- L range — umlaut: Lösung
INSERT INTO lemma VALUES(125, 'Licht',      'licht',     'licht',     NULL,NULL,'lɪçt',    'noun','n','das',  118, 1);
INSERT INTO lemma VALUES(126, 'Liebe',      'liebe',     'liebe',     NULL,NULL,'ˈliːbə',  'noun','f','die',  225, 1);
INSERT INTO lemma VALUES(127, 'Lösung',     'loesung',   'losung',    NULL,NULL,'ˈløːzʊŋ', 'noun','f','die',  430, 1);

-- M range
INSERT INTO lemma VALUES(128, 'machen',     'machen',    'machen',    NULL,NULL,'ˈmaxən',  'verb',NULL,NULL,  25,  1);
INSERT INTO lemma VALUES(129, 'Mensch',     'mensch',    'mensch',    NULL,NULL,'mɛnʃ',    'noun','m','der',  80,  1);

-- N range — umlaut: Nächte (sort key uses ae expansion)
INSERT INTO lemma VALUES(130, 'Nacht',      'nacht',     'nacht',     NULL,NULL,'naxt',    'noun','f','die',  170, 1);
INSERT INTO lemma VALUES(131, 'Name',       'name',      'name',      NULL,NULL,'ˈnaːmə',  'noun','m','der',  100, 1);

-- R range
INSERT INTO lemma VALUES(132, 'Raum',       'raum',      'raum',      NULL,NULL,'ʁaʊm',    'noun','m','der',  280, 1);
INSERT INTO lemma VALUES(133, 'reden',      'reden',     'reden',     NULL,NULL,'ˈʁeːdən', 'verb',NULL,NULL,  200, 1);

-- S range — umlaut: Schüler, Straße
INSERT INTO lemma VALUES(134, 'sagen',      'sagen',     'sagen',     NULL,NULL,'ˈzaːɡən', 'verb',NULL,NULL,  8,   1);
INSERT INTO lemma VALUES(135, 'sehen',      'sehen',     'sehen',     NULL,NULL,'ˈzeːən',  'verb',NULL,NULL,  10,  1);
INSERT INTO lemma VALUES(136, 'Schule',     'schule',    'schule',    NULL,NULL,'ˈʃuːlə',  'noun','f','die',  215, 1);
INSERT INTO lemma VALUES(137, 'Straße',     'strasse',   'strasse',   NULL,NULL,'ˈʃtʁaːsə','noun','f','die',  255, 1);
INSERT INTO lemma VALUES(138, 'Schüler',    'schueler',  'schuler',   NULL,NULL,'ˈʃyːlɐ',  'noun','m','der',  420, 1);

-- T range
INSERT INTO lemma VALUES(139, 'Tisch',      'tisch',     'tisch',     NULL,NULL,'tɪʃ',     'noun','m','der',  295, 1);
INSERT INTO lemma VALUES(140, 'Tür',        'tuer',      'tur',       NULL,NULL,'tyːɐ̯',   'noun','f','die',  265, 1);
INSERT INTO lemma VALUES(141, 'Tag',        'tag',       'tag',       NULL,NULL,'taːk',    'noun','m','der',  55,  1);

-- W range — umlaut: Wörterbuch
INSERT INTO lemma VALUES(142, 'Wasser',     'wasser',    'wasser',    NULL,NULL,'ˈvasɐ',   'noun','n','das',  135, 1);
INSERT INTO lemma VALUES(143, 'wissen',     'wissen',    'wissen',    NULL,NULL,'ˈvɪsən',  'verb',NULL,NULL,  32,  1);
INSERT INTO lemma VALUES(144, 'Wörterbuch', 'woerterbuch','worterbuch', NULL,NULL,'ˈvœʁtɐˌbuːx','noun','n','das',500,0);
INSERT INTO lemma VALUES(145, 'Weg',        'weg',       'weg',       NULL,NULL,'veːk',    'noun','m','der',  260, 1);

-- Z range — umlaut: zügellos (edge: sort key z→z, no expansion needed)
INSERT INTO lemma VALUES(146, 'Zeit',       'zeit',      'zeit',      NULL,NULL,'tsaɪt',   'noun','f','die',  60,  1);
INSERT INTO lemma VALUES(147, 'Zug',        'zug',       'zug',       NULL,NULL,'tsuːk',   'noun','m','der',  310, 1);

-- Ö range (sort after o in German alphabetical order, before p; sort_key = oe*)
INSERT INTO lemma VALUES(148, 'öffnen',     'oeffnen',   'offnen',    NULL,NULL,'ˈœfnən',  'verb',NULL,NULL,  350, 1);

-- Ü range
INSERT INTO lemma VALUES(149, 'über',       'ueber',     'uber',      NULL,NULL,'ˈyːbɐ',   'prep',NULL,NULL,  40,  1);

-- Ä range
INSERT INTO lemma VALUES(150, 'Ärger',      'aerger',    'arger',     NULL,NULL,'ˈɛʁɡɐ',   'noun','m','der',  380, 1);

-- S range extra: "sein" (to be) — for form_index ist/sind test
INSERT INTO lemma VALUES(151, 'sein',       'sein',      'sein',      NULL,NULL,'zaɪ̯n',   'verb',NULL,NULL,  1,   1);

-- ── Lemma–concept links ───────────────────────────────────────────────────────

INSERT INTO lemma_concept VALUES(101, 19, 1);  -- Auge  → eye.noun
INSERT INTO lemma_concept VALUES(102, 33, 1);  -- Auto  → car.noun
INSERT INTO lemma_concept VALUES(103, 16, 1);  -- Arbeit → work.noun
INSERT INTO lemma_concept VALUES(104, 1,  1);  -- Bank (fin.) → bank.noun.finance
INSERT INTO lemma_concept VALUES(105, 2,  1);  -- Bank (river) → bank.noun.river
INSERT INTO lemma_concept VALUES(106, 12, 1);  -- Buch  → book.noun
INSERT INTO lemma_concept VALUES(108, 29, 1);  -- denken → think.verb
INSERT INTO lemma_concept VALUES(111, 6,  1);  -- essen → eat.verb
INSERT INTO lemma_concept VALUES(112, 35, 1);  -- Essen → food.noun
INSERT INTO lemma_concept VALUES(113, 36, 1);  -- Freund → friend.noun
INSERT INTO lemma_concept VALUES(115, 7,  1);  -- gehen → go.verb
INSERT INTO lemma_concept VALUES(116, 28, 1);  -- geben → give.verb
INSERT INTO lemma_concept VALUES(117, 18, 1);  -- Hand  → hand.noun
INSERT INTO lemma_concept VALUES(118, 4,  1);  -- Haus  → house.noun
INSERT INTO lemma_concept VALUES(119, 10, 1);  -- Hund  → dog.noun
INSERT INTO lemma_concept VALUES(120, 46, 1);  -- Jahr  → year.noun
INSERT INTO lemma_concept VALUES(121, 25, 1);  -- kommen → come.verb
INSERT INTO lemma_concept VALUES(122, 37, 1);  -- Kind  → child.noun
INSERT INTO lemma_concept VALUES(123, 20, 1);  -- Kopf  → head.noun
INSERT INTO lemma_concept VALUES(124, 11, 1);  -- Katze → cat.noun
INSERT INTO lemma_concept VALUES(125, 42, 1);  -- Licht → light.noun
INSERT INTO lemma_concept VALUES(126, 8,  1);  -- Liebe → love.noun
INSERT INTO lemma_concept VALUES(128, 27, 1);  -- machen → make.verb
INSERT INTO lemma_concept VALUES(130, 15, 1);  -- Nacht → night.noun
INSERT INTO lemma_concept VALUES(131, 48, 1);  -- Name  → name.noun
INSERT INTO lemma_concept VALUES(134, 23, 1);  -- sagen → say.verb
INSERT INTO lemma_concept VALUES(135, 24, 1);  -- sehen → see.verb
INSERT INTO lemma_concept VALUES(136, 47, 1);  -- Schule → school.noun
INSERT INTO lemma_concept VALUES(137, 32, 1);  -- Straße → road.noun
INSERT INTO lemma_concept VALUES(139, 40, 1);  -- Tisch → table.noun
INSERT INTO lemma_concept VALUES(140, 38, 1);  -- Tür   → door.noun
INSERT INTO lemma_concept VALUES(141, 14, 1);  -- Tag   → day.noun
INSERT INTO lemma_concept VALUES(142, 5,  1);  -- Wasser → water.noun
INSERT INTO lemma_concept VALUES(143, 22, 1);  -- wissen → know.verb
INSERT INTO lemma_concept VALUES(145, 32, 1);  -- Weg   → road.noun (secondary)
INSERT INTO lemma_concept VALUES(146, 13, 1);  -- Zeit  → time.noun
INSERT INTO lemma_concept VALUES(151, 53, 1);  -- sein  → be.verb (concept 53 shared with EN "be")
-- Concept 50 (quaint.adj) intentionally NOT linked here → no de translation

-- ── Examples ─────────────────────────────────────────────────────────────────

INSERT INTO example VALUES(201, 117, 18,
  'Reiche mir bitte die Hand.',
  'Tatoeba', '22001', 'FixtureAuthor');

INSERT INTO example VALUES(202, 118, 4,
  'Das Haus steht am Ende der Straße.',
  'Tatoeba', '22002', 'FixtureAuthor');

INSERT INTO example VALUES(203, 142, 5,
  'Bitte bring mir ein Glas Wasser.',
  'Tatoeba', '22003', 'FixtureAuthor');

-- ── Example translations ──────────────────────────────────────────────────────

INSERT INTO example_translation VALUES(201, 'en', 'Please give me your hand.', '22001en');
INSERT INTO example_translation VALUES(202, 'en', 'The house stands at the end of the street.', '22002en');
INSERT INTO example_translation VALUES(202, 'es', 'La casa está al final de la calle.', '22002es');

-- ── FTS population ────────────────────────────────────────────────────────────

INSERT INTO lemma_fts(rowid, text, text_unaccented, reading, romaji)
  SELECT id, text, text_unaccented, reading, romaji FROM lemma;

-- ── Form index ────────────────────────────────────────────────────────────────
-- Common irregular German forms:
--   "ist"  → lemma 151 (sein, verb, 3rd person singular present)
--   "sind" → lemma 151 (sein, verb, 3rd person plural present)
INSERT INTO form_index VALUES('ist',  151, 'verb', '3rd person singular present');
INSERT INTO form_index VALUES('sind', 151, 'verb', '3rd person plural present');
