# Data Pipeline Handoff — 2026-11-18

You are picking up a data pipeline for Polyglot Pocket (also called Lexi Loom in
older commits). This document is self-contained. Read it fully before touching
anything.

---

## Repo layout (relevant parts)

```
polyglot-pocket/
  data-pipeline/
    main.py                   # entry point: python main.py <command>
    pipeline/
      build_base.py           # builds out/base.db from EN Wiktextract dump
      build_pack.py           # builds out/pack_<lang>.db from base + dump
      form_of_detector.py     # is_form_of(), is_first_sense_primary()
      normalizer.py           # text_unaccented(), text_sort()
      validate.py             # all checks + top-300 output
    curation/
      core_exclusions.txt     # manual core overrides (tab-separated)
    tests/
      fixtures/
        normalizer_cases.csv  # CSV-driven normalizer test cases
      test_build_pack.py
      test_form_of_detector.py
      test_normalizer.py
  docs/
    HANDOFF_data.md           # this file
    DECISIONS.md
    DATA_SOURCES.md
  raw/                        # NOT in git — large dump files (see below)
  out/                        # NOT in git — built databases and review files
```

---

## Running commands on this Windows machine

**Always use PowerShell** (the terminal is PowerShell 5.1). The repo is at
`C:\Users\julia\source\repos\polyglot-pocket\data-pipeline`.

```powershell
cd C:\Users\julia\source\repos\polyglot-pocket\data-pipeline

# Run any pipeline step
python main.py build_base
python main.py build_pack en
python main.py build_pack de
python main.py build_pack es
python main.py validate

# Run tests
python -m pytest tests/ -v

# SQLite queries (use backtick for line continuation in PS)
python -c "import sqlite3; con=sqlite3.connect('out/pack_en.db'); print(con.execute('SELECT COUNT(*) FROM lemma').fetchone())"
```

**Path separator**: use `\` in PowerShell paths, `/` works in Python strings.
Do NOT use `&&` to chain commands in PowerShell 5.1 — use `;` instead, or
separate commands.

---

## Raw dump files (not in git)

Location: `C:\Users\julia\source\repos\polyglot-pocket\data-pipeline\raw\`

| File | Size | Used by |
|------|------|---------|
| `kaikki_en.jsonl.gz` | ~1.5 GB | build_base, build_pack en |
| `kaikki_de.jsonl.gz` | ~200 MB | build_pack de |
| `kaikki_es.jsonl.gz` | ~200 MB | build_pack es |
| `freq_en.txt` | small | build_pack en |
| `freq_de.txt` | small | build_pack de |
| `freq_es.txt` | small | build_pack es |

Tatoeba data is embedded in the pipeline (fetched or bundled separately — check
`build_pack.py` for the source path).

---

## Current state of output files (`out/`) — 2026-11-18

All files are **clean and up to date** after a full Round 4 rebuild. No
background processes were left running.

| File | Size | Notes |
|------|------|-------|
| `base.db` | 344 MB | 1,119,514 concepts, schema_version=2 |
| `pack_en.db` | 166 MB | 872,466 lemmas, 9,912 core, fts=872,466 |
| `pack_de.db` | 25 MB | 49,449 lemmas, 3,390 core, fts=49,449 |
| `pack_es.db` | 25.7 MB | 56,582 lemmas, 3,485 core, fts=56,582 |
| `core_top300_en.txt` | 22 KB | Top 300 EN core headwords by freq_rank |
| `core_top300_de.txt` | 19 KB | Top 300 DE core headwords by freq_rank |
| `core_top300_es.txt` | 19 KB | Top 300 ES core headwords by freq_rank |
| `review_en.txt` | 37 KB | Full validate review output |
| `review_de.txt` | 23 KB | Full validate review output |
| `review_es.txt` | 24 KB | Full validate review output |

**All validate checks pass: 0 orphan concepts, 100% concept coverage for EN.**

Validate summary:
- EN core: 9,912 rows (3,000 distinct headwords), 100% concepts covered
- DE core: 3,390 rows (3,000 distinct headwords), 11.7% of base concepts
- ES core: 3,485 rows (3,000 distinct headwords), 12.5% of base concepts
- Cross-language pair coverage (% src-core headwords with any/core tgt word):
  en→de 85%/72%, en→es 85%/74%
  de→en 100%/86%, de→es 98%/89%
  es→en 100%/84%, es→de 98%/88%

FTS5 (`lemma_fts`): all three packs have external-content FTS5 populated
(`fts row count = lemma row count`). Verified with prefix query on pack_de.db.

---

## Round 4 — What was done / not done

### DONE

**1. form_of_detector.py — first-sense-primary heuristic**
- Structural sense-tag check: `'form-of' in sense.tags AND non-empty sense.form_of`
- Added prefix: `"simple past and past participle of"` (fixes `won`)
- First-sense-primary: if first sense is form-of, entry is treated as form-of
  regardless of secondary senses (fixes `was`)
- `is_first_sense_primary()` returns True only when caught by first-sense but NOT
  strict all-senses rule (i.e. entry has at least one substantive secondary sense)
- Gloss-text fallback: if form_of list is absent/malformed, extract target via
  `rfind(' of ')` in gloss

**2. build_pack.py — core quality rules**
- Rule A1: headwords starting or ending with `'` excluded from core
  (catches `'s`, `'t`, `l'`, `d'` etc.)
- Rule A2: headwords where ALL senses carry a restricted register tag
  (`obsolete`, `archaic`, `dialectal`, `nonstandard`, `internet`) are excluded
  from core. Colloquial/informal do NOT restrict. **Check is on structured sense
  tags only — never on gloss text.** The word "internet" (with no restricted
  sense tags) correctly stays in core.
- `_load_core_exclusions()`: reads `curation/core_exclusions.txt` per-language
- Heuristic tracking: `first_sense_heuristic_primary_total`,
  `first_sense_heuristic_with_translations`, `first_sense_heuristic_samples`
  stored in pack meta table

**3. validate.py**
- `_report_first_sense_heuristic()`: reads meta and prints per-language report
- `_write_core_top300()`: writes `out/core_top300_<lang>.txt` (top 300 by freq_rank)

**4. curation/core_exclusions.txt** (new file, in git)
```
got    en    Manglish sense keeps entry alive; inflected-form frequency dominates
did    en    Abbreviation entry inherits verb past-tense frequency; "do" is core
am     en    Abbreviation inherits first-person verb frequency; not learning target
won    en    Noun homograph inherits verb past-tense frequency; re-evaluate each rebuild
```

**5. Tests — all 102 pass**
- `test_form_of_detector.py`: rewritten; covers structural check, first-sense-primary,
  `was`, `won`, `left [adj]`, `saw [noun]`, `found [establish]`, `can`, `will`,
  `dicho [adj]` not form-of; `is_first_sense_primary` true/false cases
- `test_build_pack.py`: `TestApostropheExclusions`, `TestRestrictedRegisterExclusions`,
  `TestLoadCoreExclusions`; `test_internet_headword_not_restricted` passes
- `test_normalizer.py`: added CSV-parametrized `test_normalizer_csv_cases`
- `tests/fixtures/normalizer_cases.csv`: covers ß, ä, ö, ü, ñ, é, uppercase for
  both `text_unaccented` and `text_sort`; shared with app test session

**6. FTS5 verified**
- All three packs: `lemma_fts` row count == `lemma` row count (external-content
  table, populated via `INSERT INTO lemma_fts(lemma_fts) VALUES('rebuild')`)
- Proof query on pack_de.db: `SELECT l.text, l.pos, l.is_core FROM lemma_fts fts JOIN lemma l ON l.id = fts.rowid WHERE lemma_fts MATCH 'sprac*'`
  → returns Sprache [noun] is_core=1, Sprache [name] is_core=0

**7. Full rebuild completed**
- Rebuild order: `build_base` → `build_pack en` → `build_pack de` → `build_pack es` → `validate`
- Orphan check: 0 orphan concepts in DE and ES
- **Important**: base.db must be rebuilt before packs whenever form_of_detector.py
  changes. If you skip the base.db rebuild, orphan concepts appear in DE/ES
  (concepts exist in base but have no EN lemma_concept row). This happened once
  during this session (160 DE + 208 ES orphans) and was fixed by rebuilding base.db.

---

### PENDING — Action required

#### P1 — CRITICAL: ß must become 'ss' in `text_unaccented()`

**Problem**: The app session found that searching "strasse" cannot find "Straße"
because `text_unaccented("Straße") == "straße"` (ß passes through unchanged).

**Root cause**: NFD decomposition does not decompose ß. `text_unaccented()` only
strips combining diacritical marks (Unicode category Mn), so ß survives.

**Fix required in `pipeline/normalizer.py`**:
After NFD + strip-Mn + lowercase, apply the same `_DE_SORT_EXPAND` mapping for ß
(and umlaut pairs) that `text_sort()` already uses — but ONLY for the FTS index
(i.e. in `text_unaccented()`), not as a spelling normalisation. Alternatively,
apply ß→ss substitution as a pre-step before NFD in `text_unaccented()`.

**Current behavior** (from normalizer_cases.csv):
```
ß,de,unaccented,ß          # WRONG for FTS — should be "ss"
Straße,de,unaccented,straße  # WRONG for FTS — should be "strasse"
```
**Desired behavior**: `text_unaccented("Straße") == "strasse"`, same as
`text_sort("Straße", "de") == "strasse"`.

**After fix**:
1. Update `normalizer_cases.csv`: change `ß,de,unaccented` expected from `ß` to `ss`
   and `Straße,de,unaccented` from `straße` to `strasse`
2. Update `test_normalizer.py` `test_german_sharp_s` assertion (currently uses
   loose `in` check; tighten to `== "straße"` → `== "strasse"`)
3. Rebuild all three packs (FTS columns are written using `text_unaccented()`)
4. Re-run `python main.py validate`

#### P2 — English core trimming (probable plural nouns)

83 probable plural noun headwords remain in EN core (noun ending in 's' where
base form is also a core noun). ~10–15 are genuine surpluses (e.g. `bags`, `bones`,
`boys`, `cards`, `dogs`, `drinks`, `girls`, `gods`, `guns`). The rest are either
pluralia tantum (`pants`, `stairs`, `guts`), high-frequency vocabulary worth
keeping (`things`, `words`, `years`, `days`), or false positives from the
heuristic (`as`, `is`, `its`, `his`, `news`).

Decision needed: add specific entries to `core_exclusions.txt` and rebuild, or
accept the current list. The user (Julia) reviewed this and said she would decide
after looking at `out/core_top300_en.txt`.

To inspect: `out/core_top300_en.txt` lists top 300 by freq_rank — check it for
obvious plural noise.

#### P3 — Gap report (cross-language coverage)

The validate output reports cross-language pair coverage but does not explain
*which* concepts are missing. A gap report showing (for each pair) the top-N
EN concepts not covered in DE/ES would help decide whether the dumps are
sufficient or whether more Wiktextract languages are needed.

This was mentioned as a pending item in a prior session. No code exists for it
yet. Julia has not formally requested it yet — confirm before building.

#### P4 — `meta[first_sense_heuristic_samples]` is empty

The meta key `first_sense_heuristic_samples` stores up to 30 sample headwords
caught by the first-sense heuristic that also had secondary senses with
translations. Currently all three packs show 0 such entries (samples = ""),
which is expected — Wiktextract rarely populates `translations` on secondary
senses. This is not a bug; just leave it as-is or remove the instrumentation if
it clutters the meta table.

---

## How to do a full rebuild (from scratch)

```powershell
cd C:\Users\julia\source\repos\polyglot-pocket\data-pipeline

# Step 1: build base (takes ~10 min)
python main.py build_base

# Step 2: build packs (each ~5 min)
python main.py build_pack en
python main.py build_pack de
python main.py build_pack es

# Step 3: validate and write top-300 files
python main.py validate
```

**IMPORTANT**: always rebuild base.db if you change `form_of_detector.py`. If you
only rebuild packs without rebuilding base, the orphan check in validate will fail.

---

## How to run tests

```powershell
cd C:\Users\julia\source\repos\polyglot-pocket\data-pipeline
python -m pytest tests/ -v
```

Currently 102 tests, all pass. After fixing ß in `text_unaccented`, update
`normalizer_cases.csv` and re-run tests first before rebuilding packs.

---

## core_exclusions.txt — how to add entries

File: `data-pipeline/curation/core_exclusions.txt`
Format: `word<TAB>lang<TAB>reason` (use a real tab character, not spaces)
Matching is case-insensitive on `lower(lemma.text)`.
A pack rebuild is required after any edit (`python main.py build_pack <lang>`).
No base.db rebuild needed unless form_of_detector.py also changed.

---

## Key design decisions (brief)

- **base.db** holds concepts (language-independent). **pack_<lang>.db** holds
  lemmas for one language linked to base concepts via `lemma_concept`.
- **Core** (`is_core=1`) means the lemma is in the top-N by frequency AND passes
  Rules A1/A2/exclusions. Core lemmas are what the app presents to learners.
- **form_of entries** (inflected forms like past tense, plurals) are skipped
  during pack build — their frequency would otherwise inflate the core list with
  non-headwords.
- **FTS5** (`lemma_fts`) is an external-content table. After any change to lemma
  rows, rebuild it: `INSERT INTO lemma_fts(lemma_fts) VALUES('rebuild')`. The
  pipeline does this automatically at the end of `build_pack`.
- **text_unaccented()** is used for FTS index keys. **text_sort()** is used for
  sort key generation (German umlauts expand: ä→ae, ö→oe, ü→ue, ß→ss).
- **Rule A2** checks ONLY structured sense tags — never gloss text. This is
  intentional: a gloss mentioning "internet" must not exclude the headword
  "internet" from core.
