# App-layer decisions log

Decisions made during the `feature/app-shell` session. This file is merged
into `docs/DECISIONS.md` when the branch is reviewed.

---

## 2026-11-18 — sqlite3 v3.x replaces sqlite3_flutter_libs

**Decision:** Remove `sqlite3_flutter_libs` from `pubspec.yaml`.

**Reason:** `sqlite3` v3.x uses Dart hooks to bundle the native library
automatically on Android, Windows, Linux and macOS. `sqlite3_flutter_libs`
(v0.6.0+eol) is marked end-of-life and does nothing for v3.x. It was removed
to keep the dependency list minimal and accurate.

**Effect on tests:** `flutter test` on Windows resolves the native SQLite
library via Dart hooks without any extra configuration — no DLL copy, no
environment variable required.

---

## 2026-11-18 — dart:io imported directly in PackManager

**Decision:** `data/pack_manager.dart` imports `dart:io` at the top level.

**Reason:** Lexi Loom targets Android and Windows only (web is explicitly out
of scope; see CLAUDE.md §17). A convoluted dynamic-dispatch workaround was
tried to avoid the import, but it produced analyzer warnings and unnecessary
complexity. A direct import is clean, testable and correct for our targets.

---

## 2026-11-18 — Fixture .db files are gitignored; .sql sources are committed

**Decision:** `app/assets/db/*.db` and `app/test/fixtures/db/*.db` are
gitignored. Only the `.sql` source files in `app/test/fixtures/` are
committed.

**Reason:** Binary SQLite files grow with every rebuild and produce noisy diffs
that are unreadable in pull requests. The `.sql` files are human-readable,
diff-friendly and serve as documentation of the fixture schema.

**Build step:** Run `python app/tool/build_fixtures.py` once after cloning (or
after changing a fixture `.sql` file) to regenerate `app/assets/db/base.db`,
`pack_en.db`, `pack_de.db`, and `pack_es.db`. Tests build their own in-memory
databases via `DbBuilder` and never depend on the generated files.

**Future:** When real data-pipeline packs are ready they replace the fixture
assets in `app/assets/db/`; the scripts in `app/tool/` remain useful for
local development without a full pipeline run.

---

## 2026-11-18 — Build scripts placed in app/tool/

**Decision:** `build_fixtures.py` and `generate_synthetic.py` live in
`app/tool/`, not in `data-pipeline/` or the repo root.

**Reason:** These scripts operate solely on `app/` artifacts (fixture SQL →
app assets) and have no dependency on the data pipeline. Placing them in a
dedicated `app/tool/` folder keeps the concerns separated and makes the
build step self-contained for contributors who only work on the Flutter code.

---

## 2026-11-18 — Pack assets shipped as Flutter assets (Phase 1A)

**Decision:** `base.db`, `pack_en.db`, `pack_de.db`, and `pack_es.db` are
declared as Flutter assets in `pubspec.yaml` under `assets/db/`. On first
launch `PackManager.open()` copies them to the application documents directory.

**Reason:** Flutter assets are bundled in the APK/AppBundle and are always
present; this avoids a network download for the initial set of packs and
satisfies the fully-offline requirement.

**Replacement in Phase 3:** The pack manager (Phase 3) will allow the user to
download and install additional packs. Those packs land directly in the
documents directory and are discovered at runtime by scanning the folder.
The asset-copy logic in `PackManager._copyAssetIfNewer` already handles the
"asset newer than installed copy" case by comparing `meta.build_date` values.

---

## 2026-11-18 — Schema version range: 1–1

**Decision:** `kSchemaVersionMin = 1`, `kSchemaVersionMax = 1`.

**Reason:** Only one schema version exists at this point. Both constants are
in `core/constants.dart` so bumping them when a new schema ships requires a
single-line change.

**Error handling:** A `PackSchemaException` is thrown during `PackManager.open`
and surfaced to the user on the splash screen with a clear message that names
the found version and the supported range. The user is told to update the app
or reinstall the packs.

---

## 2026-11-18 — Dictionary and target language choices come from base.db

**Decision:** The settings screen populates its dictionary-language and
target-language selectors from the `language` table in `base.db` via
`PackManager.availableLanguages`. No language list is hardcoded in UI code.

**Reason:** CLAUDE.md §14.3 and §7 both require that adding a language pack
requires no code change. If the selectors were hardcoded, adding a new
language would require a UI update.

**UI language selector:** The UI-language selector is an exception — it is
restricted to `_kAvailableUiLocales` (currently `['en']`), because displaying
the app in a language requires a compiled ARB file, not just a data pack.

---

## 2026-11-18 — Riverpod 3.x API: .asData?.value instead of .valueOrNull

**Decision:** All widgets use `asyncValue.asData?.value ?? fallback` to read
nullable provider values.

**Reason:** `AsyncValue.valueOrNull` does not exist in `flutter_riverpod`
v3.5.x. The correct Riverpod 3.x idiom for a nullable read without throwing
is `.asData?.value`.

---

## 2026-11-18 — SettingsService is not auto-disposed

**Decision:** `settingsServiceProvider` is a plain `FutureProvider` (not
auto-dispose). All setting notifiers depend on it, so it must remain alive for
the full app lifetime.

---

## 2026-11-18 — favorites / history key scheme (placeholder)

**Note for Phase 2:** `user.db` (drift) stores favorites and history with
`lemma_key = lang + ':' + lemma_id`. When a pack is rebuilt, lemma IDs can
change. The fallback lookup key is `lang + ':' + text + ':' + pos` (see
CLAUDE.md §5.3). This decision is deferred to Phase 2 when `user.db` is
implemented; the note here is to ensure it is not forgotten.

---

## 2026-11-18 — Sense-group Jaccard threshold: 0.6 (placeholder)

**Decision:** `kJaccardThreshold = 0.6` in `lib/data/repositories/sense_merger.dart`.

**Reason:** No real production packs are available during Phase 1. The value must be
tuned against real data once packs with real concept links are available. A value that
is too low merges distinct senses; too high fragments synonymous micro-senses. The
constant is in `SenseMerger` so a one-line change adjusts it.

**Next step:** After Phase 0 packs are ready, run the reviewer samples
(`out/review_<lang>.txt`) and manually check that the sense groupings feel correct for
polysemous words like "bank", "light", "casa", "Hand". Adjust the constant if groups
are over- or under-merged.

---

## 2026-11-18 — Keyset paging on text_sort for Browse

**Decision:** `BrowseScreen` uses keyset paging (`text_sort > afterKey`) on the existing
`idx_lemma_sort` index rather than OFFSET paging.

**Reason:** OFFSET paging requires scanning and discarding all skipped rows, making deep
pages slow on 150 000-row full packs. Keyset paging seeks directly to the cursor using
the existing index. Dart-side deduplication (grouping consecutive rows sharing
`lower(text)`) handles the noun/verb rows of one headword without a GROUP BY.

**Batch multiplier:** The repository fetches `limit × 3` raw rows per page to have
headroom for Dart-side deduplication before returning `limit` headwords.

---

## 2026-11-19 — schema_version 1 → 2 (metadata-only change)

**Decision:** App now accepts `schema_version = 2` only (`kSchemaVersionMin = kSchemaVersionMax = 2`).

**What changed:** The data-pipeline bumped `schema_version` from `'1'` to `'2'` in the `meta`
table of all four databases (`base_app.db`, `pack_en.db`, `pack_de.db`, `pack_es.db`).
This is a **metadata-only increment** — every table structure, column name, index, and FTS5
definition is identical between v1 and v2. No app query code required changes.

**CLAUDE.md §5 status:** Accurate and up to date. The schema DDL documented there matches
the real pipeline output exactly, as verified by `real_pack_contract_test.dart`.

**Why drop v1 support:** No real v1 packs exist outside the fixture files, which were
updated to v2 in the same commit. Keeping a v1 lower bound would add dead code.

---

## 2026-11-18 — ß in text_unaccented: Python normaliser gap

**Decision:** `TextUtils.stripAccents` preserves ß (U+00DF) unchanged, matching
Python `normalizer.text_unaccented` which uses `str.lower()` (not `str.casefold()`).
ß has no canonical NFD decomposition.

**Gap:** A user typing "strasse" will NOT find "Straße" via FTS5 prefix search because
the stored `text_unaccented` is "straße" (ß intact). "stra" (the four-character prefix
before ß) will find it. The Python pipeline test `test_german_sharp_s` uses a loose
assertion that permits this result.

**Fix path:** Change the Python pipeline to use `casefold()` instead of `lower()` in
`text_unaccented`, or add an explicit ß→ss substitution before stripping. This requires
regenerating all German packs and updating `normalization_cases.csv`. Deferred to the
next pipeline quality pass.
