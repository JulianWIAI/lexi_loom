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
3. **Performance test** (`test/performance_test.dart`):
   - Load 150k-row pack into `SqliteLemmaRepository`
   - Assert first page < 16 ms (not 100 ms — that is the user-visible target;
     the internal Dart call budget is tighter)
   - Assert letter-jump < 10 ms
   - Assert search "ba" < 10 ms

### Phase 1 remaining scope

4. **CategoriesScreen** — grid of ~12 categories from base.db, then lemma list.
   Data already in fixtures.  Needs `CategoryRepository`, `CategoryScreen`,
   `CategoryDetailScreen`.
5. **Font scale 1.6× widget tests** for BrowseScreen and WordDetailScreen.
6. **TtsService stub** — abstract interface + `PlatformTtsService` (flutter_tts).
   Speaker buttons on headword, language cards, example.  Phase 2 fully implements.
7. **Phase 1 acceptance checklist** (CLAUDE.md §15):
   - Runs offline (airplane mode on Android)
   - Search < 100 ms on core data
   - No analyzer warnings

---

## Open questions for the user

- **FTS5 on Android confirmed?** (run `flutter run`, check console output)
- **1B screens acceptable?** (visual check on phone)
- **CategoriesScreen scope in Phase 1?** (CLAUDE.md §15 says Browse + search + word
  detail for Phase 1; categories could slip to Phase 2 if time is short)
- **Performance numbers acceptable?** (collect after generating the 150k pack)
- **Jaccard 0.6 acceptable as placeholder?** (needs real packs to tune)

---

## Key constants / paths to know

| Thing | Value |
|---|---|
| Flutter | `C:\tools\flutter\bin\flutter.bat` |
| App dir | `c:\Users\julia\source\repos\lexiloom-app\app` |
| Schema version range | 1–1 (`kSchemaVersionMin/Max` in `core/constants.dart`) |
| Seed colour | `0xFF007A7A` |
| FTS5 Jaccard threshold | `kJaccardThreshold = 0.6` in `sense_merger.dart` |
| Perf pack default rows | 150 000 (`--rows N` to override) |
| sqlite3 on Windows | 3.54.1, FTS5 confirmed ✓ |
| sqlite3 on Android | **not yet verified** ← do this first |
