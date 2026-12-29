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

---

## 2026-11-22 — Round 18b: completion of missing Round 18 items

**Decision:** Implemented all items identified as NOT DONE in the Round 18b audit.

**0a Translate tab — history as cards:** `_buildHistory` now wraps each `ListTile` in a `Card(color: surfaceContainerHighest)` matching the language-picker and output-box style on the same screen.

**0a Word detail — add-to-list button:** `_AddToListButton` added to the AppBar alongside `AddVocabButton`. On tap it calls `vocabRepository.findByWord`; if no entry exists it auto-adds one, then opens `AddToListSheet`. This covers the "add already-saved word to a different list" case that `AddVocabButton` alone does not.

**0b Widget test:** `app_shell_segmentedbar_test.dart` verifies that the three segmented-bar labels (Explore, Browse, History) render without RenderFlex overflow at 360 × 800 dp with a 1.3× outer text scale. Tests the `TextScaler.noScaling` pattern directly rather than via the full `AppShell` + GoRouter stack (which caused `pumpAndSettle` hangs in the test runner).

**1c Lesson descriptions — start screen:** `LessonScreen` AppBar now shows a two-line title during the learn step: the unit name + lesson number on line 1, and `PathLesson.descriptionFor(args.unitName, args.words)` on line 2 (`bodySmall`, single-line ellipsis). Quiz and Summary steps retain their single-line titles.

**2a Save unit as list:** `PathUnitTile` now has a compact `playlist_add_outlined` `IconButton` next to the unit name heading. Tapping it calls `SaveAsListButton.showSaveDialog` with all words from all lessons in the unit.

**2b Save category as list:** `CategoryDetailScreen` watches `categoryHeadwordsProvider` to obtain the headword list and renders a `playlist_add_outlined` AppBar action when headwords are loaded and `dictLang != 'en'`.

**2c "Already saved — open" action:** `SaveAsListButton.showSaveDialog` now shows an "Open" `SnackBarAction` when `result.alreadyExisted == true`. The action calls `GoRouter.of(context).goNamed(kRouteLearn)` to navigate to the Learn tab where the list is visible.

**Save-as-list API change:** `SaveAsListButton.showSaveDialog` `words` parameter changed from `List<PathWord>` to `List<({String headwordText, String englishGloss, int? freqRank})>` — the same record type accepted by `VocabListRepository.createListFromWords`. Callers (`PathLessonTile`, `PathUnitTile`, `CategoryDetailScreen`) now do the conversion themselves.

**Two-way sync tests:** Three tests added to `vocab_repository_test.dart` (group "markLearned — two-way sync"). They use a real in-memory `UserDatabase` to verify: (1) `markLearned` increments `watchLearnedCountInBand`; (2) `markLearned` increments `watchLearnedCountInList` when the entry is in the list; (3) `markLearned` on a word not in the list leaves the list count at 0. These tests also uncovered a bug in `DriftVocabRepository.markLearned`: the `insertOnConflictUpdate(ON CONFLICT("id"))` path conflicts with the unique-triple constraint when the row already exists. Fixed by switching the first step to `InsertMode.insertOrIgnore` (creates the row only if absent; UPDATE in the second step then sets `learned_at` unconditionally).

**Test totals:** 773 pass, 2 pre-existing failures in `translate_tts_test.dart` (unrelated to this round).

**Alternatives considered:** A list-detail screen for the "Open" action — rejected; no such screen exists yet and navigating to the Learn tab is sufficient. Full GoRouter + AppShell for the segmented-bar test — rejected after a 10-minute test timeout; the pattern-level test is equivalent and far faster.

---

## 2026-11-22 — Round 18c: visual fixes from phone screenshots

**Decision:** Implemented six visual fix items. Rule: tokens/components only, no new hardcoded colors in widget code.

**Item 1 — Path nodes locked state:** `PathLessonNode.locked == true` now sets the center child to ONLY a lock icon using the `notStarted` muted body/ring colors. The old `Opacity(0.45) + Stack` overlay is removed — it caused the lesson number to bleed through, creating visual ambiguity. `path_lesson_node_test.dart` now has 5 widget tests covering all four states (completed/next/notStarted/locked, plus locked-next). The T6 test in `path_winding_view_test.dart` is updated to use `pathMode: 'free'` since in guided mode lesson 2 is correctly locked and shows only the lock icon — the test premise "not-started shows number" only holds when no lessons are locked.

**Item 2 — Path content:** `PathLevelSection` title now appends the descriptive name from `kPathLevelNames` (e.g. "Level 1 — First Steps"). `PathUnitTile` shows a one-line preview below the unit name: word count + first three word texts from the first lesson (e.g. "14 words · bank, house, door").

**Item 3 — Guided/Free toggle:** Already done in Round 18 — the Free segment already had `Icons.lock_open_outlined`. No change.

**Item 4 — Learn tab:** `_LearnTile` and `_ListCard` are now wrapped in `Card(color: surfaceContainerHighest)` matching `JapaneseSectionCard`. The Guided Lists section is always shown (not hidden when empty); empty state shows the string `learnGuidedListsEmpty`. `AppBarTheme(surfaceTintColor: Colors.transparent)` added to both light and dark `ThemeData` so AppBars do not pick up a tinted elevation color on scroll.

**Item 5 — Word card:** Six named language accent color constants (`kLangDE` saffron, `kLangES` vermilion, `kLangFR` cobalt, `kLangIT` plum, `kLangNL` sky, `kLangJA` sakura) added to `app_colors.dart`. The map `kLanguageAccentColorValues` added to `constants.dart`. `LanguageCard` left-strip now uses the per-language accent color (falls back to `primaryContainer` for 'en'). A one-line sense label (muted, italic, ellipsis) is shown next to the language badge. Compare and add-to-list AppBar buttons moved to a `PopupMenuButton` overflow menu; the AppBar keeps only the bookmark (AddVocabButton) and speaker buttons. The `_AddToListButton` widget class is replaced by the top-level `_openAddToListSheet` function called from both the button and the popup handler.

**Item 6 — Translate:** Source input field is now wrapped in `Card(color: surfaceContainerHighest)` with a borderless `TextField` inside, matching the language-picker and output cards. Golden files for `LearnScreen` and `PathWindingView` regenerated to match the new visuals.

**Test totals:** 778 pass, 2 pre-existing failures in `translate_tts_test.dart` (unrelated to this round).

## 2026-11-23 — Japanese input and output in Translate

**Decision:** Add Japanese to both Translate selectors. When Japanese is the source, convert ASCII romaji to hiragana before on-device translation; preserve kana and kanji input unchanged. When Japanese is the target, use the configured Japanese display mode and show a kana reading only when it is available from the Japanese pack (or the result is already kana).

**Rationale:** ML Kit does not reliably interpret romanized Japanese, while the app already supports Japanese display preferences and reading lookups. A small pure-Dart converter avoids another dependency. Not deriving readings for unknown kanji avoids presenting guessed linguistic data.

**Alternatives considered:** Sending romaji directly to ML Kit — rejected because the input is not reliably recognized as Japanese. Guessing a reading from the kanji — rejected because kanji readings are ambiguous.

**Follow-up:** Japanese pack coverage determines whether machine-translated Japanese headwords can show a reading; sentence results without a pack reading remain in the returned script.

## 2026-11-23 — Translate model readiness and retries

**Decision:** Check installed ML Kit models for both the selected source and target languages. Download each missing model with a two-minute timeout, refresh status after the attempt, and keep failures visible with a retry action.

**Rationale:** On-device translation requires language models for the selected pair. Checking only the target could let Japanese-source translations reach ML Kit without its model. A bounded download prevents an indefinite spinner, while status refresh handles downloads that finish but are not immediately reflected by the manager.

**Alternatives considered:** Downloading only the target model — rejected because the source model may also be missing. Retrying silently — rejected because the user needs to know when translation remains unavailable.

**Follow-up:** Verify model readiness and offline behavior on Android with actual ML Kit downloads; widget tests use a fake service.

## 2026-11-23 — Scrollable typing practice questions

**Decision:** Typing-practice prompts, input, and answer feedback share a scrollable region. The Check/Next action stays in a safe-area footer so it remains reachable for long prompts and feedback.

**Rationale:** Long definitions and incorrect-answer feedback can exceed a phone's available height. Scrolling avoids vertical overflow without truncating learner content, while a fixed footer keeps progression available.

**Alternatives considered:** Clamping the prompt or expected-answer text — rejected because it hides vocabulary context. Keeping all controls in a single non-scrollable column — rejected because tall content can overflow.

**Follow-up:** Validate long prompts and wrong-answer progression at phone-sized layouts in the widget test; verify on device.

## 2026-11-23 — Repeating practice rounds

**Decision:** Practice route scopes its notifier per navigation push. The summary screen's Done action resets the completed deck to card 1 with fresh answer flags and zeroed counts; it retains each entry's latest saved SRS state. The AppBar back button remains the exit path.

**Rationale:** A completed notifier must not leak into a later route instance, and learners need an immediate repeat path even when SRS has scheduled those cards for a future review. Reading the latest persisted entry before each SRS update prevents repeated rounds from calculating against stale review state.

**Alternatives considered:** Rebuild only from the due queue — rejected because immediately reviewed cards are intentionally not due yet. Popping on Done — rejected because it cannot start another round without an extra navigation step.

**Follow-up:** Reopening Practice creates a fresh route-scoped session and follows the normal due/new selection rules; Done on the completed screen repeats the exact deck immediately.

## 2026-11-23 — Practice batching and cycle replay

**Decision:** Practice sessions use batches of 10, 20, or 30. After a batch, Done loads remaining due/new entries from the selected pool; reviewed entries have their SRS state persisted before leaving the batch. When the pool is exhausted, the session replays its completed cycle in the same batch size. A previously saved cap of 50 falls back to the default of 20.

**Rationale:** Replaying a just-completed batch skips remaining vocabulary, while loading every entry at once defeats the selected batch size. Keeping a cycle snapshot allows a learner to continue through the remaining pool and then repeat the full cycle without weakening SRS eligibility during the active cycle.

**Alternatives considered:** Repeating the exact current batch after every Done — rejected because unreviewed entries are skipped. Resetting SRS dates to make reviewed cards immediately due — rejected because it corrupts the spaced-repetition schedule.

**Follow-up:** Reopening an unfinished route uses the repository's due/new selection and naturally skips cards whose SRS state has moved them out of today's queue.

## 2026-11-23 — Guided-list promotion and checked lesson words

**Decision:** Saving a path unit/category reuses a same-named list, updates its source to `path` or `category`, and adds missing entries. A lesson card's flipped side includes a Mark as learned action that saves the word and learned timestamp immediately; it is available in the vocabulary/practice pool from either path mode.

**Rationale:** Returning early for a duplicate list left user-created lists under My Lists and omitted newly selected words. Saving checked lesson words immediately makes them available to practice without waiting for the end-of-lesson quiz; Guided and Free lessons use the same flow.

**Alternatives considered:** Creating a second list for the same unit/category — rejected because it duplicates the user's saved list. Waiting until quiz completion to save checked words — rejected because Free-path learners need immediate trainer access.

**Follow-up:** The lesson quiz continues to include the full lesson as part of the existing guided progression; checked words also enter the shared vocabulary pool immediately.

## 2026-11-23 — Flippable learning-path cards

**Decision:** The learn-step state tracks the current card's face. The front shows the headword, Japanese reading when applicable, and part of speech; tapping the card reveals its existing English gloss and category when available. Advancing creates the next card face-up. The existing final-card transition to the lesson quiz remains unchanged.

**Rationale:** New lesson vocabulary should be revealed on demand without embedding quiz input in the learn card. Keeping the flip flag in lesson state makes advancing reset the face reliably.

**Alternatives considered:** Showing the gloss on the front — rejected because it defeats active recall. Replacing the existing lesson quiz — rejected because this request only changes the learn-card presentation.

**Follow-up:** PathWord does not currently carry examples or free-form notes, so the back shows only the model's available gloss and category.

## 2026-11-23 — Learning-path card meanings and Japanese display

**Decision:** Populate lesson words with the English gloss of their first sense-ranked linked concept. Show the gloss as the primary card-back content and the category as a secondary chip. Render Japanese headwords through the shared display-mode helpers.

**Rationale:** PathWord already carries concept-linked vocabulary and category data, but its repository did not include `concept.gloss_en`; the card could therefore appear blank except for its category. Reusing the shared Japanese formatter keeps lesson cards consistent with dictionary and translation cards.

**Alternatives considered:** Picking an arbitrary linked sense — rejected in favor of `sense_rank`. Showing romaji regardless of preference — rejected because the setting must govern all Japanese displays.

**Follow-up:** Examples and notes are not present in PathWord and remain out of scope until the path data model includes sourced fields for them.

## 2026-11-23 — Category lookup isolate arguments

**Decision:** Copy database paths into local string variables before calling `Isolate.run`; the closure receives only those paths and scalar query parameters, never repository state or open SQLite handles.

**Rationale:** An instance-field read inside the closure implicitly captured `SqliteCategoryRepository`, whose FFI database handles cannot cross isolate boundaries.

**Alternatives considered:** Run the production category query synchronously — rejected because the indexed file-backed query is intentionally offloaded to avoid blocking the UI.

## 2026-11-23 — Multiple-choice quiz layout

**Decision:** Keep multiple-choice prompts and options in a scrollable region, and pin the answer-dependent Next action below it inside the safe area.

**Rationale:** Long definitions and answer feedback can exceed a phone's available height. A scrollable question area prevents overflow while the fixed action remains reachable after either answer.

**Alternatives considered:** Put Next at the end of the scrollable content — rejected because it can remain below the viewport after answering.

## 2026-11-23 — Cellular translation-model downloads

**Decision:** Require Wi-Fi for ML Kit model downloads by default. Persist a Translate-screen opt-in that allows cellular downloads and pass the inverse preference as `isWifiRequired` for every managed language.

**Rationale:** Translation models can be large, so users should explicitly choose whether they may consume mobile data. Download errors and timeouts show actionable retry guidance without exposing raw platform exception text.

**Alternatives considered:** Always allow cellular downloads — rejected because it can consume data unexpectedly. Block cellular use without an opt-in — rejected because the user needs a clear way to choose.

## 2026-11-23 — Automatic translator source detection

**Decision:** Add ML Kit language identification for the seven supported translator languages. Auto-detect is selectable from the source dropdown; Kana/kanji resolve to Japanese directly, while short, weak, undetermined, or unsupported results retain the last resolved source. The detected-language chip locks the current result as a manual choice. If source and target would match, the target moves to the previous source when possible, otherwise English (or German when the source is English).

**Rationale:** Identification remains on-device and debounced so typing does not block the UI. Japanese script checks avoid misclassifying kana/kanji, while the confidence threshold and explicit override reduce errors for ambiguous text and romaji.

**Alternatives considered:** Detect every keystroke — rejected because it wastes work and can update mid-composition. Guessing Japanese from romaji — rejected because Latin-script romaji is ambiguous across the supported languages.

**Follow-up:** Verify device-side ML Kit behavior on Android, especially low-confidence text and romanized Japanese; use the detected chip or source dropdown for manual correction.

## 2026-11-23 - Compact learning-path preview

**Decision:** Keep level trails collapsed by default and show up to four lessons, beginning at the next incomplete lesson, in the active level. The level header expands or collapses the full trail; Continue opens the next lesson without changing the preview state.

**Rationale:** A compact preview keeps the Learn tab usable on phone screens while retaining immediate access to the full path and the active lesson.

**Alternatives considered:** Expand the current level by default - rejected because long trails dominate the tab. Expand the level as a side effect of Continue - rejected because navigation does not require changing the user's view state.

## 2026-11-23 - Translator vocabulary destination

**Decision:** The Translate result's primary save action stores the translation as a vocabulary entry in the target language, with the source text as its back-side meaning. A nearby menu offers saving the source-side entry instead. Japanese entries store canonical text and use the shared Japanese reading/display behavior.

**Rationale:** The translated word is the default front of a useful vocabulary card, and the source text supplies its reverse side without requiring an extra lookup or guessed meaning.

**Alternatives considered:** Save only non-English source words - rejected because it cannot add the just-translated target word. Store formatted Japanese display text - rejected because settings-dependent presentation should not become persistent vocabulary data.

## 2026-11-23 - Keyboard-safe path list naming

**Decision:** The path list-name sheet requests focus after mounting, constrains its scroll viewport to the screen area above the keyboard, and scrolls the Save action into view when keyboard insets change.

**Rationale:** On compact screens the title, name field, and Save action can exceed the remaining height. A constrained scroll viewport lets the focused field and submit action remain reachable without overflow.

**Alternatives considered:** Keep only bottom inset padding - rejected because it adds scroll space but does not reduce the viewport occluded by the keyboard. Shrink the Save control - rejected because it would reduce accessibility touch size.

## 2026-11-23 — Group Translator vocabulary by language pair

**Decision:** Translator saves use a dedicated list per source/known language and target language. `vocab_lists.language` remains the target/headword language, while schema v9 adds nullable `source_language`. Learn groups these lists by source language and shows each target list beneath it. Source-side saves from the Translator remain in the same pair list.
**Rationale:** A language-only list key mixes translations with different directions, while storing both pair codes makes them independently visible and practiceable. Existing lists retain a null source language and keep their current behavior.
**Alternatives considered:** Encode the pair in the list name only — rejected because names are user-editable and cannot reliably drive grouping or membership validation. Add pair metadata to every vocab entry — rejected because one saved entry can belong to multiple source-language lists.
**Follow-up:** Translation lists should remain separately selectable in practice; entry-level source/target presentation can be refined if pair-specific practice labels are added later.

## 2026-11-24 — Custom vocabulary cards in language-pair lists

**Decision:** Bump the user database to schema v10 with nullable `word_type` and `example_sentence` columns. Custom cards store the target word as the headword, the known/source word as its gloss, and reuse the existing category and definition columns. Saving creates or reuses the corresponding source-to-target list and preserves existing review state.
**Rationale:** The existing pair-list schema already supports independent practice by source and target language. Keeping the target word as the headword makes custom entries available to existing vocabulary and practice flows; dedicated nullable columns retain the two optional fields without encoding them into notes.
**Alternatives considered:** Put word type and example sentence into the free-form note — rejected because they would not remain separately queryable or displayable. Create a separate custom-card table — rejected because it would duplicate vocabulary and spaced-repetition membership behavior.
**Follow-up:** Existing v9 databases receive the two nullable columns during the v9-to-v10 migration.

## 2026-11-23 — Disambiguate vocabulary language pairs

**Decision:** Vocabulary pair selectors display both source and target language names. Selecting a pair clears stale language/category filters and scopes list contents, statistics, and the practice-start context to that list. The `All` filter continues to show the combined vocabulary overview.
**Rationale:** Translator lists can share a target while coming from different source languages, so target-only labels are ambiguous. List-scoped statistics must match the cards that will enter practice.
**Alternatives considered:** Keep target-only labels and rely on list order — rejected because duplicate targets remain indistinguishable. Replace the chips with a nested picker — rejected because explicit source-to-target labels provide the needed context with less navigation.

## 2026-11-24 — Shared script display and speech model availability

**Decision:** Use one persisted Native / Latin / Both display preference for Japanese, Chinese, Korean, Vietnamese, and Russian. Keep Browse pagination, letter indexes, and ordering keyed to the pack's `text_sort`, independent of the display preference. Add the official Vosk small Chinese, Vietnamese, and Russian models to the downloadable catalog. Keep Korean in the model manager list with an unavailable status because the official Vosk catalog has no Korean model.

**Rationale:** Shared labels and behavior avoid language-specific settings while preserving the existing Japanese preference through migration. The verified Vosk catalog lists the three small models as Apache 2.0 and gives no verified Korean download. Exposing a guessed URL or different model without checking its engine compatibility and license would mislead users.

**Alternatives considered:** Reuse the former Japanese-only preference and hide the setting for other languages — rejected because the same display modes are required across all five languages. Add a guessed Korean model — rejected because no Korean entry was listed by Vosk when checked.

**Follow-up:** Recheck the Vosk catalog and license before adding Korean support. Confirm the rebuilt zh/ko/vi/ru packs populate `lemma.romaji`; entries with no stored reading fall back to native text in Latin-only mode and omit the subtitle in Both mode. Review the four new UI translations before release; untranslated lower-frequency messages currently use the English template value.

## 2026-11-24 — Russian transliteration lookup normalization

**Decision:** Keep Russian Translate and history rendering on the shared pack-based romanization path, but make the lemma repository perform a `ru`-only fallback through `text_unaccented` after exact lookup. The fallback lowercases the lookup text and removes combining stress marks.

**Rationale:** ML Kit and user-entered Russian can differ from the pack headword in case and may include combining accent marks for stress. The exact `lemma.text` query therefore returned no romanization even though the pack already contained one.

**Alternatives considered:** Transliterate Cyrillic dynamically in the UI — rejected because it would duplicate pack data and risk linguistic errors. Apply fallback normalization to every language — rejected to keep this change scoped to Russian and preserve existing lookup behavior for other packs.

**Follow-up:** Reuse the stored `romaji` value only; Russian sentence translations without an exact normalized headword still remain in native script rather than receiving guessed transliteration.

## 2026-11-25 — Learning-path progressive disclosure and color rhythm

**Decision:** Keep the Guided/Free path model and lesson data unchanged, but show a four-lesson frontier preview in the winding view with an explicit "Show all N lessons" / "Show fewer" control. Limit each list-view category to six lesson tiles before disclosure. Give each of the six levels a restrained light/dark accent pair, retain category accents for nodes and tiles, and use curved connectors plus a low-amplitude active-node breath that respects reduced motion.

**Rationale:** The focused preview prevents a 43–54 lesson wall from overwhelming the learner while the visible total keeps the hidden content transparent. Level color identifies progression, category color preserves thematic meaning, and the five-lesson tonal batches add orientation without turning color into the only state signal.

**Alternatives considered:** Keep all lessons expanded and rely on scrolling — rejected because the screen remains visually endless. Collapse without a total-count control — rejected because learners cannot tell whether lessons are missing. Assign saturated colors to every node — rejected because it competes with completion and locked-state meaning.

**Follow-up:** Tune the six level accents after device review if any pair is too close under dark mode or at a high system contrast setting.

## 2026-11-25 — Action feedback and repeat-history grouping

**Decision:** Keep category saves behind the existing confirmation sheet, but confirm completion with the affected word count. Keep Translate output actions in one overflow menu (copy, reverse direction, clear result), show slow speech as a selected control, remove translation-history items individually, and label example source/translation languages while retaining TTS routing from their language keys. Dictionary history now retains bounded visit events and groups only consecutive matching word/language visits into one row with a count and latest timestamp.

**Rationale:** These changes provide clear action acknowledgement and reduce duplicated controls without adding services or dependencies. Consecutive grouping preserves repeat frequency without incorrectly merging the same word around an intervening lookup.

**Alternatives considered:** Share-sheet integration — rejected because the app has no existing share dependency and the requested scope favors copy/reverse/clear. Persisting a separate visit-count column — rejected because bounded event rows already provide exact timestamps and require no migration. Removing history globally by word/language — rejected because non-consecutive visits should remain separate events.

**Follow-up:** The untranslated lower-frequency locale strings fall back to the English template until the new action and example labels are reviewed in each UI language.

## 2026-11-25 — Daily active-study goal and reminders

**Decision:** Count app-foreground seconds from an application-root lifecycle observer, flush complete seconds every 15 seconds and on background transitions, and store the total with a local-calendar date so it resets at the next day boundary. Offer a 15-minute default with 5/10/15/20/30 minute goal presets. Reuse the existing `flutter_local_notifications` service for the opt-in once-daily reminder, adding Darwin permission requests and keeping the Android inexact schedule.

**Rationale:** Root lifecycle tracking covers every study route without coupling timing to individual screens. Local-day persistence avoids schema changes and timezone/date-ambiguity, while the existing notification abstraction keeps platform packages out of the UI. Permission or scheduling failures leave the saved setting in its truthful previous state and produce a calm message.

**Alternatives considered:** Counting only completed lessons — rejected because it excludes browsing and review work. Tracking in a separate database — rejected because one day key and counter need neither transactions nor a migration. Exact Android alarms — rejected because a one-a-day reminder tolerates the system's inexact delivery and does not justify `SCHEDULE_EXACT_ALARM`.

**Follow-up:** No new dependency was added. Android already declares `POST_NOTIFICATIONS`; iOS source support is included, but this repository currently has no generated iOS platform folder to verify there.

## 2026-11-25 — Portable vocabulary JSON and user database v11

**Decision:** Add `file_picker` and `share_plus` for native JSON selection and sharing. Use a versioned JSON document:

```json
{
  "format": "lexiloom-vocabulary",
  "schemaVersion": 1,
  "exportedAt": "2026-11-25T00:00:00.000Z",
  "deck": {"name": "Travel", "language": "de"},
  "entries": [{
    "language": "ja",
    "text": "猫",
    "reading": "ねこ",
    "romanization": "neko",
    "translation": "cat",
    "definition": null,
    "note": null,
    "category": "Animals",
    "wordType": "noun",
    "exampleSentence": null,
    "conceptId": 123
  }]
}
```

Accept at most 5 MB and 10 000 entries, ignore individually malformed entries with a count, reject unsupported schema/root versions, and deduplicate on the existing `(language, headwordText, englishGloss)` durable key. User database v11 adds nullable `reading`, `romanization`, and `conceptId` columns so imported script data survives without a pack.

**Rationale:** JSON remains human-readable and future-extensible, while bounded parsing and per-entry validation prevent a corrupt file from crashing or partially obscuring its result. Persisting script metadata avoids degrading imported Japanese/Chinese/Korean/Vietnamese/Russian entries to native-only display on a device without the source pack.

**Alternatives considered:** CSV — deferred because nested optional metadata and forward-compatible schema validation are substantially clearer in JSON. Storing imported readings in notes — rejected because it overloads user-facing note data and breaks script display separation. Pack-dependent import — rejected because a shared deck should remain useful even when its language pack is absent.

**Follow-up:** A future exporter may optionally add CSV as a secondary convenience format, but the versioned JSON remains the canonical interchange format.

## 2026-11-25 — In-place script mode and contextual recall cues

**Decision:** Expose the existing shared Native / Latin / Both preference as a compact header pill on Dictionary and Translate only when either active language belongs to the script-bearing set. Keep the state in `scriptDisplayProvider`, so Settings and every consuming surface remain synchronized. Show quiet relative recency in History and Vocabulary from existing timestamps; Dictionary history also reports the consecutive visit count in its cue.

**Rationale:** A provider-backed control changes presentation without navigation, so search controllers, scroll positions, and translation output remain intact. Existing persisted timestamps are sufficient for recall cues; adding a visit-count column or schema migration would duplicate data already retained as bounded history events.

**Alternatives considered:** A one-tap mode cycle — rejected because the three available states are not obvious and an accidental tap could hide the expected script. A new global recall repository — rejected because cues can be derived locally and deterministically from `viewedAt`, `lastReviewedAt`, and `addedAt`.

**Follow-up:** Reconsider visibility only if new languages with meaningful native/Latin display pairs are added; the pill currently targets `ja`, `zh`, `ko`, `vi`, and `ru`.

## 2026-11-25 — Single shell-level top safe-area boundary

**Decision:** Reserve `MediaQuery.viewPadding.top` once at the `AppShell` boundary and remove top padding from the active route child's `MediaQuery`. The Dictionary segmented selector, Translate, Learn, Settings, and other shell children then share one authoritative status-bar offset. The navigation rail receives its own top `SafeArea` because it occupies a separate wide-layout column.

**Rationale:** Nested `SafeArea` widgets can consume the inset at different shell/route layers, making a second `SafeArea` or child `AppBar` observe zero or inconsistent padding. A single explicit boundary is deterministic for edge-to-edge Android and iOS cutouts while avoiding double spacing in screens with their own `Scaffold` or `SafeArea`.

**Alternatives considered:** Add another `SafeArea` around the segmented selector — rejected because nested safe-area consumption is the existing failure mode. Apply ad-hoc top padding only to Dictionary — rejected because Translate, Learn, and Settings can show the same edge-to-edge symptom.

**Follow-up:** Outside-shell detail screens retain their own AppBar/Scaffold safe-area behavior; no route-level inset changes were needed.

## 2026-11-25 — Dictionary section jumps and frequency bands

**Decision:** Jump to an alphabet section using the first stored `text_sort` key and resume keyset paging from that key. Open Most Common levels as separate rank-ordered lists, independent of the Core/Full browse setting.

**Rationale:** Stored sort keys keep section labels and jumps consistent across scripts and avoid estimating offsets for variable-height rows. A separate list makes the selected rank interval explicit and preserves ordinary A-Z browsing.

**Alternatives considered:** Loading every preceding page to estimate a scroll offset was rejected because it scales poorly for large packs. Applying the Core filter to a rank band was rejected because it could exclude words within the requested interval.

**Follow-up:** Section labels depend on each pack's sort keys; verify Japanese gojuon ordering and other script-specific collation when those packs are available.
