# DECISIONS.md — Architecture and Design Decision Log

This file is append-only. Every decision that is not obvious from the code, that
involves a trade-off, or that future contributors might question must be recorded
here with its date, rationale, and alternatives considered.

---

## Format

```
## YYYY-MM-DD — Short title

**Decision:** What was decided.
**Rationale:** Why this was the right call given the constraints.
**Alternatives considered:** What else was evaluated and why it was rejected.
**Follow-up:** Any open questions or expected revisits.
```

---

## 2026-11-18 — Project directory location

**Decision:** Repository created at `C:\Users\julia\source\repos\polyglot-pocket` (renamed to lexi_loom on GitHub; local path kept as-is).
**Rationale:** `source\repos` is the existing convention on this machine.
**Alternatives considered:** `C:\Users\julia\Projects` (did not exist).
**Follow-up:** None.

---

## 2026-11-18 — Python version

**Decision:** Use Python 3.14.3 (system default) for the data pipeline.
**Rationale:** 3.14 satisfies the CLAUDE.md requirement of Python 3.11+.
**Alternatives considered:** None; this is the system Python.
**Follow-up:** Verify that `wordfreq` supports Python 3.14 before `pip install`.
  If it does not, consider a frequency source that ships pre-built wheels for 3.14,
  or install a secondary Python 3.12/3.11 environment.

---

## 2026-11-18 — Single Wiktextract dump for all languages

**Decision:** Use only `kaikki_en.jsonl.gz` (English Wiktextract) as the source for all languages (EN, DE, ES). Filter by `entry["lang_code"]` to extract German and Spanish headword entries.
**Rationale:** The planned separate German (`de-extract.jsonl.gz`) and Spanish (`es-extract.jsonl.gz`) dumps returned HTTP 404. English Wiktionary already contains headword entries for words in other languages (e.g. "Bank (German)" with `lang_code='de'`, IPA, gender tags), so no data quality is lost for the core vocabulary.
**Alternatives considered:** Finding correct kaikki.org DE/ES dump URLs — rejected because page-scraping returned ambiguous results and the single-file approach is simpler.
**Follow-up:** Coverage report after `validate` will confirm whether English Wiktionary DE/ES entries cover the core 3000. If <60%, revisit native-language dumps or supplement with Open Multilingual WordNet.

---

## 2026-11-18 — Phase 0C: five data-quality fixes

**Decision:** Implemented five fixes to build_base.py, build_pack.py, tatoeba_index.py, db_schema.py and validate.py as specified in Prompt 0C.

**Finding 1 (inflected forms):** Form-of entries are detected by pipeline/form_of_detector.py and excluded from lemma rows. Their frequency counts are rolled up into the target lemma before computing freq_rank. Detector checks senses[n].form_of and common form-of gloss prefixes.

**Finding 2 (is_core per headword):** Core selection now groups by lower(text), takes the minimum freq_rank of content-POS rows with a concept link, selects the top 3000 headword texts, and marks every row of those headwords. Content POS excludes names, symbols, affixes, contractions and punctuation. The LIMIT 3000 now counts distinct headwords, not rows.

**Finding 3 (concept links per entry):** pending_link now has columns (lang_code, word_lower, pos, entry_idx, concept_id). EN entries are numbered by their order of appearance in the dump within (word_lower, pos). DE/ES translation targets use entry_idx=0, filtered by the POS of the English source entry. Limitation: if a future Wiktionary dump reorders entries of the same (word, pos) group, concept assignments shift; acceptable because stable_key keeps concept identity stable and entry_idx is never surfaced to the user.

**Finding 4 (example quality):** Sentences are chosen by quality: 4–15 words, exact written form (case-sensitive for German nouns), prefer sentences with at least one translation. example_translation table replaces the single translation_en column. author is NULL pending sentences_detailed.csv download.

**Finding 5 (extended validate):** validate now reports concept distribution, inflected-form count in core, identical-concept-set headwords, example_translation coverage, pair coverage matrix, and writes out/review_<lang>.txt for manual review.

---

## 2026-11-19 — Italian articles stored as NULL

**Decision:** `lemma.article` is NULL for all Italian entries. `_GENDER_TO_ARTICLE['it']` is set to `{}` in `build_pack.py`. Gender (m/f) is stored normally.

**Rationale:** Italian article selection (il/lo/l'/la/i/gli/le) depends on the phonological context of the following word (masculine noun starting with s+consonant or z gets "lo", a vowel gets "l'", otherwise "il"), not on grammatical gender alone. The Wiktextract dump provides gender tags but not the phonological environment, so the article cannot be reliably derived. Shipping a guessed "il"/"la" would be wrong for a substantial fraction of entries (lo/gli/l') and mislead language learners.

**Alternatives considered:** Hardcoding "il"/"la" as the most common masculine/feminine forms — rejected because it produces incorrect forms for a large minority (e.g. "lo studio", "l'uomo") with no way to flag them in the UI.

**How the app should show Italian gender:** Display gender badge (m/f/n) only, omit the article slot. The word detail card shows e.g. "m" rather than "il m". This matches the approach used for English, which also has no stored article.

**Follow-up:** If Wiktextract ever exposes a canonical article per headword (some entries include it in the head template expansion), revisit and populate the column in a rebuild.


## 2026-11-21 — Practice reminder uses inexact alarm (no SCHEDULE_EXACT_ALARM)

**Decision:** `FlutterLocalNotificationsService.scheduleDailyReminder` uses `AndroidScheduleMode.inexactAllowWhileIdle` instead of `exactAllowWhileIdle`. `SCHEDULE_EXACT_ALARM` is not declared in `AndroidManifest.xml`.

**Rationale:** `SCHEDULE_EXACT_ALARM` is a restricted permission on Android 12+ (API 31+). Google Play requires a declared use-case justification and may revoke it on install for apps without a valid reason (alarms, calendar). A daily vocabulary reminder tolerates a few minutes of Doze-mode delay; exact timing is not required. `inexactAllowWhileIdle` wakes the device during Doze maintenance windows and is sufficient.

**Alternatives considered:** Exact alarm — rejected due to Play Store friction and unnecessary permission scope. `USE_EXACT_ALARM` (softer alternative) — deferred unless reports show inexact reminders failing.

**Follow-up:** If reminders consistently fail on a specific device, re-evaluate `USE_EXACT_ALARM` or switch to `WorkManager` for the daily trigger.

## 2026-11-22 — Round 18: Guided/Free path mode, path overview, save-as-list, learned state

**Decision:** Round 18 adds the following to the structured learning path:
1. **Guided/Free toggle** — `pathModeProvider(lang)` backed by `SettingsService.getPathMode/setPathMode` using the key `path_mode_<lang>`. Implemented as a lambda-based `FutureProvider.autoDispose.family` rather than a `FamilyAsyncNotifier` because `FamilyAsyncNotifier` does not exist in Riverpod 3.x. The toggle uses `SegmentedButton<String>` in `PathSection`.
2. **Path overview screen** — `PathOverviewScreen` with per-level progress rings, reached via `kRoutePathOverview = 'path-overview'`. Language is passed as `GoRouterState.extra` (a bare `String`), consistent with how other simple-argument screens work in this codebase.
3. **Save-as-list** — `SaveAsListButton.showSaveDialog` creates/deduplicates lists via `VocabListRepository.createListFromWords`. Duplicate detection is name + language. `ProviderScope.containerOf(context).read(...)` accesses Riverpod from the static helper without a `WidgetRef`.
4. **Learned state (schema v8)** — `markLearned`, `watchLearnedCountInBand`, `watchLearnedCountInList` added to the abstract `VocabRepository` interface so the overview screen and Learn tab can access them without depending on the concrete Drift implementation.
5. **Learn tab list filtering** — My Lists shows `source == 'user'` lists scoped to `dictLang`; Guided Lists shows `source != 'user'` lists for the same language. Filtering is done locally in `LearnScreen.build` from the full list stream rather than adding a new family provider, keeping provider count manageable.

**Rationale:** Keeping the learned state in `vocab_entries.learned_at` (instead of a separate progress table) means path progress and vocabulary share one source of truth. The `markLearned` call in `LessonFlowNotifier.saveAndFinish` follows the same word-by-word loop already used for `add`, so the transaction cost is minimal.

**Alternatives considered:** Storing learned state in `path_progress_entries` — rejected because it would require a join to count learned words per vocabulary list. A separate `FamilyAsyncNotifier` for `pathMode` — rejected because Riverpod 3.x removed the `FamilyAsyncNotifier` base class.

**Follow-up:** The pack-not-installed card in `PathSection` shows a generic message without the language name. If a language-name lookup from the pack manager proves useful, it can be added in a later round.

## Round 18 / Item 0 — Design audit (2026-11-22)
### Changed
- word_detail_screen.dart: Fraunces headword in AppBar title (headlineMedium, w700)
- language_card.dart: surfaceContainerHighest card body, 3dp primaryContainer left accent band via inner Container+Border
- translate_screen.dart: Card-wrapped language pickers with surfaceContainerHighest, FilledButton for Translate, FilledButton.tonal for model download, Card-wrapped Output
- app_shell.dart: reinforced SafeArea on _DictionarySegmentedBar so status-bar inset is respected even if outer SafeArea is absorbed
### Already compliant
- LearnScreen, SettingsScreen (D3 cards), PracticeScreen (all modes), SessionSummaryScreen,
  BrowseScreen, ExploreScreen, CategoriesScreen, HistoryScreen, KanaChartScreen,
  KanaTrainerScreen, VocabScreen, AboutScreen
