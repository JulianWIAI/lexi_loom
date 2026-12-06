# App-layer handoff — feature/app-shell

> **For the next Claude session.** You remember nothing.  Read this file and
> CLAUDE.md before touching any code.

---

## Branch and state

- Branch: `feature/app-shell`
- Target merge into: `main` (pending user review)
- Working directory: `c:\Users\julia\source\repos\lexiloom-app`
- Flutter: `C:\tools\flutter\bin\flutter.bat` (NOT on PATH — always use full path)
- Dart: `C:\tools\flutter\bin\dart.bat`
- Flutter version: 3.47.9, Dart 3.13.7, stable channel
- Android SDK: 36.1.0, all licenses accepted

---

## What is done

### Task 1A — App shell (accepted, committed)

- Fixture .sql files for base, pack_en, pack_de, pack_es
- `app/tool/build_fixtures.py` (builds assets/db/*.db from .sql)
- `app/tool/generate_synthetic.py` (builds 150 000-row perf pack; `--rows N` overrides)
- `PackManager` with asset-copy, schema validation, `PackManager.forTest` constructor
- `SettingsService` + 6 Riverpod providers + `SettingsScreen`
- Material 3 theme, go_router shell with responsive nav, gen-l10n
- `SplashScreen` (error states for `PackSchemaException` and generic errors)
- **39 tests** at the end of 1A

### Task 1B — Browse, search and word detail (implemented this session, committed)

- `lib/core/text_utils.dart` — `TextUtils.stripAccents`, `sortKey`, `fts5PrefixQuery`
  Replicates Python `normalizer.py` exactly (see ß gap in decisions-app.md).
- `lib/data/models/` — 8 model classes: `Headword`, `LemmaRow`, `ConceptInfo`,
  `Translation`, `ExampleSentence`, `SenseGroup`, `PosSection`, `WordDetail`
- `lib/data/repositories/` — `LemmaRepository` (abstract), `SqliteLemmaRepository`
  (keyset paging, Dart dedup), `WordDetailRepository` (abstract),
  `SqliteWordDetailRepository`, `SenseMerger` (Jaccard 0.6)
- `lib/data/lemma_repository_provider.dart` and `word_detail_repository_provider.dart`
- `lib/features/browse/browse_screen.dart` — full rewrite: search field, keyset paging,
  letter strip, dict-lang selector bottom sheet
- `lib/features/browse/letter_strip.dart` — draggable letter index on right edge
- `lib/features/browse/headword_tile.dart` — scales with text scale, no fixed height
- `lib/features/word_detail/` — `WordDetailArgs`, `word_detail_providers.dart`,
  `WordDetailScreen`, `PosSectionWidget`, `LanguageCard`, `ExampleTile`
- Router updated: `kRouteWordDetail` added outside ShellRoute
- l10n additions: `searchHint`, `wordDetailSensesLabel`, `wordDetailExampleLabel`,
  `wordDetailNoTranslation`, `wordDetailNoDirectLabel`, `browseSelectDictLang`
- `docs/decisions-app.md` updated: Jaccard threshold, keyset paging, ß gap
- **141 tests** (98 new): `text_utils_test`, `sense_merger_test`,
  `lemma_repository_test`, `word_detail_repository_test`
- `test/fixtures/normalization_cases.csv` (15 input/expected rows)
- `test/fixtures/pack_de.sql` fixed: `text_unaccented` now strips diacritics (ä→a etc.)
  instead of expanding (ä→ae); `text_sort` unchanged (still expands for German)
- `PackManager.forTest` constructor added for unit tests

### Session 2 (2026-11-19, continued) — navigation bugs, push script, TTS, Categories

**Real-pack status (Round 4 data, schema 2):**
Confirmed working on Android. Push the packs with the fixed script:
```powershell
.\app\tool\push_debug_packs.ps1          # pushes ALL *.db, any lang
.\app\tool\push_debug_packs.ps1 -WhatIf  # dry-run, no device touch
.\app\tool\push_debug_packs.ps1 -Clear   # revert to fixture packs
```
Expected console output after `flutter run`:
```
[LexiLoom] base_app.db  (debug): concepts=N, languages=M, X KB
[LexiLoom] pack_en.db   (debug): lemmas=N, X KB
...
[LexiLoom] firstPage: N ms  (50 headwords)
[LexiLoom] search "ba": N ms  (20 headwords)
```

**A1 — back button (fixed, committed):**
Root cause: `context.goNamed()` replaced the navigation stack; the word detail
screen had an AppBar but `Navigator.canPop()` was false → no back arrow.
Fix: `context.pushNamed()` in both `_PagedList` and `_SearchResultsList`.
Scroll position and search text are preserved on return (widget state stays alive).

**A2 — dict-lang reactivity (fixed, committed):**
Root cause: `ref.listen(lemmaRepositoryProvider(dictLang), ...)` only fires on
VALUE CHANGE.  When the user switches back to a previously visited language, the
new repo is already cached as non-null → listener does not fire → list stale.
Fix: added `ref.listen(dictLanguageProvider, ...)` as the primary trigger;
the lemmaRepository listener is kept as fallback for async pack loading.

**B — push script (fixed, committed):**
- Pushes ALL `*.db` in -SourceDir (fr/it/nl now included)
- Path corrected: `app_flutter/lexiloom_debug` (run-as CWD is `files/`, not `data/`)
- adb resolved via -AdbPath, ANDROID_HOME, or LOCALAPPDATA fallback
- Size-comparison table printed; exits 1 on MISSING or MISMATCH
- `-WhatIf` dry-run mode added

**Category data (from real base_app.db — Round 4):**
15 categories, 24 485 of 209 100 concepts linked (~12 %).
English headword counts (core / full):

| Category | Core | Full |
|---|---|---|
| Food & Drink | 70 | 353 |
| Family | 0 | 0 |
| Body | 43 | 1273 |
| Travel & Transport | 369 | 1770 |
| Time & Calendar | 6 | 16 |
| Numbers & Math | 660 | 4248 |
| Colors | 1 | 2 |
| Animals | 43 | 669 |
| Home & Furniture | 54 | 471 |
| Work & Business | 689 | 3888 |
| Health & Medicine | 270 | 5123 |
| Nature & Weather | 129 | 2084 |
| Clothing & Fashion | 32 | 111 |
| Emotions & Mind | 23 | 419 |
| Language & Grammar | 168 | 1664 |

Family (0 concepts) will show an empty word list — not hidden, just empty.
Colors and Time are sparse but valid.  Categories screen hides the count.

---

### Session 2026-11-19 (earlier) — schema migration, bug fixes, example translations (Tasks A–D)

All 175 tests pass, `flutter analyze` clean.

**A. Schema version bump (Task A)**
- `kSchemaVersionMin/Max` in `core/constants.dart`: 1 → 2 (real pipeline packs are v2)
- All four fixture SQL files updated (`schema_version` meta row: '1' → '2')
- `pack_manager_test.dart` test name + expectation updated to match
- New `app/test/real_pack_contract_test.dart`: 35 assertions against real DBs from env var
  `LEXILOOM_REAL_PACKS_DIR`; skips automatically when the var is unset
- `docs/decisions-app.md` entry: schema v2 is a metadata-only change; DDL unchanged
- `app/tool/push_debug_packs.ps1` rewritten as pure ASCII (PowerShell 5.1 broke on
  U+2500 box-drawing chars and U+2014 em dashes)

**B. Layout overflow regression test (Task B)**
- `test/font_scale_test.dart` — new group "BrowseScreen at 360×640 with keyboard open":
  sets `physicalSize = Size(360, 340)` (adjustResize = shrunk window), types 'bank',
  asserts no overflow. Test passes; no code change needed in BrowseScreen.

**C. Dict-language card suppression (Task C)**
- `PosSectionWidget` now takes required `dictLang` parameter and skips rendering a card
  for the dictionary language (which previously showed "No direct translation found")
- `word_detail_screen.dart` passes `dictLang: detail.dictLang`
- Widget test in `test/font_scale_test.dart`: target_languages includes 'en','de','es'
  with dictLang='en'; asserts `find.text('EN')` findsNothing, DE/ES present

**D. Per-language example translations (Task D)**
- `ExampleSentence` model: `translationText: String?` → `translationsByLang: Map<String,String>`
  (default `const {}`), populated from `example_translation` table rows
- `SqliteWordDetailRepository`: after selecting best example, fetches all
  `example_translation` rows in one SQL pass; builds the map for `ExampleSentence`
- `ExampleTile`: added `required String langCode`; shows `translationsByLang[langCode]`
  when present, hides translation row otherwise
- `LanguageCard`: passes `langCode: langCode` to `ExampleTile`
- `sense_merger_test.dart`: two `ExampleSentence` usages updated to new API
- Fixture coverage: pack_en has 4 `example_translation` rows (bank→de/es, walk→de,
  water→de); pack_de and pack_es have 3 each. Real-pack coverage TBD on device.

---

## What is NOT yet verified / still pending

### Requires running on the Android phone

1. **FTS5 on Android.** A temporary check in `PackManager.open()` prints:
   ```
   [LexiLoom] sqlite3 3.54.1 — FTS5 available: true
   ```
   to the `flutter run` console.  Run `flutter run` with the phone connected and
   confirm the line appears with `true`.  If confirmed, remove `_logFts5Availability`
   from `pack_manager.dart` and its call in `open()`.

2. **1B screens on the phone.** The BrowseScreen, LetterStrip, and WordDetailScreen
   have only been code-reviewed and statically analyzed.  They need a real `flutter run`
   on the device to verify:
   - Browse list loads and scrolls smoothly
   - Search field debounces correctly (150 ms)
   - Letter strip drag-to-seek works
   - Word detail shows noun/verb sections for "bank"
   - Sense chips switch the language cards
   - 1.6× font scale does not overflow any widget

3. **Font scale 1.6× test.** `HeadwordTile` uses `ListTile` (scales with text scale).
   Run with `MediaQuery` override at 1.6× to confirm no overflow before the Phase 1
   acceptance sign-off.

### Performance numbers not yet collected

4. **150 000-row perf pack timing.** Generate the pack first:
   ```
   python app/tool/build_fixtures.py
   python app/tool/generate_synthetic.py          # writes pack_en_perf.db
   ```
   Then measure on device (or large emulator):
   - First list page load time (target < 100 ms)
   - Letter-jump seek time
   - Search query on "ba" (should return results < 100 ms)
   The performance test infrastructure (`test/performance_test.dart`) was **not yet
   written** — that is the first item in the next task list.

### Code quality / data

5. **Jaccard threshold 0.6** is a placeholder (no real packs to tune against yet).
   See `docs/decisions-app.md` for tuning instructions.

6. **ß search gap.** Users typing "strasse" won't find "Straße" via FTS5 because
   `text_unaccented` stores "straße" (ß intact).  Fix requires pipeline change to use
   `casefold()` — deferred to next pipeline quality pass.

---

## How to run

```powershell
# 1. Build fixture databases (required once after clone or after changing .sql files)
python app/tool/build_fixtures.py

# 2. Run tests
cd app
C:\tools\flutter\bin\flutter.bat test

# 3. Analyze
C:\tools\flutter\bin\flutter.bat analyze

# 4. Format
C:\tools\flutter\bin\dart.bat format .

# 5. Run on Android (USB debugging on; find device id with `flutter devices`)
C:\tools\flutter\bin\flutter.bat run

# 6. Generate 150k-row perf pack (optional; gitignored output)
python app/tool/generate_synthetic.py
# or small run:
python app/tool/generate_synthetic.py --rows 5000
```

**Working directory for flutter commands:** always `app/` (not the repo root).

---

## Architecture map

```
app/lib/
  main.dart               startup only (ProviderScope + runApp)
  app.dart                LexiLoomApp root widget
  core/
    constants.dart        kAppName, kSchemaVersionMin/Max, kVocabMode*, kFont*
    router.dart           go_router; kRouteSplash/Browse/Categories/Settings/WordDetail
    app_shell.dart        responsive nav (NavigationBar / NavigationRail)
    theme.dart            Material 3 seed colour 0xFF007A7A
    text_utils.dart       TextUtils.stripAccents / sortKey / fts5PrefixQuery
  data/
    pack_manager.dart     PackManager: asset-copy, schema validation, DB access
    pack_manager_provider.dart
    settings_providers.dart
    lemma_repository_provider.dart
    word_detail_repository_provider.dart
    category_headwords_provider.dart  (keepAlive family, caches per categoryId+coreOnly+lang)
    models/               9 @immutable value types (Translation gained lemmaId, freqRank)
    repositories/         LemmaRepository, SqliteLemmaRepository,
                          WordDetailRepository, SqliteWordDetailRepository,
                          SenseMerger (deduplicates translations by lemmaId)
  services/
    settings_service.dart SharedPreferences wrapper
  features/
    splash/               SplashScreen
    browse/               BrowseScreen, LetterStrip, HeadwordTile
    categories/           CategoriesScreen (stub — Phase 2)
    word_detail/          WordDetailScreen, PosSectionWidget, LanguageCard, ExampleTile
    settings/             SettingsScreen
  l10n/                   app_en.arb + generated files
```

---

## Next planned tasks

### Immediate (before Phase 1 sign-off)

1. **Verify Android FTS5** (see above).  Remove debug print when confirmed.
2. **Run 1B screens on the phone** and fix any visual issues found.

### Done this session (follow-up fixes and additions)

3. **Performance test** (`test/performance_test.dart`) ✓ — 169/169 tests pass.
   Measured timings on 150k-row pack (Windows, sqlite3 3.54.1):
   - First page load: **25 ms**
   - Letter-jump (keyset to 'm'): **16 ms**
   - FTS5 search "ba": **5 ms**
   All well under the 100 ms user-visible budget.

4. **1.6× font-scale widget tests** (`test/font_scale_test.dart`) ✓
   - BrowseScreen: initial load + search field + scroll-to-bottom, no overflow at 1.6×
   - WordDetailScreen: "bank" (noun+verb) + "quaint" (no-translation sense) + scroll-to-bottom, no overflow
   - SettingsScreen: scroll-to-bottom at 1.6× on 360×640, no overflow

5. **Debug pack loader** (`PackManager._loadDebugPacks`) ✓
   See "How to test real packs on the phone" section below.

6. **Settings white-screen root cause** ✓ — `RenderFlex overflowed by 274 pixels` in
   `_FontScaleTile`'s Row on 360 dp at 1.6×. Fixed by replacing `TextButton("Reset to default")`
   with a compact `IconButton`. Pattern checked on other screens; no other trailing overflow.

7. **Tooltips and semantics for icon-only controls** ✓
   - Theme `SegmentedButton` segments: each Icon now has `Tooltip(message: label, child: Icon(..., semanticLabel: label))`.
   - Font-size reset `IconButton`: already had `tooltip:` — no change needed.
   - New test file `test/settings_a11y_test.dart` (3 tests: tooltips, reset tooltip, semantics labels).

8. **Stale-pack fix (v2 — SHA-256 sidecar)** ✓ — Replaces the byte-count check.
   SQLite files grow in 4 KB pages, so small content changes often leave the file size
   identical. Debug mode now compares SHA-256:
   - `PackManager._copyAssetIfNewer` (debug path): computes `sha256(assetBytes)` and
     compares it to `{name}.sha256` written when the pack was last installed (sidecar
     file alongside the `.db`). Mismatch or missing sidecar → replace + write new sidecar.
   - `PackManager.shouldReplaceByHash` — new `@visibleForTesting` pure function (5 tests,
     including the identical-size different-content SQLite 4 KB page scenario).
   - `PackManager.shouldReplaceDest` — simplified to date-only (no byte count params),
     used in release mode; 6 tests with ISO timestamps.
   - `app/tool/build_fixtures.py`: now stamps `meta.build_date` with
     `datetime.datetime.now().isoformat(timespec='seconds')` (full `YYYY-MM-DDTHH:MM:SS`),
     so two back-to-back builds on the same day also sort correctly.
   - Adds `package:crypto 3.0.8`.
   - **To refresh a device with old packs**: run `python app/tool/build_fixtures.py`,
     then `flutter run`. The new packs have a newer timestamp and are re-copied on launch.
   - `StubPackManagerNotifier` extracted to `test/fixtures/stub_pack_manager.dart`.

9. **Debug timing log** ✓ — `SqliteLemmaRepository` prints to console in debug builds:
   ```
   [LexiLoom] firstPage: 25 ms  (45 headwords)
   [LexiLoom] keysetPage: 16 ms  (50 headwords)
   [LexiLoom] search "ba": 5 ms  (20 headwords)
   ```
   Compiled away in release builds (`kDebugMode` guard). If `firstPage` exceeds ~50 ms
   on the phone, move the `_packDb.select(...)` call in `listHeadwords` to a
   `compute()`/`Isolate.run()` isolate (CLAUDE.md §12).

### Phase 1 remaining scope (not started — pending Phase 1 acceptance)

6. **CategoriesScreen** — grid of ~12 categories from base.db, then lemma list.
   Data already in fixtures.  Needs `CategoryRepository`, `CategoryScreen`,
   `CategoryDetailScreen`.  CLAUDE.md §15 says this can slip to Phase 2.
7. **TtsService stub** — abstract interface + `PlatformTtsService` (flutter_tts).
   Speaker buttons on headword, language cards, example.  Phase 2 fully implements.
8. **Phase 1 acceptance checklist** (CLAUDE.md §15):
   - Runs offline (airplane mode on Android)
   - Search < 100 ms on core data ← Windows numbers above; needs device confirmation
   - No analyzer warnings ✓

---

## Real-pack test preparation (debug builds only)

Use `app/tool/push_debug_packs.ps1` to push real pipeline packs to the device
in one step.  The script copies `base_app.db` + `pack_en/de/es.db` from the
pipeline output folder to the app's `lexiloom_debug` documents subfolder.

### Prerequisites

- Android device connected with USB debugging enabled
- Debug APK installed (`flutter run` at least once)
- Pipeline output files ready: `data-pipeline/out/app/base_app.db`,
  `pack_en.db`, `pack_de.db`, `pack_es.db`

### Steps

**(a) Run the pipeline** to produce the four database files:

```powershell
# From repo root:
python data-pipeline/main.py fetch
python data-pipeline/main.py build-base
python data-pipeline/main.py build-pack en
python data-pipeline/main.py build-pack de
python data-pipeline/main.py build-pack es
# Output lands in data-pipeline/out/app/
```

**(b) Push the packs to the device:**

```powershell
# Default source: data-pipeline/out/app (relative to the script)
.\app\tool\push_debug_packs.ps1

# Or specify a custom source folder:
.\app\tool\push_debug_packs.ps1 -SourceDir C:\lexiloom-out

# If multiple devices are connected, specify the serial from 'adb devices':
.\app\tool\push_debug_packs.ps1 -DeviceId R3CT90LXXXX
```

**(c) Run the app:**

```powershell
cd app
C:\tools\flutter\bin\flutter.bat run
```

**(d) What to look for in logcat / flutter run console:**

```
[LexiLoom] base_app.db (debug): concepts=N, languages=M, X KB
[LexiLoom] pack_en.db  (debug): lemmas=N, X KB
[LexiLoom] pack_de.db  (debug): lemmas=N, X KB
[LexiLoom] pack_es.db  (debug): lemmas=N, X KB
[LexiLoom] firstPage: N ms  (50 headwords)
[LexiLoom] search "ba": N ms  (20 headwords)
```

If `base_app.db` is missing but packs are present, `PackManager.open()` throws
`DebugMixedPacksException` and the splash screen shows a clear developer error
explaining the mismatch.  Add `base_app.db` or run `-Clear` to fix it.

**(e) Return to fixture packs:**

```powershell
.\app\tool\push_debug_packs.ps1 -Clear
```

This removes the `lexiloom_debug` folder.  The next `flutter run` uses the
built-in fixture packs from `assets/db/`.

### How the safety check works

`PackManager._loadDebugPacks` now returns a `_DebugLoadResult` carrying the
open debug base and the pack count.  `PackManager.open()` enforces two rules:

1. **No base, some packs** → `DebugMixedPacksException` (shown on splash).
   Real pipeline packs use concept IDs from the pipeline's `base.db`; silently
   mixing them with the fixture `base.db` breaks all cross-language lookups.
2. **Base found** → `_validateDebugConceptCoverage` checks every
   `lemma_concept.concept_id` in every open pack against the concept IDs in the
   debug base.  Any orphan ID also throws `DebugMixedPacksException` with the
   first few offending IDs listed, so the developer knows exactly what went
   wrong.

Both checks are `kDebugMode`-guarded and compiled away in release builds.

---

### Session 2026-11-20 (Round 3) — performance timing, navigation guard, TTS speakers

**Test count: 205 (1 skipped). `flutter analyze` clean.**

Commits pushed to `feature/app-shell`:

| Hash | Commit |
|---|---|
| `c363773` | `perf(A): SQLite timing + double-navigation guard on HeadwordTile` |
| `fface5b` | `feat(B): per-translation speaker buttons on ExampleTile and LanguageCard` |

**A — Performance timing:**
- `fetchWordDetail` in `SqliteWordDetailRepository` and `listHeadwordsForCategory` in
  `SqliteCategoryRepository` now print timing in debug mode, matching the existing pattern
  in `SqliteLemmaRepository`.  On Windows (fixture pack): both print `0 ms` — expected,
  as fixture data is tiny.  With real packs on Android, look for lines like:
  ```
  [LexiLoom] fetchWordDetail "bank" (en): N ms  (2 pos sections)
  [LexiLoom] listHeadwordsForCategory(id=1, coreOnly=false): N ms  (43 headwords)
  ```
  If either exceeds ~16 ms regularly, move the query to `Isolate.run()`.

**A — Double-navigation guard:**
- `HeadwordTile.onTap` now checks `ModalRoute.of(context)?.isCurrent` before calling
  the callback.  After the first push, `isCurrent == false` → subsequent rapid taps
  return early.  The `CategoryDetailScreen` reuses `HeadwordTile` so is also protected.
- Widget test `test/headword_tile_navigation_test.dart`: 10 rapid taps → `callCount == 1`,
  no exception.

**B — Per-translation speaker buttons:**
- `ExampleTile`: translation line is now a `Row(Expanded(Text), SpeakerButton)` where
  the speaker uses `langCode` (card language), not `dictLang`.  Previously only the
  dict-language sentence had a speaker.
- `LanguageCard._buildTranslations`: replaced single comma-joined row with a `Column` of
  one `Row(Text, SpeakerButton)` per `Translation`.  Every translated word is individually
  tappable.
- 7 new widget tests in `test/tts_test.dart` covering correct text/language for each
  speaker, no-translation edge case, and multiple-translation speaker counts.

**C — Push script:** ✓ already complete (previous round).

**Manual checklist for the phone (run after `push_debug_packs.ps1`):**

1. Open Word Detail for "bank" → German card shows "Bank" and "Kreditinstitut" (or
   similar) each on its own row with its own speaker button.  Tap each: correct German
   word should be spoken.
2. Open Word Detail for any English word with a Tatoeba example → the example tile should
   show two speaker buttons: one for the English sentence and one for the German
   translation.  Tap the second: German translation spoken in German (not English).
3. Rapidly tap the same headword in Browse 10+ times quickly → only one Word Detail
   screen pushed (back takes you directly to Browse, no stack of duplicates).
4. Check the `flutter run` console for:
   ```
   [LexiLoom] fetchWordDetail "bank" (en): N ms  (2 pos sections)
   [LexiLoom] listHeadwordsForCategory(id=1, coreOnly=false): N ms  (43 headwords)
   ```
   If N > 50 on the phone, raise it next session so the query can be moved to an isolate.

---

### Session 2026-11-20 (Round 4) — isolate dispatch, tap guard, compare mode

**Test count: 226 passed, 1 skipped. `flutter analyze` clean.**

Commits pushed to `feature/app-shell`:

| Hash | Commit |
|---|---|
| `36cd4fc` | `perf(A): offload DB work to isolates, tap guard, missing indexes` |
| `7999320` | `fix(B): push_debug_packs.ps1 — PS 5.1 array literal syntax` |
| `1901515` | `feat(C): compare mode — tray, grid, similarity highlight (§10b)` |

---

#### A — Performance: root cause diagnosed and fixed

**Root cause:** `sqlite3` FFI calls are synchronous on the calling thread.
`fetchWordDetail` and `listHeadwordsForCategory` contained no `await` points,
so they ran entirely on the main isolate — blocking the UI thread for 1–3 s on
cold Android storage reads.  The UI freezes completely: no spinner, no touch events.

**Fix:** `Isolate.run()` moves all SQLite work to a background OS thread.  The
UI thread returns immediately (showing the loading indicator) and the future
resolves when the isolate finishes.  `Database` objects cannot cross isolate
boundaries (native FFI resources), so the isolate opens fresh file-backed
connections using string paths stored in `PackManager`.

**Timing table (before/after architectural change):**

| Operation | Before (architecture) | After (architecture) |
|---|---|---|
| Navigation response | Immediate | Immediate |
| DB open (cold storage Android) | Blocks UI 1–3 s | Background (non-blocking) |
| `fetchWordDetail` | Blocks UI thread | Isolate.run() |
| `listHeadwordsForCategory` | Blocks UI thread | Isolate.run() |
| `listCategories` | Synchronous (stays sync — tiny query) | Synchronous |
| Widget build after data | < 16 ms | < 16 ms |

*Device timing numbers: measure on TFY LX1 by watching `[LexiLoom]` log lines
after `flutter run --profile`. The `(isolate)` or `(sync)` suffix identifies
the dispatch path.*

**Changes:**
- `PackManager` stores file paths alongside open DB objects (`_baseDbPath`,
  `_packPaths`), exposed via `baseDbPath` / `packPathFor()`.
- Debug-pack loader now gates on `!kReleaseMode` (was `kDebugMode`) so packs
  can be used in `flutter run --profile`.
- `SqliteWordDetailRepository`: when paths are available → `Isolate.run()`;
  when paths are null (test mode: `PackManager.forTest`) → synchronous fallback
  on pre-opened in-memory DBs (all existing tests unchanged).
- `SqliteCategoryRepository`: same pattern for `listHeadwordsForCategory`.
- `categoryRepositoryProvider` passes paths from `PackManager`.
- `HeadwordTile` → `StatefulWidget`; `_navigating` flag set synchronously at
  tap time (guard 1); `ModalRoute.isCurrent` check as guard 2.
- **Missing indexes** added to all fixture packs and noted below:

**Indexes that must be added to the data-pipeline pack schema:**
```sql
-- In every pack_<lang>.db (currently absent from real pipeline packs):
CREATE INDEX idx_lemma_text ON lemma(text);
-- WHERE text = ? is a full table scan on 100k+ rows without this.

-- In base.db:
CREATE INDEX idx_concept_category_cat ON concept_category(category_id);
-- PRIMARY KEY is (concept_id, category_id); WHERE category_id = ? needs
-- a separate index on the second column for the category headword query.
```
*Tell the data-pipeline session to add these two `CREATE INDEX` statements to
`pipeline/build_base.py` and `pipeline/build_pack.py` before the next rebuild.*

**New tests (5):**
- `G1 — 10 same-frame taps (no pump) → callCount == 1` (guard 1 / `_navigating` flag)
- `G1 — slow navigation: 10 taps during async delay → callCount == 1`
- `G2 — 10 taps with pump between → callCount == 1` (guard 2 / `isCurrent`)
- `single tap navigates normally`
- `_navigating resets after back-navigation → second tap accepted`

---

#### B — Push script: PS 5.1 array literal syntax fix

PowerShell 5.1 (Windows) does not allow `if`-expressions inside `@()` array
literals (requires PS 6+).  The `$Candidates` list was rewritten imperatively.
Tested against device `ALDEVB2927000281`: all 5 files verified with size match.

---

#### C — Compare mode (§10b)

**New files:**
- `lib/features/compare/compare_entry.dart` — `CompareEntry(text, dictLang)` model
- `lib/features/compare/compare_tray_notifier.dart` — `CompareTrayNotifier`
  (`Notifier<CompareTrayState>`, max 4 words, in-memory, `compareTrayProvider`)
- `lib/features/compare/compare_tray_bar.dart` — persistent chip bar in `AppShell`
  above `NavigationBar`; shows word chips + "Compare" button (enabled ≥ 2 words)
- `lib/features/compare/compare_screen.dart` — grid screen: pinned language column
  + horizontal-scroll word columns (up to 4), inline search to add words
- `lib/services/word_similarity.dart` — `WordSimilarity.compute()`: normalizes
  (lowercase, diacritics→base, strip articles), Levenshtein ratio, two-level result
  (`high` / `maybe` / `none`)

**Modified files:**
- `core/constants.dart` — `kCompareMaxWords=4`, `kPrefShowSimilarity`,
  `kSimilarityThresholdHigh=0.70`, `kSimilarityThresholdMaybe=0.60`
- `core/router.dart` — `kRouteCompare`, GoRoute `/compare` (outside shell)
- `core/app_shell.dart` — `ConsumerWidget`, watches `compareTrayProvider`,
  shows `CompareTrayBar` above `NavigationBar` / below content (wide layout)
- `data/settings_providers.dart` — `ShowSimilarityNotifier` + `showSimilarityProvider`
- `services/settings_service.dart` — `getShowSimilarity` / `setShowSimilarity`
- `features/word_detail/word_detail_screen.dart` — Compare icon in `AppBar` (add/remove toggle)
- `features/settings/settings_screen.dart` — "Show similarity highlight" `SwitchListTile`

**Similarity thresholds (tuned against test pairs):**

| Pair | Ratio | Level |
|---|---|---|
| family / familie | 0.714 | high ✓ |
| family / famille | 0.714 | high ✓ |
| family / familia | 0.714 | high ✓ |
| bank / banco | 0.600 | maybe ✓ |
| house / maison | 0.167 | none ✓ |

UI accessibility rule: highlight uses tint + `Icon(Icons.link)` + `Semantics(label:
'Looks similar')` — never color alone.  Tooltip: "looks similar (spelling only —
not necessarily related)".

**New tests (18 in `test/word_similarity_test.dart`):**
Familie/family cluster, house/maison negative, case fold, diacritics, article
strip, Japanese romaji path, edge cases, `isSimilar` accessor.

---

#### Manual checklist for TFY LX1 (Round 4 additions)

5. Run `flutter run --profile` with real packs pushed (use `push_debug_packs.ps1
   -DeviceId ALDEVB2927000281`). Watch logcat for:
   ```
   [LexiLoom] fetchWordDetail "bank" (en): N ms  (2 pos sections, isolate)
   [LexiLoom] listHeadwordsForCategory(id=1, coreOnly=false): N ms (43 headwords, isolate)
   ```
   Record N here: `fetchWordDetail = ___ ms`, `listHeadwordsForCategory = ___ ms`.
   Target: navigation tap → visible loading skeleton < 50 ms; data populated < 300 ms.

6. Open Browse → tap a word → tapping Back → tap the same word again.  Should open
   the detail screen twice with no errors (verifies `_navigating` reset).

7. Tap a word → tap Compare icon (add to tray) → tray bar appears above NavBar.
   Tap Compare → compare screen opens with the word as a column.  Add a second word
   via the search field.  Grid shows both columns with language rows.

8. Add "family" (en) and "Familie" (de) to compare tray.  Family/Familie cell should
   show a blue tint + link icon (high similarity).  "house" vs "casa" should show no
   highlight.  Toggle "Show similarity highlight" in Settings → highlight disappears.

---

### Session 2026-11-20 (Round 5) — category perf, duplicate translations fix

**Test count: 229 passed, 1 skipped. `flutter analyze` clean.**

Commits pushed to `feature/app-shell`:

| Hash | Commit |
|---|---|
| (A1) | `perf(A1): ATTACH single-JOIN category query, keepAlive provider, pagination` |
| (A2) | `fix(A2): deduplicate translations, 5+expander, labeled POS sections` |

---

#### A1 — Category query: ATTACH + keepAlive + pagination

**Root cause of 2 200 ms stall (Food & Drink, 70 headwords, coreOnly=true):**

The isolate-dispatch from Round 4 moved the work off the UI thread, but the query
itself was still slow.  Two causes:
1. **Two-step query with large IN-clause:** base.db returned ~1 000 concept IDs for the
   "food" category, then pack.db ran `WHERE concept_id IN (c1, c2, ..., c1000)` — slow
   even with `idx_lemma_concept_c`.
2. **Re-runs on every back-navigation:** `CategoryDetailScreen` used `FutureBuilder`
   with the repository directly.  Each time the route was rebuilt (pop from word detail)
   the future was re-submitted — 4 runs for 2 word taps.

**Fixes:**

**ATTACH single JOIN** (`sqlite_category_repository.dart`):
Instead of opening two connections and doing a 2-step query, the isolate opens
`pack.db` read-only and executes `ATTACH DATABASE basePath AS base_db`.  One SQL JOIN
crosses both schemas: `base_db.concept_category → lemma_concept → lemma`.  No Dart-side
list transfer, no large IN clause.  Required indexes:
```sql
-- base.db (shipped index; created by _ensureBaseDbIndex in !kReleaseMode if absent):
CREATE INDEX idx_concept_category_cat ON concept_category(category_id);
-- pack.db (already present in fixture and pipeline packs):
CREATE INDEX idx_lemma_concept_c ON lemma_concept(concept_id);
```
*Tell the **data-pipeline session** to add `idx_concept_category_cat` to
`pipeline/build_base.py` if not already present — it is now in `test/fixtures/base.sql`
but needs verification in the real pipeline schema.*

**keepAlive provider** (`data/category_headwords_provider.dart`, NEW):
`categoryHeadwordsProvider` is an `autoDispose.family` `FutureProvider` with
`ref.keepAlive()`.  First navigation to a category runs the query; navigating back
(pop from word detail) finds the cached value immediately — 0 ms on subsequent visits.

**Pagination** (`category_detail_screen.dart`):
`CategoryDetailScreen` now uses a `ConsumerStatefulWidget` that starts with 50 visible
headwords and shows "Show N more" on each tap.  `_visibleCount` resets on category or
mode change.

**Android back gesture** (`AndroidManifest.xml`):
Added `android:enableOnBackInvokedCallback="true"` to `MainActivity`.  This silences the
logcat warning and opts in to the Android 13+ predictive-back API.

**Expected timing after fix (TFY LX1, real packs):**
- First category load: < 150 ms (was 2 200 ms)
- Subsequent visits (Back from word detail): 0 ms (cached)

---

#### A2 — Duplicate translations: root cause and fix

**Root cause (5 lines):**
Each headword has one or more lemma rows (e.g. "bank" noun + verb).  Each row becomes a
`PosSection`, each with its own set of language cards.  When a word has two POS rows both
translated into DE, two "DE" cards appear — this is correct (noun and verb translate
differently) but was confusing without clear section labels.  Within one POS section, the
same target lemma can be linked to dozens of concepts (e.g. "go" → "gehen" via 20+
glosses), causing the same word to appear 20× in the DE card — this is a data-density
artifact, not a data error.  Both issues are fixed entirely in the app layer.

**Fixes:**

**Deduplication** (`sense_merger.dart`, `translation.dart`,
`sqlite_word_detail_repository.dart`):
- `Translation` model gains `lemmaId` (int?) and `freqRank` (int?) — set from `l.id` and
  `l.freq_rank` in the translation SQL query.
- `SenseMerger._buildGroup` deduplicates by `lemmaId` (fallback: `lower(lemmaText)`),
  counts how many concepts support each distinct lemma, then sorts: support-count DESC,
  then freqRank ASC (more frequent words first).  One entry per distinct target lemma.

**5+expander** (`language_card.dart`):
`LanguageCard` is now a `StatefulWidget` with `_expanded` state.  At most 5 translations
are visible by default; a "Show N more" / "Show fewer" `TextButton` appears below.
Collapses automatically when the sense chip changes.

**Labeled POS sections** (`word_detail_screen.dart`):
When a headword has ≥ 2 POS sections, a `_PosSectionDivider` (labeled horizontal rule)
is inserted between sections — e.g. "— verb —" — so the second set of "DE / ES / IT"
cards is clearly attributed to its POS, not mistaken for duplicates of the first.

**Known data issue (for pipeline session, Round 6):**
Polysemous entries like Italian "passare" link to 150+ concepts.  Even after dedup,
20+ distinct target lemmas can appear in one card.  The 5+expander keeps the UI usable,
but the underlying cause is over-linking in the data: the pipeline should cap
`lemma_concept` rows per (lemma_id, pos) to a sensible maximum (e.g. 15 direct sense
links; demote the rest to a low-confidence bucket).  Document this in `docs/DECISIONS.md`
in the pipeline session and add a `validate` check for entries with > 15 concept links.

**New tests (3 in `test/sense_merger_test.dart`):**
- `5 concepts sharing one target lemma deduplicate to 1 entry`
- `10 concepts across 3 distinct lemmas produce 3 deduplicated entries sorted by support count`
- `same target lemma in two POS sections appears once per section`

---

#### Manual checklist for TFY LX1 (Round 5 additions)

9. Open **Categories → Food & Drink**.  Measure time from tap to list visible.
   Target: < 300 ms first load.  Tap a word, then press Back: list should appear
   instantly (< 50 ms).  Watch logcat for:
   ```
   [LexiLoom] listHeadwordsForCategory(id=3, coreOnly=true): N ms (70 headwords, isolate/attach)
   ```

10. Open Word Detail for a polysemous word (e.g. "go", "get", "make").  Each
    language card should show at most 5 translations initially; if more exist, a
    "Show N more" button appears.  Tap it: remaining translations expand.  No duplicate
    entries in the same card.

11. Open Word Detail for a noun+verb headword (e.g. "bank", "work", "love").
    Two POS sections should be visible, separated by a labeled divider (e.g. "— verb —").
    The second "DE" card is clearly under the second POS section, not a duplicate.

---

### Session 2 Round 5 — build_id check, form-index search (Parts 0a + 0b)

**Test count: 86 (pack_manager) + 27 (lemma_repository) + 20 (sense_merger) = 133 tests in affected suites. All pass. `flutter analyze` clean.**

Commits pushed to `feature/app-shell`:

| Hash | Commit | Part |
|---|---|---|
| `85b4493` | `feat(0a): build_id consistency check in push script and PackManager` | 0a |
| _(next)_ | `feat(0b): form_index search contract + UI reservation` | 0b |

---

#### Part 0a — build_id consistency check

**Problem:** A developer could push `base_app.db` from one pipeline run and `pack_en.db`
from an older run.  The packs share concept IDs only within a single run; mixing runs
silently returns wrong cross-language results.  The existing concept-coverage check catches
_some_ cases but produces a confusing "concept ID not found" error rather than naming
which file is wrong.

**Fixes:**

**push_debug_packs.ps1** — new "Build_id consistency check" section runs before Step 1
(push to device). Uses Python 3 (required for the pipeline) to read
`meta.build_id` from each source `.db` file via a temp script (avoids PowerShell quoting
issues with inline Python).  Rules:
- Files with no `build_id` key in their meta table are **fixtures** and are exempt.
- If all non-null build_ids are equal → prints `build_id OK: <id>` and continues.
- If any two files have different non-null build_ids → prints a table of `file → id`,
  sets `$anyMismatch = $true`, exits 1 before touching the device.
- If Python 3 is not on PATH → prints a warning and skips the check (graceful degradation).

**PackManager.open()** — `_readAndCheckDebugBuildIds` is called after `_loadDebugPacks`
returns and before the concept-coverage check.  It reads `meta.build_id` from the debug
base and from each pack in `overridePackPaths`, then delegates to the pure-logic helper:

**`PackManager.checkDebugBuildIds(Map<String, String?> buildIds)`** (`@visibleForTesting`):
Pure function: given `{filename → build_id | null}`, returns a `DebugMixedPacksException`
if two or more files have distinct non-null build_ids, or null otherwise.  The exception
message lists every file and its build_id (or "(no build_id — fixture)" for nulls) so the
developer sees the mismatch on the splash screen without needing adb logcat.

Fixtures without `build_id` (all existing test SQL) continue working — the check ignores
null values, so the entire test suite is unaffected.

**New tests (9 in `test/pack_manager_test.dart`, group `PackManager.checkDebugBuildIds`):**
- all null → no error
- empty map → no error
- single non-null → no error
- all matching → no error
- mismatched → `DebugMixedPacksException`
- mismatch message names all files
- mismatch message includes both build_ids
- fixture (null) alongside mismatched reals → exception, null shown as fixture marker

---

#### Part 0b — form_index search: contract and UI reservation

**Purpose:** When a user types an inflected form ("ran", "went", "banks") that is not a
headword, the Browse search should offer a "form of X" result pointing to the lemma ("run",
"go", "bank") rather than just showing "No results".

**Schema contract (optional table, graceful fallback):**

```sql
-- Added to pack_<lang>.db in a future pipeline pass.
-- SqliteLemmaRepository.searchForms() checks sqlite_master before querying;
-- packs without this table return an empty list (no exception, no crash).
CREATE TABLE form_index(
  form      TEXT    NOT NULL,  -- inflected surface form, stored lowercase
  lemma_id  INTEGER NOT NULL,  -- FK → lemma.id (target headword row)
  pos       TEXT,              -- part of speech, e.g. 'verb'
  features  TEXT,              -- grammatical description, e.g. 'past tense'
  PRIMARY KEY(form, lemma_id)
);
CREATE INDEX idx_form_index_form ON form_index(form);
```

The fixture `test/fixtures/pack_en.sql` already contains this table with 3 test rows:
`'ran' → lemma 38 (run, verb, past tense)`,
`'went' → lemma 22 (go, verb, past tense)`,
`'banks' → lemma 3 (bank, noun, plural)`.

**New files:**
- `app/lib/data/models/form_result.dart` — `FormResult` model: `form`, `lemmaId`,
  `lemmaText` (joined from lemma table), `pos`, `features?`.

**Modified files:**
- `app/lib/data/repositories/lemma_repository.dart` — added `searchForms({query, limit})`
  to the abstract interface.
- `app/lib/data/repositories/sqlite_lemma_repository.dart` — implemented `searchForms`:
  exact case-insensitive match on `lower(form_index.form) = lower(?)`, JOINs with `lemma`
  for `lemma_text`; `_hasTable('form_index')` guard via `sqlite_master` check.
- `app/lib/features/browse/browse_screen.dart` — `_SearchResultsList` runs both queries
  in parallel (`Future.wait`), shows headword tiles first then (if any form hits remain
  after dedup with headword texts) a `Divider` + "Inflected forms" label + `_FormOfTile`
  widgets. `_FormOfTile` shows `form → lemmaText (pos · features)` and navigates to the
  lemma's word detail on tap.

**Search behavior summary:**
- Typing "ran" → no headword match → shows "Inflected forms: ran → run (verb · past tense)"
- Typing "bank" → headword match "bank" appears; "banks" (form) is suppressed because its
  target lemma "bank" is already in the headword results.
- Typing on a pack without `form_index` → returns `[]` silently (all old packs safe).

**New tests (7 in `test/lemma_repository_test.dart`, group `searchForms`):**
- empty query → empty
- "ran" → "run" (pos, features)
- "went" → "go"
- "banks" → "bank" (noun, plural)
- case-insensitive: "RAN" == "ran"
- no-match → empty
- limit respected
- pack without form_index → empty (graceful fallback, separate in-memory DB)

---

## Open questions for the user

- **FTS5 on Android confirmed?** (run `flutter run`, check console output)
- **1B screens acceptable?** (visual check on phone)
- **Performance on device acceptable?** (Windows: 27/17/4 ms — device numbers TBD)
- **CategoriesScreen in Phase 1 or Phase 2?** (CLAUDE.md §15 allows slip to Phase 2)
- **Jaccard 0.6 acceptable as placeholder?** (needs real packs to tune)
- **ß search gap fix timing?** (waiting on data-session signal per instructions)

---

## Key constants / paths to know

| Thing | Value |
|---|---|
| Flutter | `C:\tools\flutter\bin\flutter.bat` |
| App dir | `c:\Users\julia\source\repos\lexiloom-app\app` |
| Schema version range | 2–2 (`kSchemaVersionMin/Max` in `core/constants.dart`) |
| Seed colour | `0xFF007A7A` |
| FTS5 Jaccard threshold | `kJaccardThreshold = 0.6` in `sense_merger.dart` |
| Perf pack default rows | 150 000 (`--rows N` to override) |
| sqlite3 on Windows | 3.54.1, FTS5 confirmed ✓ |
| sqlite3 on Android | **not yet verified** ← do this first |

---

## Session 2 Round 5b — Translation spike diagnostics + offline translation options

### Play Services findings (Honor TFY-LX1, Android 13 international)

ML Kit model downloads returned immediately but models were never installed.
Diagnosis: on the Honor TFY-LX1 (HarmonyOS-based), Google Play Services may be
present but restricted — `GoogleApiAvailability.checkGooglePlayServicesAvailability()`
returns the actual status. The screen now shows the status code and a 60-second
timeout so the failure mode is explicit rather than silent.

**What to check on the device:**
1. Settings → Apps → Google Play Services — is it present and enabled?
2. Settings → Google → (check for account / device policy restrictions)
3. Run the diagnostics card in the spike screen and report the Play Services status code.

### Offline translation fallback options

If ML Kit is confirmed unavailable on this device or on target devices without
Play Services, here are the main offline alternatives.

| Option | Model size per pair | License | Flutter/Android integration | Expected quality | Recommendation |
|--------|--------------------|---------|-----------------------------|-----------------|----------------|
| **Bergamot / Firefox Translations** (Mozilla) | ~15–30 MB | MPL 2.0 (engine) + various (models) | No Flutter package; JNI/MethodChannel needed. High effort. | Good for en↔{de,es,fr,it}; weaker for nl; no ja | Long-term best option if effort is justified |
| **OPUS-MT via ONNX Runtime** | ~100–200 MB int8 per pair | CC BY 4.0 (models) | `onnxruntime` Flutter package exists on pub.dev. Medium effort: download converted models + call via isolate. | Moderate; varies by pair | **Recommended short-term path** |
| **Argos Translate** | ~100–150 MB per pair | MIT (engine) + CC BY 4.0 (models) | Python runtime required; not feasible in a Flutter app without forking | Good for supported pairs | Not viable directly |
| **ML Kit (current)** | ~30 MB per language | Google (proprietary) | `google_mlkit_translation` ✓ | Very good | Blocked on Play Services–restricted devices |

**Recommended path:**
1. Run the updated spike screen on the device and record the Play Services status code.
2. If Play Services are confirmed unavailable: prototype OPUS-MT via `onnxruntime`
   (the `onnxruntime` package provides a Dart/Flutter API for running `.onnx` models).
   Pre-converted quantized OPUS-MT models are available from Helsinki NLP's GitHub
   (search `Helsinki-NLP/OPUS-MT-train` for ONNX exports) and from HuggingFace.
3. Each model is a single `.onnx` file (~100-200 MB); download once into the app's
   documents directory, same pattern as the planned Vosk speech models.
4. If Play Services ARE available but downloads fail: investigate device policy or
   network proxy blocking `dl.google.com`; try with Wi-Fi vs. mobile data.

**Spike 3A measurement table** (fill in after running on device):

| Lang pair | Model installed | Cold translate (ms) | Warm translate (ms) | Quality notes |
|-----------|----------------|---------------------|---------------------|---------------|
| en → de   |                |                     |                     |               |
| en → fr   |                |                     |                     |               |
| en → es   |                |                     |                     |               |
| de → en   |                |                     |                     |               |
| en → ja   |                |                     |                     |               |

---

### Session 2026-11-20 (Round 9) — shared error/empty views, related-words section

**Test count: 346 passed, 1 skipped. `flutter analyze` clean.**

Commits pushed to `feature/app-shell`:

| Hash | Commit |
|---|---|
| `d566805` | `feat(core): shared ErrorView + EmptyView; wire into word-detail + browse (Round 9 Item 5)` |
| `f143036` | `feat(D): related-words section on word detail screen` |

---

#### Item 5 — Shared `ErrorView` + `EmptyView` widgets

**New files:**
- `app/lib/core/error_view.dart` — `ErrorView(message, detail?, onRetry?, action?)`:
  `Icons.error_outline` + message + optional secondary text + optional retry/action button.
- `app/lib/core/empty_view.dart` — `EmptyView(message, icon?, hint?)`:
  icon + message + optional hint text.

**New l10n keys** (`app_en.arb`):
- `browseNoWords`: "No words found."
- `browseNoResults`: "No results for \"{query}\""
- `wordDetailNotFound`: "No entry found for \"{text}\""
- `wordDetailCouldNotLoad`: "Could not load \"{text}\""
- `wordDetailPackUnavailable`: "The dictionary pack for this language is not installed."

**Modified files:**
- `features/word_detail/word_detail_screen.dart` — `AsyncError` → `ErrorView`, empty
  `posSections` → `EmptyView`; replaced inline states throughout.
- `features/browse/browse_screen.dart` — `_PagedList` empty + search-no-results →
  `EmptyView` with appropriate icons and l10n strings.

**New tests** (`test/info_views_test.dart`, 10 tests):
EmptyView (message, icon present/absent, hint) + ErrorView (message, icon, detail,
retry tap, custom action, no-action when neither set).

---

#### Item 2 — Related-words section (CLAUDE.md §10b, category-based source)

**Algorithm:** 3-step sequential cross-DB query (no ATTACH needed — integer concept IDs
passed inline; all from DB, not user input):
1. `pack.db`: `SELECT DISTINCT concept_id FROM lemma_concept WHERE lemma_id IN (?)`
2. `base.db`: self-join on `concept_category` to find concept IDs that share a category
   with the current word's concepts, excluding the word's own concepts.
3. `pack.db`: resolve related concept IDs to distinct headword texts, filtered by
   `is_core` when in Core mode, ordered by `text_sort`, limited to 8.

**New files:**
- `data/models/related_word_item.dart` — `@immutable RelatedWordItem(text, pos?)`.
- `data/repositories/related_words_repository.dart` — abstract `RelatedWordsRepository`
  interface: `fetchRelatedByCategory({lemmaIds, headword, coreOnly, limit=8})`.
- `data/repositories/sqlite_related_words_repository.dart` — concrete implementation;
  `baseDb` for the category graph, `packDb` for lemma lookups.
- `data/related_words_repository_provider.dart` — `Provider.family<RelatedWordsRepository?, String>`
  keyed by `langCode`; returns null when the pack is not installed.
- `features/word_detail/related_words_provider.dart` — `FutureProvider.family<List<RelatedWordItem>, WordDetailArgs>`;
  reuses already-loaded `wordDetailProvider` to extract lemma IDs (no extra DB round-trip);
  watches `vocabModeProvider` so the list refreshes on Core/Full toggle.
- `features/word_detail/related_words_section.dart` — `ConsumerWidget`; reads
  `relatedWordsProvider(args).asData?.value`; renders a `Wrap` of `ActionChip`s under a
  "Related words" heading; returns `SizedBox.shrink()` when empty.

**Modified files:**
- `features/word_detail/word_detail_screen.dart` — `_WordDetailBody` adds
  `RelatedWordsSection(args: args)` after the POS sections.

**New tests** (`test/related_words_test.dart`, 11 tests):
- Empty lemmaIds → `[]`
- Lemma with no concept links → `[]`
- Concept with no category links → `[]`
- `bank` noun (lemma 3 → concept 1 → category 12 "finance") → returns `money`
- Headword excluded from results
- `coreOnly=true` returns money (is_core=1)
- `limit=0` → `[]`
- `limit=1` → at most 1 result
- House (home category) → returns at least one of door/window/table/chair
- `RelatedWordItem` equality and hashCode

**Fixture data that drives the bank→money test:**
```
base.sql: concept 1 (bank.noun.finance) → category 12 (finance)
          concept 34 (money.noun)       → category 12 (finance)
pack_en.sql: lemma 3 (bank, noun) → concept 1
             lemma 32 (money, noun) → concept 34
```

---

#### Items already done (not rebuilt)

| Item | Status |
|---|---|
| Compare mode, similarity highlight, tray | Done in Round 4 |
| Core/Full switch | Done in Task 1A |
| Font size | Done in Task 1A |
| Theme | Done in Task 1A |
| Splash | Done in Task 1A |
| Build configurations (debug pack loader) | Done in Round 2 |
| Accessibility pass (tooltips + semantics) | Done in Round 2 |

---

#### Manual checklist for TFY LX1 (Round 9 additions)

12. Open Word Detail for "bank" (en, with real packs pushed). Scroll to the bottom of the
    screen. A "Related words" section should appear with chips like "money", "loan", etc.
    Tap one chip → navigates to that word's detail screen. Back → returns to "bank".

13. Open Word Detail for a word with no category links (e.g. "the", "a"). No "Related
    words" section should appear — the section is hidden when empty.

14. Switch to **Core mode**. Open "bank" word detail. The related-words section should
    only show core words. Switch to **Full mode** → the list may expand.

15. On Browse → search for a word that doesn't exist → "No results for \"xyz\"" empty state
    with search_off icon. Navigate to a language with no pack installed → ErrorView with
    "Could not load" message and a "Go back" button.

---

#### Architecture map additions (Round 9)

```
data/
  models/related_word_item.dart            new
  related_words_repository_provider.dart   new
  repositories/
    related_words_repository.dart          new (abstract)
    sqlite_related_words_repository.dart   new (3-step cross-DB)
core/
  error_view.dart                          new
  empty_view.dart                          new
features/word_detail/
  related_words_provider.dart              new
  related_words_section.dart               new
```

---

### Session 2026-11-20/21 (Rounds 10–13) — Vocabulary, SRS, practice, design

Rounds 10–13 are grouped here because HANDOFF was not updated after each one.
Commits are on `feature/app-shell`; hashes are from `git log --oneline`.

---

#### Round 10 — Vocabulary tab + SRS engine

| Hash | Commit |
|---|---|
| `41e4da3` | `feat(vocab): schema v2 — vocab_entry table + repository + 16 unit tests` |
| `76c49f3` | `feat(vocab): vocabulary tab UI — screen, add button, nav, browse long-press` |
| `a46ebd8` | `feat(translate): Add to vocabulary bookmark action on translation output` |
| `42a0591` | `test(vocab): widget tests for VocabScreen (empty state, language filter, swipe-delete+undo)` |
| `77b1fbe` | `feat(srs): SRS service + typing comparator + 29 unit tests` |
| `73f2632` | `feat(vocab): SRS vocabulary trainer — sessions, practice screens, vocab stats` |

- **`vocab_entry` Drift table** — stores saved words per language with Leitner-box SRS state (box 0–5, streak, addedAt, reviewedAt, dueDate).
- **Vocabulary tab** — browse saved words filtered by language, long-press any headword to add, swipe-to-delete with undo snackbar.
- **SRS service** (`SrsService`) — schedules next review: correct = advance box + double interval, wrong = reset to box 1.
- **`TypingComparator`** — Levenshtein-based string comparison returning `TypingResult.correct / close / wrong`.
- **Practice sessions** — session item queue, correct/wrong/close answer recording, session summary with per-language stats.
- **"Add to vocabulary"** on the Translate tab output for quick one-tap saving.

---

#### Round 11 — Practice polish + daily reminder

| Hash | Commit |
|---|---|
| `1ea531b` | `feat(settings): daily practice reminder + debug clock-advance` |
| `951c1c6` | `fix(notifications): use inexact alarm, remove SCHEDULE_EXACT_ALARM` |
| `c9090f0` | `fix(debug): enforce kDebugMode guard in getDebugClockOffsetDays + test` |
| `bb42550` | `feat(practice): empty-session view, choice-fallback banner, edge-case tests` |
| `abbdd4f` | `fix(android): enable core library desugaring for flutter_local_notifications` |
| `32a4016` | `fix(practice): push practice route so Done/back pop returns to vocab screen` |

- **Daily practice reminder** — `flutter_local_notifications` with time picker in Settings; debug clock-advance tile (kDebugMode-only) shifts SRS due-dates forward for testing without waiting real days.
- **Inexact alarm** — Android 12+ `SCHEDULE_EXACT_ALARM` permission removed; uses inexact alarm (OS-managed delivery) which requires no manifest permission.
- **Empty-session view** — shown when no words are due; fallback banner when too few entries for multiple-choice mode.

---

#### Round 12 — Start sheet, TTS in practice, schema v3, vocab headwords

| Hash | Commit |
|---|---|
| `78575b2` | `feat(practice): PracticeStartSheet with mode/direction/cap selection` |
| `bcf576e` | `feat(practice): add SpeakerButton to flashcard, choice, and typing widgets` |
| `0aabe84` | `feat(schema): add senseDefinition column, schema v3` |
| `62362c8` | `feat(vocab): extract English headwords as the vocab englishGloss key` |
| `8f3b616` | `feat(vocab/practice): display headwords + definition; direction-aware typing` |
| `4bd177c` | `feat(vocab): VocabReResolver back-fills English headwords for pre-v3 entries` |
| `7364949` | `fix(history): add undo snackbar on swipe-delete + Clear History menu` |
| `97b854e` | `fix(ux): floating snackbars with clearSnackBars to prevent stacking` |

- **`PracticeStartSheet`** — modal bottom sheet before each session: mode (flashcard / choice / typing / dictation), direction (foreign→EN or EN→foreign), cap (10/20/30/50 cards).
- **Speaker buttons** in every practice widget (flashcard front/back, choice option, typing prompt) — correct voice for the language shown.
- **Schema v3** — `senseDefinition` column added to `vocab_entry`; `VocabReResolver` back-fills `englishGloss` for older entries so the practice screen always shows the English meaning as a prompt.
- **Direction-aware typing** — `kPracticeDirectionEnFirst` / `kPracticeDirectionForeignFirst` controls which side is prompted and which is validated.

---

#### Round 13 — Design tokens, flashcard redesign, 4-tab nav, speech recognition, dictation

| Hash | Commit |
|---|---|
| `ff4441a` | `feat(theme): design tokens — explicit Material 3 ColorScheme` |
| `ca563f3` | `feat(theme): category accent colors — muted hue map for all 12 fixture keys` |
| `334b88f` | `feat(practice): flashcard visual redesign — 3D flip, category header band` |
| `5eaa610` | `feat(nav): consolidate to 4 tabs — Dictionary (SegmentedButton), Translate, Learn, Settings` |
| `d5512e7` | `feat(practice): speaker rule — direction-aware voices, foreign button larger` |
| `6d9cfb0` | `feat(practice): dictation mode — listen and type the foreign word` |

- **Design tokens** — explicit `ColorScheme` replaces single seed colour; palette uses teal/green/orange/red. Category accent colors: muted hue map for all 12 fixture category keys used on flashcard header bands.
- **Flashcard redesign** — 3D flip animation (card rotates on answer); category name shown in a colored band at the top.
- **4-tab navigation** — Browse and Categories merged under a `SegmentedButton` inside the Dictionary tab, freeing a slot for the Learn tab.
- **Speech recognition** — Vosk offline engine (`VoskSpeechController`), platform STT fallback (`PlatformSpeechRecognitionService`), engine selector in Settings, online opt-in toggle with privacy notice, microphone button in Browse search and Translate input, `SpeechModelsScreen` for model management.
- **Dictation mode** — TTS speaks the foreign word; user types it. Tests listening comprehension without reading the word.

---

### Session 2026-11-21 (Round 14) — Structured learning path (Items 1–7)

**Test count: 562 passed, 1 skipped (real-pack contract), performance tests tagged. `flutter analyze` clean.**

Commits pushed to `feature/app-shell`:

| Hash | Commit |
|---|---|
| _(Item 1)_ | `feat(D/Item1): path generator models + algorithm + 29 tests` |
| _(Item 4)_ | `feat(D/Item4): PathProgress Drift table, migration v4, repository + 9 tests` |
| _(Item 2)_ | `feat(D/Item2): learn tab path UI — SQL repo, providers, PathSection` |
| _(Item 3)_ | `feat(D/Item3): lesson flow — state machine, steps, route + 11 tests` |
| `f8b79b1` | `feat(D/Item5): language switch — path follows dictLanguageProvider, hidden for English` |
| `02d63dd` | `feat(D/Item6): empty/error states in PathSection — distinguish no-pack vs too-small` |
| _(Item 7)_ | `docs(D/Item7): structured path report + phone checklist` |

---

#### New architecture: features/learn/

```
features/learn/
  learn_screen.dart             Updated: watches dictLanguageProvider, shows PathSection for non-English
  path/
    learning_path.dart          @immutable LearningPath(language, levels)
    path_level.dart             @immutable PathLevel(number, units)
    path_unit.dart              @immutable PathUnit(key, name, lessons)
    path_lesson.dart            @immutable PathLesson(index, words)
    path_word.dart              @immutable PathWord(lemmaId, text, pos, freqRank, categoryName?)
    path_generator.dart         PathGenerator.generate() — pure Dart, no Flutter deps
    path_repository.dart        Abstract PathRepository interface
    sqlite_path_repository.dart ATTACH isolate path + two-step test fallback
    path_repository_provider.dart  3 providers: pathRepositoryProvider, learningPathProvider, completedLessonsProvider
    path_section.dart           ConsumerWidget: loading/error/no-pack/too-small/path states
    path_level_section.dart     Collapsible level accordion (ExpansionTile)
    path_lesson_tile.dart       Single lesson row: title + progress chip + Complete badge
  lesson/
    lesson_args.dart            @immutable LessonArgs(language, level, unitKey, unitName, lessonIndex, words)
    lesson_flow_state.dart      sealed LessonFlowState: LessonLearning | LessonQuizzing | LessonSummary
    lesson_flow_notifier.dart   LessonFlowNotifier + lessonArgsProvider + pathWordToVocabEntry()
    lesson_screen.dart          Full-screen container; PopScope gate on quiz + unsaved summary
    lesson_learn_step.dart      Word card with progress bar, Next / Start Quiz button
    lesson_quiz_step.dart       MC or typing based on choiceOptions; TypingResult → SessionAnswer map
    lesson_summary_step.dart    Score + Save to vocabulary + Done / Exit
data/
  user_database_provider.dart   Updated: pathProgressRepositoryProvider added
  repositories/
    path_progress_repository.dart  Drift repo: markLessonComplete (upsert), watchCompletedLessons, resetLanguage
```

**New Drift migration (v4):**
```sql
CREATE TABLE path_progress_entries (
  id INTEGER NOT NULL AUTO PRIMARY KEY,
  language TEXT NOT NULL,
  level INTEGER NOT NULL,
  unit_key TEXT NOT NULL,
  lesson_index INTEGER NOT NULL,
  completed_at INTEGER NOT NULL,
  UNIQUE(language, level, unit_key, lesson_index)
);
```
Conflict resolved with `DoUpdate` targeting the composite unique key (not the auto id).

---

#### Path structure from fixture/debug packs *(not real production packs)*

The debug packs in `app/assets/db/` are small fixtures, not full pipeline output.
Numbers below are from `pack_de.db` (49 core words) and `pack_es.db` (41 core words).

| Language | Core words | Levels | Units (L1) | Lessons (L1) |
|---|---|---|---|---|
| DE (fixture) | 49 | 1 | 7 | 10 |
| ES (fixture) | 41 | 1 | 7 | 9 |

Level 1 unit breakdown (fixture data):

| Unit | DE words | ES words |
|---|---|---|
| Basics (grammar) | 1 | 1 |
| Animals | 2 | 2 |
| Body | 3 | 2 |
| Finance | 1 | 1 |
| Home | 3 | 4 |
| Work | 1 | 1 |
| Everyday words | 38 | 30 |

**Expected with full pipeline packs (not yet measured):**
Real packs should have ~3 000 core words per language → 3 levels × ~6–10 units × ~10 lessons per unit.
Actual numbers must be measured after pushing real packs and reviewing `buildPath` debug output:
```
[LexiLoom] buildPath(de): N ms  (3000 core words, isolate/attach)
```

**Open item for data-pipeline session:**
Confirm that `is_core=1` rows in real `pack_de.db` / `pack_es.db` have `category_name`
populated (requires `idx_concept_category_cat` on `base.db`).  If category coverage is <30%
of core words, most content lands in "Everyday words" units — acceptable for MVP but
worth checking against the category table in the round-9 `validate` output.

---

#### Lesson flow design notes

- **Quiz mode selection:** even-index queue positions → MC (when ≥4 words in original
  lesson); odd-index → Typing.  Wrong-answer retries alternate the mode.
- **MC distractors:** `SessionItem.choiceOptions` populated by `LessonFlowNotifier._buildQuiz`
  — picks 3 random other entries from the quiz pool as distractors (falls back to Typing
  when pool is too small for 4 choices).
- **`close` answer:** treated as correct (increments masteredCount, removes from queue).
  `SessionAnswer.close` = Levenshtein distance 1 from expected answer.
- **saveAndFinish:** calls `vocabRepository.add()` for each lesson word, then
  `pathProgressRepository.markLessonComplete()`.  Both are fire-and-forget within the notifier;
  `LessonSummary.saved` flips to true on completion so the Done button appears.
- **PopScope gate:** `canPop = true` only in `LessonLearning` or `LessonSummary(saved: true)`.
  Any other state shows a confirmation dialog before pop.

---

#### Manual checklist for TFY LX1 (Round 14 additions)

Push real packs first: `.\app\tool\push_debug_packs.ps1`

16. Open **Learn tab** with dictionary language set to **German**.
    - A "Learning Path" section should appear above "My Vocabulary".
    - Loading spinner visible briefly, then path levels and a "Continue" button.
    - Switch dictionary language to **English** in Settings → path section disappears.

17. Tap **Continue** on the first incomplete lesson.
    - Lesson screen opens (full-screen, AppBar shows "Body · Lesson 1" or similar).
    - Word cards show German headword + English gloss + category chip.
    - **Next** button advances cards; progress bar updates.
    - After last card, the button changes to "Start Quiz".

18. Work through the quiz.
    - For each item: either a multiple-choice card (4 options) or a typing card, alternating.
    - Correct tap/submission → green feedback → "Next" → next item.
    - Wrong → red feedback → item re-added to queue.
    - Progress bar fills as masteredCount / totalWords grows.

19. After all words mastered, **Summary screen** appears.
    - Score shown (e.g. "8 / 10").
    - Tap "Save N words" → words added to vocabulary; button changes to "Done".
    - Tap "Done" → back to Learn tab; lesson tile shows green checkmark.

20. During quiz, tap the hardware/gesture **Back** button.
    - Confirmation dialog: "Exit lesson? Your progress will be lost."
    - Cancel → stays in quiz.  Exit → pops back to Learn tab; lesson NOT marked complete.

21. Watch `flutter run` console for:
    ```
    [LexiLoom] buildPath(de): N ms  (N core words, isolate/attach)
    ```
    Record N (core words) and timing here: `_____ core words, _____ ms`.
    If fewer than 500 core words appear, the real pack may need a `validate` run to
    confirm `is_core=1` rows are populated correctly.

---

### Session 2026-11-21 (Round 15) — Release preparation

**Test count: 560 passed, 1 skipped (real-pack contract), performance tests excluded with `--exclude-tags performance`. `flutter analyze` clean.**

Commits pushed to `feature/app-shell`:

| Hash | Commit |
|---|---|
| `80ed37d` | `fix: SRS box 1 for lesson saves; tag performance test` |
| `1b816f4` | `feat(release/1a-b): About screen — attributions, privacy, showLicensePage` |
| `fe6baaa` | `feat(release/1c): enable R8 minify + proguard-rules.pro for Vosk, ML Kit, drift, notifications` |
| `79a24cf` | `feat(release/1d): adaptive app icon — teal background, white translate foreground` |
| _(this)_   | `docs(release/1e+2): HANDOFF release section, rounds 10-14 labeled, status table` |

---

#### What was already done vs. built this round

| Item | Was it done? | Hash / note |
|---|---|---|
| (a) About page + `showLicensePage` | **Missing** → built | `1b816f4` |
| (b) Privacy page | **Missing** → built (section in About screen) | `1b816f4` |
| (c) R8/minify + ProGuard rules | **Missing** → built | `fe6baaa` |
| (d) Adaptive icon | **Partial** (density PNGs only) → completed | `79a24cf` |
| (e) HANDOFF release section | **Missing** → this commit | — |
| Debug guards in release | **Already correct** — `kDebugMode \|\| !kReleaseMode` on Developer section, `!kReleaseMode` on pack loader | pre-existing |
| SRS box 0→1 for lesson saves | Fixed | `80ed37d` |
| Performance test flakiness | Tagged `@Tags(['performance'])` | `80ed37d` |

---

#### Cumulative feature status

| Area | Status |
|---|---|
| A–Z browse + search + form-index | Done |
| Word detail + sense chips + TTS | Done |
| Categories grid + detail | Done |
| Compare mode + similarity highlight | Done |
| Vocabulary tab + SRS | Done |
| Practice (flashcard / choice / typing / dictation) | Done |
| Daily practice reminder | Done |
| Speech recognition (Vosk offline, engine selector, online opt-in, mic in search + translate) | Done (Round 13) |
| Sentence translation (ML Kit on-device) | Done — works on device (Play Services required; Honor TFY-LX1 diagnosed in Round 5b) |
| Structured learning path | Done (Round 14) |
| About + Legal (attributions, privacy, licenses) | Done (Round 15) |
| R8 / ProGuard for release APK | Done (Round 15) |
| Adaptive app icon (placeholder) | Done (Round 15) |
| Japanese pack | Not started (Phase 2) |
| Desktop build (Windows) | Not started (Phase 3) |

---

## Release / signing notes

### Current state
The release build **signs with the debug keystore** (`signingConfigs.getByName("debug")`).  
This is intentional for sideload testing — `flutter run --release` works without further setup.  
R8 minification and resource shrinking are now enabled; ProGuard rules are in `app/android/app/proguard-rules.pro`.

### Before distributing to anyone else

1. **Generate a production keystore** (do this once; keep the file and passwords safe):
   ```
   keytool -genkey -v -keystore lexiloom-release.jks \
     -alias lexiloom -keyalg RSA -keysize 2048 -validity 10000
   ```
   Store `lexiloom-release.jks` **outside the repository** (never commit it).

2. **Create `key.properties`** in `app/android/` (also gitignored):
   ```properties
   storeFile=/path/to/lexiloom-release.jks
   storePassword=...
   keyAlias=lexiloom
   keyPassword=...
   ```

3. **Update `build.gradle.kts`** to read from `key.properties`:
   ```kotlin
   val keystoreProperties = java.util.Properties()
   keystoreProperties.load(file("key.properties").inputStream())
   
   signingConfigs {
       create("release") {
           keyAlias = keystoreProperties["keyAlias"] as String
           keyPassword = keystoreProperties["keyPassword"] as String
           storeFile = file(keystoreProperties["storeFile"] as String)
           storePassword = keystoreProperties["storePassword"] as String
       }
   }
   buildTypes {
       release {
           signingConfig = signingConfigs.getByName("release")
           isMinifyEnabled = true
           isShrinkResources = true
           proguardFiles(
               getDefaultProguardFile("proguard-android-optimize.txt"),
               "proguard-rules.pro",
           )
       }
   }
   ```

4. **Build the release APK:**
   ```
   cd app
   C:\tools\flutter\bin\flutter.bat build apk --release
   # output: build/app/outputs/flutter-apk/app-release.apk
   ```

5. **Sideload to device:**
   ```
   adb install build/app/outputs/flutter-apk/app-release.apk
   ```

6. **Verify after install:**
   - Settings → Developer section **not visible** (kDebugMode-guarded ✓)
   - Push real packs and open Browse → words appear, search works
   - Open Settings → About & Legal → version shown, licenses open
   - R8 did not remove any critical class: check logcat for `ClassNotFoundException`

### After R8 — what to watch for
If the release APK crashes on first launch or on a specific feature, check logcat for:
- `ClassNotFoundException` or `NoSuchMethodError` → add a `-keep` rule to `proguard-rules.pro`
- `vosk.*` missing → add `-keep class org.vosk.** { *; }`
- `mlkit.*` missing → add `-keep class com.google.mlkit.** { *; }`
- notification not firing → add `-keep class com.dexterous.flutterlocalnotifications.** { *; }`

The debug APK (`flutter run`) runs without R8 and can be used to isolate whether a crash is R8-related or not.

### App icon — replacing the placeholder
The current icon (teal background + white translate symbol) is a placeholder:
- `app/android/app/src/main/res/drawable/ic_launcher_foreground.xml` — vector foreground
- `app/android/app/src/main/res/values/ic_launcher_background.xml` — background color
- `app/android/app/src/main/res/mipmap-*/ic_launcher.png` — density-bucket fallbacks (unchanged)

Replace the foreground XML with a real vector or swap in density PNG files (`ic_launcher_foreground.png`) once the final icon is designed.

---

## How to run (updated)

```powershell
# 1. Build fixture databases
python app/tool/build_fixtures.py

# 2. Run tests (excludes tagged performance tests)
cd app
C:\tools\flutter\bin\flutter.bat test --exclude-tags performance

# 3. Run performance tests in isolation (requires pack_en_perf.db)
#    python app/tool/generate_synthetic.py     ← generate first if absent
C:\tools\flutter\bin\flutter.bat test test/performance_test.dart

# 4. Analyze
C:\tools\flutter\bin\flutter.bat analyze

# 5. Run on Android (debug build, fixture packs)
C:\tools\flutter\bin\flutter.bat run

# 6. Run release build (R8 minification, debug keystore)
C:\tools\flutter\bin\flutter.bat run --release
# or build APK:
C:\tools\flutter\bin\flutter.bat build apk --release
```
