-- Fixture data for base.db.
--
-- Contains the shared concept ID space, language metadata, and categories.
-- Used by DbBuilder in tests and by app/tool/build_fixtures.py for dev builds.
-- Schema matches CLAUDE.md section 5.1.

CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT);

CREATE TABLE language(
  code TEXT PRIMARY KEY,
  name_en TEXT,
  name_native TEXT,
  script TEXT,
  tts_locale TEXT,
  sort_mode TEXT
);

CREATE TABLE concept(
  id INTEGER PRIMARY KEY,
  stable_key TEXT UNIQUE NOT NULL,
  gloss_en TEXT,
  pos TEXT
);

CREATE TABLE category(
  id INTEGER PRIMARY KEY,
  key TEXT UNIQUE,
  sort_order INTEGER,
  icon TEXT
);

CREATE TABLE category_name(
  category_id INTEGER,
  lang TEXT,
  name TEXT,
  PRIMARY KEY(category_id, lang)
);

CREATE TABLE concept_category(
  concept_id INTEGER,
  category_id INTEGER,
  PRIMARY KEY(concept_id, category_id)
);

-- Index for the category_id filter in listHeadwordsForCategory.
-- The PRIMARY KEY covers (concept_id, category_id); a separate index on the
-- second column is needed for efficient WHERE category_id = ? queries on large
-- base.db files.  Add this index to the data-pipeline schema (see HANDOFF_app.md).
CREATE INDEX idx_concept_category_cat ON concept_category(category_id);

-- ── Meta ─────────────────────────────────────────────────────────────────────

INSERT INTO meta VALUES('schema_version', '2');
INSERT INTO meta VALUES('build_date',     '2026-11-18');
INSERT INTO meta VALUES('build_id',       'fixture-2026-11-20');

-- ── Languages ────────────────────────────────────────────────────────────────

INSERT INTO language VALUES('en', 'English',  'English',  'Latin', 'en-GB', 'alpha');
INSERT INTO language VALUES('de', 'German',   'Deutsch',  'Latin', 'de-DE', 'alpha');
INSERT INTO language VALUES('es', 'Spanish',  'Español',  'Latin', 'es-ES', 'alpha');
INSERT INTO language VALUES('fr', 'French',   'Français', 'Latin', 'fr-FR', 'alpha');
INSERT INTO language VALUES('nl', 'Dutch',    'Nederlands','Latin','nl-NL', 'alpha');
INSERT INTO language VALUES('it', 'Italian',  'Italiano', 'Latin', 'it-IT', 'alpha');
INSERT INTO language VALUES('ja', 'Japanese', '日本語',   'Kana',  'ja-JP', 'gojuon');

-- ── Categories ───────────────────────────────────────────────────────────────

INSERT INTO category VALUES(1,  'body',      1,  'accessibility');
INSERT INTO category VALUES(2,  'family',    2,  'people');
INSERT INTO category VALUES(3,  'food',      3,  'restaurant');
INSERT INTO category VALUES(4,  'travel',    4,  'flight');
INSERT INTO category VALUES(5,  'numbers',   5,  'numbers');
INSERT INTO category VALUES(6,  'colors',    6,  'palette');
INSERT INTO category VALUES(7,  'animals',   7,  'pets');
INSERT INTO category VALUES(8,  'home',      8,  'home');
INSERT INTO category VALUES(9,  'work',      9,  'work');
INSERT INTO category VALUES(10, 'nature',    10, 'park');
INSERT INTO category VALUES(11, 'emotions',  11, 'sentiment_satisfied');
INSERT INTO category VALUES(12, 'finance',   12, 'account_balance');

INSERT INTO category_name VALUES(1,  'en', 'Body');
INSERT INTO category_name VALUES(2,  'en', 'Family');
INSERT INTO category_name VALUES(3,  'en', 'Food & Drink');
INSERT INTO category_name VALUES(4,  'en', 'Travel');
INSERT INTO category_name VALUES(5,  'en', 'Numbers');
INSERT INTO category_name VALUES(6,  'en', 'Colors');
INSERT INTO category_name VALUES(7,  'en', 'Animals');
INSERT INTO category_name VALUES(8,  'en', 'Home');
INSERT INTO category_name VALUES(9,  'en', 'Work');
INSERT INTO category_name VALUES(10, 'en', 'Nature');
INSERT INTO category_name VALUES(11, 'en', 'Emotions');
INSERT INTO category_name VALUES(12, 'en', 'Finance');

-- ── Concepts ─────────────────────────────────────────────────────────────────
-- Each concept is a sense that can be shared across languages.
-- Polysemous words have one concept per sense (e.g. bank.noun.finance vs bank.noun.river).

-- "bank" senses (edge case: same text, multiple senses, noun + verb rows)
INSERT INTO concept VALUES(1,  'bank.noun.finance',  'financial institution',       'noun');
INSERT INTO concept VALUES(2,  'bank.noun.river',    'edge of a river',             'noun');
INSERT INTO concept VALUES(3,  'bank.verb.deposit',  'to deposit money at a bank',  'verb');

-- common concepts used across the fixture packs
INSERT INTO concept VALUES(4,  'house.noun',         'a building for living in',    'noun');
INSERT INTO concept VALUES(5,  'water.noun',         'the liquid H₂O',              'noun');
INSERT INTO concept VALUES(6,  'eat.verb',           'to consume food',             'verb');
INSERT INTO concept VALUES(7,  'go.verb',            'to move or travel',           'verb');
INSERT INTO concept VALUES(8,  'love.noun',          'deep affection',              'noun');
INSERT INTO concept VALUES(9,  'love.verb',          'to feel deep affection',      'verb');
INSERT INTO concept VALUES(10, 'dog.noun',           'domestic canine',             'noun');
INSERT INTO concept VALUES(11, 'cat.noun',           'domestic feline',             'noun');
INSERT INTO concept VALUES(12, 'book.noun',          'written or printed work',     'noun');
INSERT INTO concept VALUES(13, 'time.noun',          'the progression of events',   'noun');
INSERT INTO concept VALUES(14, 'day.noun',           'a 24-hour period',            'noun');
INSERT INTO concept VALUES(15, 'night.noun',         'the dark part of the day',    'noun');
INSERT INTO concept VALUES(16, 'work.noun',          'activity done for a purpose', 'noun');
INSERT INTO concept VALUES(17, 'work.verb',          'to do labor or effort',       'verb');
INSERT INTO concept VALUES(18, 'hand.noun',          'body part at end of the arm', 'noun');
INSERT INTO concept VALUES(19, 'eye.noun',           'organ of sight',              'noun');
INSERT INTO concept VALUES(20, 'head.noun',          'top part of the body',        'noun');
INSERT INTO concept VALUES(21, 'run.verb',           'to move quickly on foot',     'verb');
INSERT INTO concept VALUES(22, 'know.verb',          'to have knowledge of',        'verb');
INSERT INTO concept VALUES(23, 'say.verb',           'to express in words',         'verb');
INSERT INTO concept VALUES(24, 'see.verb',           'to perceive with the eyes',   'verb');
INSERT INTO concept VALUES(25, 'come.verb',          'to move toward',              'verb');
INSERT INTO concept VALUES(26, 'get.verb',           'to obtain or receive',        'verb');
INSERT INTO concept VALUES(27, 'make.verb',          'to create or produce',        'verb');
INSERT INTO concept VALUES(28, 'give.verb',          'to hand over to another',     'verb');
INSERT INTO concept VALUES(29, 'think.verb',         'to form thoughts',            'verb');
INSERT INTO concept VALUES(30, 'take.verb',          'to lay hold of',              'verb');
INSERT INTO concept VALUES(31, 'city.noun',          'a large urban settlement',    'noun');
INSERT INTO concept VALUES(32, 'road.noun',          'a path for travel',           'noun');
INSERT INTO concept VALUES(33, 'car.noun',           'motor vehicle',               'noun');
INSERT INTO concept VALUES(34, 'money.noun',         'currency used for exchange',  'noun');
INSERT INTO concept VALUES(35, 'food.noun',          'substance eaten for energy',  'noun');
INSERT INTO concept VALUES(36, 'friend.noun',        'a person one likes',          'noun');
INSERT INTO concept VALUES(37, 'child.noun',         'a young human',               'noun');
INSERT INTO concept VALUES(38, 'door.noun',          'a hinged barrier',            'noun');
INSERT INTO concept VALUES(39, 'window.noun',        'an opening in a wall',        'noun');
INSERT INTO concept VALUES(40, 'table.noun',         'a flat-topped piece of furniture','noun');
INSERT INTO concept VALUES(41, 'chair.noun',         'a seat with a back',          'noun');
INSERT INTO concept VALUES(42, 'light.noun',         'electromagnetic radiation visible to the eye','noun');
INSERT INTO concept VALUES(43, 'light.adj',          'not heavy; pale in color',    'adj');
INSERT INTO concept VALUES(44, 'color.noun',         'visual property from light',  'noun');
INSERT INTO concept VALUES(45, 'number.noun',        'abstract mathematical value', 'noun');
INSERT INTO concept VALUES(46, 'year.noun',          'a period of twelve months',   'noun');
INSERT INTO concept VALUES(47, 'school.noun',        'institution of education',    'noun');
INSERT INTO concept VALUES(48, 'name.noun',          'a word used to identify',     'noun');
INSERT INTO concept VALUES(49, 'question.noun',      'a request for information',   'noun');
-- edge case: concept with no translation in one target language (Spanish only)
INSERT INTO concept VALUES(50, 'quaint.adj',         'attractively unusual',        'adj');
-- edge case: word with many senses (5 concepts for "light")
INSERT INTO concept VALUES(51, 'light.verb',         'to ignite or illuminate',     'verb');
INSERT INTO concept VALUES(52, 'light.noun.weight',  'not heavy (noun use)',        'noun');

-- v3 fixture additions: concepts for new lemmas across packs
INSERT INTO concept VALUES(53, 'be.verb',            'to exist',                    'verb');
INSERT INTO concept VALUES(54, 'etre.verb',           'to be (French)',              'verb');
INSERT INTO concept VALUES(55, 'kunnen.verb',         'to be able to (Dutch)',       'verb');
INSERT INTO concept VALUES(56, 'kan.noun.nl',         'a can or jug (Dutch)',        'noun');
INSERT INTO concept VALUES(57, 'estar.verb',          'to be (state/location, Spanish)', 'verb');

-- ── Category assignments ──────────────────────────────────────────────────────

INSERT INTO concept_category VALUES(18, 1);  -- hand → body
INSERT INTO concept_category VALUES(19, 1);  -- eye  → body
INSERT INTO concept_category VALUES(20, 1);  -- head → body
INSERT INTO concept_category VALUES(10, 7);  -- dog  → animals
INSERT INTO concept_category VALUES(11, 7);  -- cat  → animals
INSERT INTO concept_category VALUES(4,  8);  -- house → home
INSERT INTO concept_category VALUES(38, 8);  -- door  → home
INSERT INTO concept_category VALUES(39, 8);  -- window → home
INSERT INTO concept_category VALUES(40, 8);  -- table  → home
INSERT INTO concept_category VALUES(41, 8);  -- chair  → home
INSERT INTO concept_category VALUES(16, 9);  -- work (noun) → work
INSERT INTO concept_category VALUES(34, 12); -- money → finance
INSERT INTO concept_category VALUES(1,  12); -- bank (finance) → finance
