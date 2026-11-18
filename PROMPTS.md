# PROMPTS.md: Claude Code prompts, phase by phase

Paste one prompt at a time into Claude Code (VS Code). Do not move to the next prompt until the acceptance criteria of the previous one are met. Prompts 0A and 0B are final. Later prompts are drafts and get refined after you see the real results of the earlier phase.

---

## Prompt 0A: project setup and toolchain check

```
Read CLAUDE.md fully, especially the mandatory code rules in section 4a (one class/module per file, startup-only entry points, English only, thorough comments). They apply to everything you write. We start with project setup only; do not write app features or pipeline logic yet.

Tasks:
1. Check my toolchain and report versions: Flutter, Dart, Android SDK/licenses (flutter doctor), Python 3.11+, git. Tell me exactly what is missing and how to install it on my OS. Do not install system software without asking.
2. Initialize a git repository with the layout from section 4 of CLAUDE.md: empty folders with .gitkeep, a sensible .gitignore (Flutter, Python, data-pipeline/raw, data-pipeline/out, keystores, IDE files), and docs/DECISIONS.md and docs/DATA_SOURCES.md with headings only.
3. Create the Flutter project in /app (org id: com.example.polyglotpocket, Android plus Windows platforms enabled), add only the dependencies listed in CLAUDE.md section 3, and confirm "flutter pub get" and "flutter analyze" succeed. Check each package's README for required Android minSdk and set it correctly. Replace the generated demo code: lib/main.dart must contain startup code only (as shown in CLAUDE.md section 4a), and the root widget goes into lib/app.dart as a minimal placeholder screen. Remove the default counter demo and its test.
4. Create the Python project in /data-pipeline: requirements.txt, a README with setup steps, main.py (startup code only, as shown in CLAUDE.md section 4a), a pipeline/ package with a minimal cli.py that parses a command name and prints "not implemented yet" for each planned command (fetch, build-base, build-pack, validate), and an empty pytest run that passes.
5. Make the first commit.

When done: summarize what you did, list anything you could not verify, and ask me before starting Phase 0B.
```

---

## Prompt 0B: data pipeline prototype (en, de, es)

```
Read CLAUDE.md sections 5 and 6 and 15 (Phase 0). Goal: an experiment that validates the data model with three languages (en, de, es). This is a prototype to learn about data quality, not a polished product.

Step 1, plan first (no code yet):
- Inspect the current download locations and file formats for: Kaikki.org/Wiktextract dumps for English, German and Spanish entries, Tatoeba sentences and links, and a frequency source (wordfreq or an OpenSubtitles-based list). Look up current URLs and licenses; do not guess.
- Propose how you will (a) extract lemmas with POS, gender, IPA, (b) build concepts using the English Wiktionary sense as pivot, (c) select the core 3000 per language, (d) attach one example sentence per lemma from Tatoeba, (e) assign categories (just a rough first pass of 10 to 15 categories is enough in Phase 0).
- List risks (e.g. size of dumps, sense matching problems, inflected forms vs lemmas) and your proposed handling.
Present the plan and wait for my approval.

Step 2, after approval, implement:
- Modules in pipeline/ (one responsibility per file, wired into cli.py): fetch (resumable, cached, checksums), build_base, build_pack, validate, plus any helper modules you need, each in its own file. Commands run through "python main.py fetch", "python main.py build-base", "python main.py build-pack <lang>" and "python main.py validate". Follow the schemas in CLAUDE.md section 5 exactly. main.py stays startup-only. Add pytest tests with tiny hand-written fixtures.
- Comment every SQL statement, regular expression and normalization step so I can explain the code afterwards.
- Fill docs/DATA_SOURCES.md with each source, version/date, license and the attribution text we must show in the app.
- Run the pipeline for en, de, es and produce out/base.db, out/pack_en.db, out/pack_de.db, out/pack_es.db.

Step 3, report:
- Run the validate command and show the coverage numbers from CLAUDE.md section 6 rule 4.
- Show 10 sample lookups with their cross-language results, including polysemous words (e.g. "bank", "light", "Schloss", "banco") and at least 3 results you consider wrong or weak, with your analysis of why.
- Give a go/no-go on the concept-pivot approach, with a fallback proposal if coverage is poor.

Constraints: never invent linguistic data; do not commit raw downloads or generated .db files; keep runtime of the full build documented.
```

---

## Prompt 0C: data quality pass (final, run after 0B)

```
Read CLAUDE.md sections 4a, 5.2, 6 (rules 6 to 10) and 15 (Phase 0C). The first Phase 0 run showed good coverage but five quality problems. Fix them in the pipeline and verify with numbers. Do not start any app work.

Findings to fix:
1. Inflected forms appear as lemmas (for example "schloss" as a verb lemma of its own). Exclude form-of entries and add their frequency to the lemma they point to. Core selection must work on lemmas.
2. "bank" (EN, frequency rank 917) has is_core = 0 on all six rows. Core must be decided per headword (all rows with the same text share the value). Find the cause, fix it, and list any other headwords in the top 3000 that were missed.
3. All six "bank" rows reported 45 concept links each. Check whether concept links are attached per row (POS and etymology group) or per headword. Concept sets must be row-specific. Also investigate why "Schloss" has 42 concepts and "banco" 34, and report which of them are genuinely different senses and which are over-linked.
4. Examples: choose by quality (exact written form, about 4 to 15 words, prefer sentences with a translation). "Ich schloss." must not be the example of the noun "Schloss". Replace translation_en by the example_translation table, filled from Tatoeba links for en, de and es. Keep sentence id and author.
5. Extend validate with the numbers in section 6 rule 8, including a pair coverage matrix and the 50 rows with the most concepts. Add the review file writer from rule 9 (40 random core headwords per language).

Step 1: before changing code, show a short diagnosis for findings 2 and 3 with evidence (a few rows from the databases) and wait for my approval of the fix.
Step 2: implement, add tests with tiny hand-written fixtures (a form-of entry, a headword with two POS rows, a headword inside the top 3000), rebuild en, de, es.
Step 3: report before/after numbers, show the 10 sample lookups again (bank, light, Schloss, banco, plus 6 more including one with a form-of entry), and point me to the review files.

Follow the code rules in section 4a. Append decisions to docs/DECISIONS.md.
```

---

## Prompt R: rename the project (small, run once after the name is chosen)

```
The project name is now "<NEW NAME>" (repository name: <repo-name>). Replace the working title "Polyglot Pocket" everywhere, in one commit:
1. Flutter: pubspec name, Android applicationId and namespace (keep the format com.<owner>.<package>), the app label, the root widget class (PolyglotPocketApp) and its file references, Windows product name. Verify flutter pub get, flutter analyze, the tests and a debug build.
2. Python: README titles and any hardcoded project names.
3. CLAUDE.md, PROMPTS.md and docs/*: replace the title and class name.
4. Keep the app name in one constant (lib/core/constants) as CLAUDE.md requires.
List every file you changed, and confirm that no occurrence of the old name remains (grep).
```

---

## Prompt 1A: app skeleton (draft, refine after Phase 0)

```
Read CLAUDE.md sections 3, 4a, 7, 8, 11, 12 and 13. Build the app shell only, using the fixture packs in app/test/fixtures and no real data yet. Follow the mandatory code rules in section 4a: one class per file, main.dart stays startup-only, English only, and every file, class and public function commented.

1. Theme (Material 3, light/dark/system), font-scale support, gen-l10n with app_en.arb.
2. go_router setup with the responsive shell: bottom navigation under 600 dp, navigation rail above. Tabs: A-Z, Categories (placeholder). Splash route.
3. SettingsService (shared_preferences) with Riverpod providers for: UI language, dictionary language, target languages, vocabulary mode, font scale, theme. Settings screen with all of these working live.
4. PackManager: copies assets/db/*.db to the documents directory on first start, checks schema_version/build_date on every start, opens packs read-only.
5. Splash screen using the placeholder logo constant.
Tests for settings persistence and PackManager. Run analyze, format and tests. Summarize and list open questions.
```

## Prompt 1B: browse, search and word detail (draft)

```
Read CLAUDE.md sections 5.2, 7 and 12. Implement against the fixture packs, then against the real Phase 0 packs.

1. LemmaRepository: paged A-Z listing (filtered by Core/Full), letter index, prefix search with accent-insensitive matching using lemma_fts. Include a spike that confirms FTS5 works on Android and Windows.
2. Browse screen: top bar with search field and dictionary-language selector, lazy list, letter index strip.
3. WordDetailRepository: from a lemma, get concept IDs, then query each selected target pack by concept_id. Group by sense.
4. Word detail screen: headword block, sense chips, one card per target language (translation, article/gender), example sentence if present.
5. Performance check: report query timings on the real core data; search must stay under 100 ms.
Tests for repositories and widget tests for Browse and Word detail. Summarize and list open questions.
```

## Prompt 1C: data for all MVP languages (draft)

```
Extend the pipeline from Phase 0 to fr, nl and it using the same approach. Rebuild all six packs, update the validate command output, document coverage per language, copy the packs to app/assets/db with a script, and verify the app runs with all six in airplane mode on my Android phone. Report weak spots per language.
```

---

## Phase 2 prompts (to be written after Phase 1 is accepted)

- **2A:** Categories (curate about 30, ARB names for the UI languages), Full mode, example sentences polish.
- **2B:** `TtsService` and `PlatformTtsService`, speaker buttons, voice picker, slow mode, missing-voice handling, Android manifest queries.
- **2C:** Favorites and history (drift), Favorites tab.
- **2D:** Japanese: pipeline from JMdict, gojuon browsing, romaji/kana search, Noto Sans JP, kana reading for TTS.
- **2E:** Remaining UI-language ARB files, to be reviewed by the user.
- **2F:** Compare mode (CLAUDE.md section 10b): compare tray notifier, compare screen with the language-by-word grid, sense chips, speaker buttons, "Compare" button on the word detail screen. No schema change.
- **2G:** Similarity highlight: `WordSimilarity` class with unit tests and a documented test set of similar and unrelated pairs, threshold tuning, accessible display (tint plus icon plus semantics label), settings toggle, Japanese decision recorded in docs/DECISIONS.md. The UI says "looks similar", never "related".
- **2H:** Related words: pipeline module `build-related` (category, synonym/related, co-occurrence from Tatoeba), new `related` table with `schema_version` bump, validate report per language, "Related words" section on the word detail screen (hidden when empty). Start with a plan and wait for approval, because it touches the schema.

## Phase 3 prompts (to be written later)

- **3A:** `TranslationService` with ML Kit (Android), Translate tab, model download UI, Beta label.
- **3B:** Language-pack manager (list, import, remove).
- **3C:** Windows desktop build and desktop layout polish, optional Piper voice packs.

## Phase 5 prompts: suggestions while writing (optional, only after real use of the app)

- **5A:** N-gram next-word suggestion chips under the Translate input, built in the pipeline from our sentence corpus, plus retrieval of real sentences that begin similarly. Offline, labeled as suggestions.
- **5B:** Spike only: evaluate an optional on-device language model (size, speed on the phone, quality per language) with a go/no-go report. Build the final feature only after approval.

## Phase 4 prompts: speech recognition (to be refined before use)

Read CLAUDE.md section 10a first. 4A is an experiment with a go/no-go result. Do not start 4B before the decision is recorded.

- **4A: spike and engine decision (draft, ready to use):**

```
Read CLAUDE.md sections 4a and 10a. Phase 4A is a spike only: build a throwaway test screen (not part of the final UI) and a short report. Do not build the final feature yet.

1. Look up current information (do not guess) for: the speech_to_text package (on-device option on Android, offline language pack behavior), the record package, the sherpa_onnx Flutter package (supported platforms, minSdk, supported model types), and candidate models for en, de, fr, es, nl, it and ja (Vosk small models, multilingual Whisper models for sherpa-onnx, a Japanese streaming model). For each model record download size, license, and whether it supports streaming.
2. Build a minimal test screen where I pick a language, press a button, say a word or a short sentence, and see the recognized text, the confidence value (if provided), and the time until the result. Implement both engines behind the draft SpeechRecognitionService interface from section 10a.
3. Test with the models I have installed on my Android phone, in airplane mode. Give me a short checklist of exactly what to say per language (10 single words including a few that are easy to mispronounce, plus 3 sentences), and a table to fill in my results.
4. Report: per language and per engine, size on disk, startup time, latency, subjective accuracy from my results, and whether it works fully offline. Recommend a default engine per language and a fallback chain. State clearly which languages are not good enough yet.
5. Write the decision to docs/DECISIONS.md and wait for my approval before 4B.

Follow all code rules in section 4a (own file per class, English only, commented). The spike code goes in app/lib/spike/ and is deleted after the decision.
```

- **4B:** `SpeechRecognitionService` interface and the chosen implementations, model manager (list, download with progress, remove), microphone permission flow, Settings entries, `MicButton` widget with the three modes (icon and color per mode).
- **4C:** Search mode (microphone in the search bar) and Dictate mode (microphone in the Translate tab, partial results).
- **4D:** Pronounce mode: scoring classes with unit tests (normalization, similarity, confidence), result sheet with expected versus recognized text, microphone buttons on the headword and the target-language cards, limitation help text.
