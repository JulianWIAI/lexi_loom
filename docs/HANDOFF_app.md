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
    models/               8 @immutable value types
    repositories/         LemmaRepository, SqliteLemmaRepository,
                          WordDetailRepository, SqliteWordDetailRepository,
                          SenseMerger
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
