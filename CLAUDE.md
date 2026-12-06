# CLAUDE.md: Offline Multilingual Dictionary and Translator

Working title: **Polyglot Pocket** (rename freely; keep the name in one constant/config).

This file is the single source of truth. If a prompt conflicts with this file, ask before deviating. If something is unspecified, ask or choose the simplest option and record the decision in `docs/DECISIONS.md`.

---

## 1. Purpose

A personal-use app for a language learner: fast, fully **offline** vocabulary lookup and translation across several languages. Primary platform is **Android**; desktop (Windows first) comes later from the same codebase.

## 2. Languages

| Code | Language | Script | TTS locale (default) |
|------|----------|--------|----------------------|
| en | English | Latin | en-GB (user can switch to en-US) |
| de | German | Latin | de-DE |
| fr | French | Latin | fr-FR |
| es | Spanish | Latin | es-ES |
| nl | Dutch | Latin | nl-NL |
| it | Italian | Latin | it-IT |
| ja | Japanese | Kana/Kanji | ja-JP |
| zh | Chinese | Han | zh-CN |
| ko | Korean | Hangul | ko-KR |
| vi | Vietnamese | Latin | vi-VN |
| ru | Russian | Cyrillic | ru-RU |

- English is the default UI language and default dictionary language.
- Japanese is **designed for from day one** (schema, search, fonts) but its data ships after the Latin-script languages (Phase 2).
- Adding a language later must require **no code change**, only a new data pack (section 5).

## 3. Tech stack

**App:** Flutter (stable channel) and Dart 3, in `/app`.
- State: `flutter_riverpod`
- Navigation: `go_router`
- Dictionary packs (read-only): `sqlite3` + `sqlite3_flutter_libs`, with hand-written SQL in repository classes. Verify in a spike that FTS5 is available.
- User data (favorites, history): `drift` in a separate small database.
- Settings: `shared_preferences`
- TTS: `flutter_tts`
- Sentence translation (Phase 3, Android): `google_mlkit_translation`
- Speech recognition (Phase 4): `speech_to_text` (platform engine) and `record` + `sherpa_onnx` (bundled offline engine). The final choice is made after the Phase 4A spike (section 10a). Not installed before Phase 4.
- Localization: Flutter `gen-l10n` with ARB files, English as template
- Files/paths: `path_provider`, `path`
- Lint: `flutter_lints`. `flutter analyze` must be clean.

**Data pipeline:** Python 3.11+ in `/data-pipeline`. Prefer stdlib (`sqlite3`, `json`, `csv`, `argparse`). Allowed extras: `requests`, `wordfreq`, `pytest`. Pin them in `requirements.txt`.

Do not add other dependencies without asking. Check each package's current README for required Android minSdk and setup instead of assuming.

## 4. Repository layout

```
/CLAUDE.md
/PROMPTS.md
/docs/DECISIONS.md          decisions log (append only)
/docs/DATA_SOURCES.md       sources, versions, licenses, attribution text
/data-pipeline/
    main.py                 entry point, startup code ONLY (see section 4a)
    pipeline/               one module per responsibility
        cli.py              argument parsing and command dispatch
        fetch.py            download raw sources to ../raw (gitignored)
        build_base.py       builds base.db
        build_pack.py       builds pack_<lang>.db
        validate.py         integrity and coverage report
        (further modules as needed, one responsibility per file)
    tests/
    raw/                    cached downloads (gitignored)
    out/                    generated .db files (gitignored; copied to app assets by script)
/app/
    lib/
        main.dart           entry point, startup code ONLY (see section 4a)
        app.dart            root widget (MaterialApp.router, theme, localization)
        core/               theme, constants, utils
        data/               pack manager, repositories, models
        features/
            splash/ browse/ categories/ word_detail/ translate/ settings/
        services/           tts_service, translation_service, settings_service
        l10n/               ARB files
    assets/db/              base.db and shipped packs
    test/
```

## 4a. Mandatory code rules

These apply to every line of code in `/app` and `/data-pipeline`, in every phase. They override convenience and speed.

### Rule 1: Modularization (one class or module per file)

- Every new class, enum, interface (abstract class), Riverpod provider group and Python module gets **its own file**. File names are the snake_case form of the class name (`WordCard` -> `word_card.dart`, `LemmaRepository` -> `lemma_repository.dart`).
- Python: one module per responsibility, one main class per file, functions grouped by purpose. No catch-all files like `utils.py` or `helpers.py`.
- Only two exceptions are allowed: (a) Flutter's `State` class that belongs to its `StatefulWidget`, and (b) generated code (`*.g.dart`, drift `part` files). In every other case, if in doubt, create a new file.
- Soft limit of about 200 lines per file. Split when a file grows beyond that.
- Folders mirror the layers from section 12. No circular imports.

### Rule 2: Entry points contain startup code only

**Python: `data-pipeline/main.py`**

It contains only the code that starts the program. Argument definitions, command logic and everything else live in the `pipeline/` package (`pipeline/cli.py` parses arguments and dispatches to the right module). Target shape:

```python
"""Entry point of the data pipeline. Contains startup code only."""
from pipeline.cli import run

if __name__ == "__main__":
    # Hand over control to the command-line interface.
    run()
```

**Flutter: `app/lib/main.dart`** (the equivalent of `main.py`)

It contains only the code that starts the app: initialize the Flutter binding, wrap the root widget in a `ProviderScope`, call `runApp`. No widgets, no theme, no routes, no service creation, no business logic. The root widget lives in `lib/app.dart` (`LexiLoomApp`, which builds `MaterialApp.router` with theme, localization and router). Asynchronous initialization (settings, packs) happens in providers and the splash flow, never in `main.dart`. Target shape:

```dart
// Entry point of the app. Contains startup code only.
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

void main() {
  // Required before using any Flutter engine feature ahead of runApp().
  WidgetsFlutterBinding.ensureInitialized();

  // ProviderScope holds the state of all Riverpod providers.
  runApp(const ProviderScope(child: LexiLoomApp()));
}
```

### Rule 3: English only

Everything in the repository is written in English: identifiers, comments, docstrings, log and error messages, test names, commit messages, documentation. The only exceptions are end-user text in the ARB localization files (their purpose is to hold other languages) and the dictionary data itself.

### Rule 4: Commenting standard (the author must be able to explain the code afterwards)

- Every file starts with a short header comment: what the file contains and where it fits in the architecture.
- Every class, enum, provider, and public function/method has a doc comment (Dart `///`, Python docstring) stating its purpose, parameters, return value and notable side effects.
- Non-trivial logic gets inline comments explaining **why**, not only what. Every SQL statement and every regular expression gets a comment explaining it. The same applies to normalization and sorting logic, async or isolate code, and any workaround.
- Write for a reader who can program but does not know this codebase. Use plain wording. When a Flutter, Riverpod or SQLite concept appears for the first time, add a one-line explanation (for example, what a provider is).
- Do not comment the obvious (`// increment i`). Do not leave commented-out dead code; delete it.
- Keep comments truthful: when code changes, update its comment in the same commit.

### Rule 5: Self-check before every commit

Verify and state in the commit summary that: each new class/module has its own file; `main.py` and `main.dart` contain startup code only; all identifiers and comments are English; every file has a header comment and every class and public function has a doc comment; analyzer, formatter and tests pass.

---

## 5. Data model

SQLite throughout. Words in different languages are linked through shared **concepts** (senses), not pairwise, so there are N links per concept instead of N-squared. A polysemous word ("bank") has several concepts, each with its own translations.

**Current schema version: 3.** The app must read `meta.schema_version` before opening any pack and refuse files it does not understand. Full changelog in `docs/SCHEMA_HISTORY.md`.

### 5.1 `base.db` (always present, shared concept ID space)

```sql
CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT);          -- schema_version, build_date
CREATE TABLE language(
  code TEXT PRIMARY KEY, name_en TEXT, name_native TEXT,
  script TEXT, tts_locale TEXT, sort_mode TEXT                -- sort_mode: 'alpha' | 'gojuon'
);
CREATE TABLE concept(
  id INTEGER PRIMARY KEY,
  stable_key TEXT UNIQUE NOT NULL,   -- must stay stable across rebuilds
  gloss_en TEXT, pos TEXT
);
CREATE TABLE category(id INTEGER PRIMARY KEY, key TEXT UNIQUE, sort_order INTEGER, icon TEXT);
CREATE TABLE category_name(category_id INTEGER, lang TEXT, name TEXT, PRIMARY KEY(category_id, lang));
CREATE TABLE concept_category(concept_id INTEGER, category_id INTEGER, PRIMARY KEY(concept_id, category_id));
```

### 5.2 `pack_<lang>.db` (one per language, identical schema)

```sql
CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT);          -- lang, schema_version, mode ('core'|'full'), sources
CREATE TABLE lemma(
  id INTEGER PRIMARY KEY,
  text TEXT NOT NULL,               -- display form
  text_sort TEXT NOT NULL,          -- collation key for A-Z ordering
  text_unaccented TEXT NOT NULL,    -- lowercased, diacritics stripped, for search
  reading TEXT,                     -- Native or source-attested phonetic reading
  romaji TEXT,                      -- Latin lookup form; column name retained for schema compatibility
  ipa TEXT,
  pos TEXT,
  gender TEXT,                      -- m/f/n/c or NULL
  article TEXT,                     -- der/die/das, le/la, el/la, de/het, il/la...
  freq_rank INTEGER,                -- 1 = most frequent in this language
  is_core INTEGER NOT NULL DEFAULT 0
);
CREATE TABLE lemma_concept(lemma_id INTEGER, concept_id INTEGER, sense_rank INTEGER, PRIMARY KEY(lemma_id, concept_id));
CREATE TABLE example(
  id INTEGER PRIMARY KEY, lemma_id INTEGER NOT NULL, concept_id INTEGER,
  text TEXT NOT NULL, source TEXT, source_id TEXT,          -- source_id = Tatoeba sentence id; author kept for attribution
  author TEXT
);
-- Translations of an example into any of our languages (from Tatoeba links). Replaces the old single translation_en column.
CREATE TABLE example_translation(
  example_id INTEGER NOT NULL, lang TEXT NOT NULL, text TEXT NOT NULL, source_id TEXT,
  PRIMARY KEY(example_id, lang)
);
CREATE VIRTUAL TABLE lemma_fts USING fts5(
  text, text_unaccented, reading, romaji,
  content='lemma', content_rowid='id', prefix='2 3 4'
);
CREATE INDEX idx_lemma_sort ON lemma(is_core, text_sort);
CREATE INDEX idx_lemma_concept_c ON lemma_concept(concept_id);
CREATE INDEX idx_example_lemma ON example(lemma_id);
```

Rules:
- A `lemma` row is a **dictionary headword**, never an inflected form. Two sources identify inflected forms to exclude: (a) entries whose every sense gloss begins with a form-of marker ("past tense of X", "plural of X", "inflection of X", etc.), and (b) word strings that appear in another entry's Wiktextract `forms` list and have no independent non-form-of entry of their own. Both categories are excluded from lemma rows, and their frequency counts are rolled up into the target lemma before computing `freq_rank`. Lemma rows with zero concept links after the concept-linking step are also dropped before shipping. (Phase 0 findings: "schloss" appeared as a verb lemma; "weißen" appeared as an adj lemma despite being only a form of "weiß".)
- **Frequency rollup rule:** When a surface form appears in the frequency list AND the pipeline identifies it as a form-of entry, add its count to the target lemma's count. Only remove the surface form from the frequency ranking if it has **no** independent non-form-of entry of its own. A word that appears as both a form-of (one POS) and a real headword (another POS) — for example Spanish "banco" (noun = real lemma, verb = form of "bancar") — keeps its freq_rank from the real lemma entry. English is largely unaffected because virtually every high-frequency English form-of word (e.g. "left" for "leave") also has its own adj/noun entry.
- Several rows may share the same `text` (different part of speech or etymology, for example the noun and verb "bank"). The rows stay separate because gender, IPA and senses differ, but **the app treats them as one headword**: Browse lists each distinct `text` once, and the word detail screen shows all rows of that text in POS sections.
- `is_core = 1` marks the 3000 most frequent **headwords** of that language that have at least one concept link. Core is decided per headword: every row with the same `text` gets the same value (Phase 0 finding: "bank", rank 917, had `is_core = 0`). Core is a **subset of the same file**, so the Core/Full switch is just a query filter.
- `lemma_concept` links must be specific to the row they belong to (its POS and etymology group). A noun row must not receive the verb row's senses. Rows of one headword having identical concept sets is a bug indicator, not a feature.
- Each example row is chosen by quality, not just existence (see section 6 rule 7). The word detail screen shows the example's translation in the dictionary language when `example_translation` has one, otherwise only the sentence.
- A pack contains only its own language's rows. Cross-language lookup happens in the repository layer: take the `concept_id`s of the tapped lemma, then query each selected target pack's `lemma_concept` by `concept_id`.
- Japanese: default tokenizer does not segment Japanese, so search `text`/`reading`/`romaji` with prefix `LIKE` plus the FTS prefix index. Browsing order is gojuon by `reading`, not A-Z (`sort_mode = 'gojuon'`).
- Chinese: `reading` is source-attested Mandarin Pinyin with tone marks; `romaji` is the tone-free ASCII search form (`ü` normalizes to `u`). Browse uses one canonical `text_sort` based on Pinyin when present, with native text as the fallback.
- Korean: `reading` is Hangul (including a Wiktextract Hangeul reading for Hanja entries); `romaji` is deterministic Revised-Romanization-style Latin text. Browse uses the reading-derived canonical `text_sort`, independent of display mode.
- Vietnamese: `reading` keeps the native accented spelling; `romaji` is its lowercase, diacritic-free lookup form (`đ` becomes `d`). Display `text` is never changed.
- Russian: `reading` keeps Cyrillic spelling with acute stress marks removed; `romaji` uses one consistent Cyrillic-to-Latin transliteration, including `ё` → `yo`. Display `text` is never changed.
- `text_sort` is built once from the canonical reading or native spelling and is not recalculated when the UI switches between Native, Latin, or Both display modes.
- Examples need not exist in every language. Show one example per lemma where available and hide the row otherwise. Never fabricate sentences.

### 5.3 `user.db` (drift)

`favorite(lemma_key, lang, created_at)`, `history(lemma_key, lang, viewed_at)`. `lemma_key` is `lang:lemma_id`. Keep a note in DECISIONS.md on how favorites survive pack rebuilds (use `lang` + `text` + `pos` as a fallback key).

### 5.4 Pack delivery

- MVP: `base.db` and the shipped packs are Flutter assets. On first launch (splash) copy them to the app documents directory. Compare `meta.schema_version` and `build_date` on every start, and re-copy if the asset is newer.
- Later: the pack manager lists, imports and removes `pack_<lang>.db` files in the documents directory. The app discovers packs at runtime by scanning that folder. No language list is hardcoded in UI code beyond the `language` table.

## 6. Data pipeline rules

Candidate sources. **Check each license and record it in `docs/DATA_SOURCES.md` before use** (attribution and share-alike obligations are likely):

- Wiktionary extracts (Kaikki.org / Wiktextract): lemmas, senses, translations, gender, IPA, topics
- Tatoeba: example sentences
- JMdict / KANJIDIC (EDRDG): Japanese (Phase 2)
- Open Multilingual WordNet: concept links and topics (supplement)
- `wordfreq` or an OpenSubtitles-based list: frequency ranks for core selection

Rules:
1. **Never invent linguistic data.** Every translation, gender, IPA and sentence must trace to a source. Store the source ID in `meta` or the row.
2. Pipeline is deterministic and re-runnable. Raw downloads are cached in `/data-pipeline/raw`, never committed.
3. Concept linking strategy to validate in Phase 0: use the English Wiktionary sense as the pivot concept (translations are listed under English senses). Report coverage honestly. If coverage of the German/Spanish core 3000 is poor, propose a fallback (e.g. OMW supplement) in `docs/DECISIONS.md` instead of silently lowering quality.
4. The `validate` command (`python main.py validate`) must report: row counts, % of core lemmas with at least 1 concept, % of concepts with translations in each other pack, % of core lemmas with an example sentence, and orphan rows. Fail on referential errors.
5. Category assignment: map source topics into **about 30 curated categories** (food, family, body, travel, time, numbers, colors, animals, home, work, health, nature, clothing, emotions, etc.). Category names exist in all UI languages; English first, others added by translation and reviewed by the user.
6. **Core selection works on lemmas.** Frequency lists count surface forms ("ist", "schloss", "casas"). Build a combined form-to-lemma map from two sources: (a) entries whose senses are form-of glosses, and (b) the `forms` lists on lemma entries in the Wiktextract dump. Words that are ONLY inflected forms (never an independent headword entry) have their frequency rolled up into the target lemma and are excluded from lemma rows. Words that appear as both a form and an independent headword (e.g. "banco" = ES noun + form of "bancar") keep their freq_rank from the headword entry. After concept linking, delete any remaining rows with zero concept links before computing `freq_rank` and core selection. Report how many rows per language were removed at each stage (target: 0 inflected forms in core).
7. **Example selection by quality.** Per lemma, choose one sentence that: contains the headword in its exact written form (German nouns capitalized), has roughly 4 to 15 words, and prefers sentences that have a translation into at least one of our languages. Avoid one-or-two-word fragments such as "Ich schloss." as the example of the noun "Schloss". Keep Tatoeba's sentence id and author for attribution (CC BY). Store translations in `example_translation`.
8. **Coverage numbers are not quality numbers.** "100% of core lemmas have a concept" is true by construction, because `is_core` requires a concept. The `validate` command must therefore also report, per language: the distribution of concepts per lemma row (median, 90th percentile, and a list of the 50 rows with the most concepts, since 40 to 60 concepts for "Schloss" or "banco" looks like over-linking); the number of core entries that are inflected forms; the number of headwords whose rows share identical concept sets; the share of examples that have a translation into en, de or es; and a **pair coverage matrix** (direct shared concept share for every language pair, not just the pairs with English). For pairs below 70% say so explicitly.
9. **Manual review sample.** The pipeline can write a plain-text review file (`out/review_<lang>.txt`) with 40 random core headwords: headword, POS, and for each of its senses the translations in the other packs. The user reviews it for the languages they know. Pipeline quality is accepted only after this review, not after the coverage numbers alone.
10. Missing direct links: when a word has no direct concept link into a selected target language but both sit under the same English pivot, the app shows the English gloss and marks the card "no direct translation found". It never fills a gap with an invented or machine-guessed word.

## 7. Screens and navigation

Responsive: **bottom navigation bar** below 600 dp width, **navigation rail** above. Same widgets, different shell.

1. **Splash:** logo, init pack manager and settings, then route to Browse. Show an error state if a pack cannot be opened.
2. **Browse (tab "A-Z"):** letter index strip (fast scroll), lazy list of distinct headwords for the dictionary language (rows that share the same `text` appear once), filtered by the Core/Full setting. For Japanese, gojuon rows instead of letters.
3. **Categories (tab):** grid of the ~30 categories, then a lemma list for the chosen category.
4. **Top bar on Browse and Categories:** search field and a dictionary-language selector. Search is instant (debounced, about 150 ms), prefix-based, accent-insensitive, shows results in a dropdown or the list itself.
5. **Word detail:** reached by tapping any lemma. Shows headword, POS, gender/article, reading (ja), IPA, speaker button. Below: one **card per selected target language** with the translation(s), the article/gender, a speaker button, and one example sentence with a speaker button. Favorite button. If a headword has several rows (for example noun and verb), show them as POS sections. If a concept has several senses, show sense chips at the top (switching the chip updates the cards). If a target language has no direct translation for a sense, the card shows the English gloss and "no direct translation found" (section 6 rule 10).
6. **Translate (tab, Phase 3):** source/target selectors, input box, output box, speaker buttons for both, swap button.
7. **Favorites (tab, Phase 2):** favorites and recent history.
8. **Settings:** see section 8.

Two selectors that must not be confused (use clear labels and help text):
- **Dictionary language** = the language you look words up in.
- **Target languages** = which languages are shown on the word detail screen (multi-select, at least 1).

## 8. Settings

- UI language (en default; de, fr, es, nl, it, ja via ARB files)
- Dictionary language
- Target languages (multi-select)
- Vocabulary mode: **Core 3000** or **Full**
- Font size (slider, 0.8x to 1.6x, applied through `MediaQuery.textScaler` and theme)
- Theme: System / Light / Dark
- Text-to-speech (section 9)
- Language packs (list installed, import, remove; Phase 3)
- About and licenses (required attribution for all data sources and packages)

All settings persist and apply live without restart.

## 9. Text-to-speech

- `TtsService` is an abstract interface: `speak(text, langCode, {rate})`, `stop()`, `listVoices(langCode)`, `isLanguageAvailable(langCode)`, `openVoiceInstallSettings()`. Implementation 1: `PlatformTtsService` using `flutter_tts`. A second implementation (Piper/sherpa-onnx) may be added later **without UI changes**.
- Speaker buttons: headword, each target-language card, each example sentence, translator input and output.
- Settings: per-language voice picker (from the installed voice list), speech rate, a "slow mode" toggle (rate about 0.6x), and an auto-play-on-open toggle for the headword.
- Before speaking, check that the language's voice is available. If not, show a clear message with a shortcut to the system TTS settings.
- Japanese: speak the `reading` (kana) when available, not the kanji, to avoid misreadings.
- Android 11+: declare the TTS service query in `AndroidManifest.xml` (`<queries>` with `android.intent.action.TTS_SERVICE`) so installed engines are visible.
- Stop any current speech before starting a new one. Never block the UI thread.

## 10. Sentence translation (Phase 3)

- Abstract `TranslationService` with `translate(text, from, to)` and `ensureModel(lang)`.
- Android implementation: ML Kit on-device translation. Models download once (about 30 MB each) and then work offline. Show model-download progress and a "downloaded models" list.
- Mark the feature **Beta** in the UI. Start with English plus German and Spanish, then enable the rest.
- Desktop implementation is deferred (candidates: Argos Translate, Bergamot/Opus-MT). Until then, the Translate tab shows "not available on this platform".

## 10a. Speech recognition (Phase 4)

Offline speech-to-text (STT) for all seven languages, used in three distinct modes. Audio never leaves the device: no cloud recognizers, no network calls during recognition.

### Three modes, one engine interface

| Mode | Where the microphone button sits | Language used | What happens |
|------|----------------------------------|---------------|--------------|
| **Search** | In the search bar (Browse and Categories) | Dictionary language | Spoken word is recognized and put into the search field, which then runs the normal search. |
| **Dictate** | In the Translate tab (input box) | Source language of the translator | Spoken sentence is recognized into the input box, live (partial results) while speaking. |
| **Pronounce** | On the word detail screen: on the headword and on each target-language card | Language of that word or card | The user says the word. The app compares what was recognized with the expected word and shows a score and feedback. |

The three buttons share one widget (`MicButton`) with a `mode` parameter. Each mode has its own icon and its own color from the theme's `ColorScheme` (no hardcoded colors), plus a tooltip and semantics label, so they are distinguishable at a glance and for accessibility. The listening state (pulsing ring or level indicator) is the same for all modes.

### Architecture

- Abstract `SpeechRecognitionService`: `isLanguageAvailable(langCode)`, `startListening(langCode, {onPartial, onFinal, onLevel})`, `stopListening()`, `cancel()`, `ensureModel(langCode)` (download, with progress), `installedModels()`, `removeModel(langCode)`.
- Two implementations behind that interface, so the UI never changes:
  1. `PlatformSpeechRecognitionService` using `speech_to_text` with on-device recognition requested. Small, but quality and offline availability depend on the device and on the Android offline language packs the user installed.
  2. `BundledSpeechRecognitionService` using `record` (microphone capture) and `sherpa_onnx` with models the app manages itself. Same behavior on every device and platform, at the cost of model downloads.
- The Phase 4A spike decides which implementation is the default per language. A per-language fallback chain is allowed (for example bundled first, platform second).
- Models are downloaded once into the documents directory and managed in Settings, in the same place as the language packs (list, size, download, remove). They are never bundled into the APK. Model licenses go into `docs/DATA_SOURCES.md` and the About page.
- Candidate models to evaluate in the spike (verify current availability, size and license, and record the result in `docs/DECISIONS.md`): Vosk small models, which exist for en, de, nl and ja among others (roughly 40-50 MB each, Apache 2.0 for the ones checked); multilingual Whisper models via sherpa-onnx (larger, better accuracy, covers all seven); a dedicated Japanese streaming model from sherpa-onnx. Do not assume a model exists for a language before checking.

### Pronunciation check (honest scope)

- The check is **recognizer-based**: speech is recognized in the target language and compared with the expected word. It measures intelligibility ("would a recognizer understand this word?"), not phoneme-level accuracy.
- Score: normalize both strings (case, accents, punctuation; for Japanese compare kana readings), compute a normalized similarity (for example Levenshtein ratio), and combine it with the engine's confidence value when one is available. Show three levels (Good, Almost, Try again) with the recognized text next to the expected text, so the user sees the difference.
- Recognizers are biased toward real words and may "autocorrect" a mispronounced word, so the feature can be too generous. State this limitation in the UI help text. Do not claim phoneme feedback, accent scoring or "native-like" ratings anywhere in the app.
- Pronunciation scoring logic lives in its own pure Dart class(es) with unit tests, independent of the engine.
- Phoneme-level assessment (for example with a phoneme-recognition model) is out of scope for Phase 4 and is a possible later upgrade.

### Permissions, privacy and behavior

- Android: declare `RECORD_AUDIO` in `AndroidManifest.xml`. Request the permission at the moment the user first taps a microphone button, with a short explanation in the app's own words first. Handle "denied" and "permanently denied" with a clear message and a shortcut to the system app settings. Add no `INTERNET`-dependent recognition path.
- Never record in the background. Recording starts only on a tap and stops on tap, on silence timeout, on leaving the screen, and when the app goes to the background.
- Do not store audio. Recognized text is used and discarded unless it becomes a search query or translator input.
- Stop any text-to-speech playback before listening, and never listen while speaking (otherwise the app hears itself).
- Provide a "voice model missing" state per language with a button to download the model or open the system's offline-language settings.
- Settings: enable/disable microphone features, speech-recognition engine per language (Auto / Platform / Bundled), model manager, silence timeout.
- Japanese: recognized text is kanji/kana mixed. Search must match it against `text`, `reading` and `romaji` (section 5.2). Pronunciation scoring compares readings.

## 10b. Compare mode and related words (Phase 2)

Two learning features built **only from our own data**. Nothing here is generated, and nothing needs the network.

### Compare mode (side-by-side, up to 4 words)

- Purpose: look at up to **4 words** in all languages at once (for example "hello", "family", "activity"), to spot patterns, cognates and differences.
- Entry points: a "Compare" button on the word detail screen adds the current word to a **compare tray** (a small bar with up to 4 chips, each removable). The tray opens the compare screen. The compare screen also has its own search field to add words by typing. Adding a fifth word is refused with a clear message. No new bottom-navigation tab.
- Grid: **rows = languages** (the dictionary language plus the selected target languages), **columns = the chosen words**. Each cell shows the translation (with article/gender, and reading for Japanese) and a speaker button (TTS, section 9). Each column has the usual sense chips, because a word can have several concepts. Tapping a cell opens that word's detail screen.
- Data: reuse the concept-based lookup from the word detail screen, applied to N concepts. No schema change.
- Layout: it must work at font scale 1.6x and on narrow phones. If four columns do not fit, the grid scrolls horizontally with the language column pinned. Desktop shows all columns.
- State: the tray is a Riverpod notifier in its own file, kept in memory (it does not need to survive an app restart).

### Similarity highlight (part of compare mode)

- Goal: help the user notice words that look alike across languages (for example Familie, famille, familia, family).
- Implementation: a pure Dart class `WordSimilarity`, independent of the UI and with unit tests. Normalize both words (lowercase, strip accents, strip leading articles), then compute a normalized edit-distance ratio between each cell and the **reference word of its column** (the word in the dictionary language). Thresholds are named constants and are tuned against a small test set of known pairs (similar pairs, and unrelated pairs such as "house" versus "maison" as a negative example), not guessed.
- Japanese: compare the `romaji` value only. If the test set shows the result is not useful for Japanese, disable the highlight for `ja` and say so in `docs/DECISIONS.md`.
- Display: a subtle tint **plus** a small icon and a semantics label, never color alone (accessibility). Tooltip text: "Looks similar to <word>".
- Wording rule: the UI says **"looks similar"** and never "related", "cognate" or "same origin". Spelling similarity does not prove a shared origin, and false friends exist. Add one line of help text explaining this.
- A Settings toggle "Show similarity highlight" (on by default).

### Related words (on the word detail screen)

- Purpose: show words that fit with the current word. This is a plain data lookup, not AI.
- Sources, each stored with its kind and source:
  1. `category`: other lemmas in the same category (derived from `concept_category`, needs no new data).
  2. `synonym` / `related`: from Wiktionary relations when the extract provides them.
  3. `cooccur`: words that frequently appear together in the same Tatoeba sentences, ranked by an association score (for example PMI) with minimum-count thresholds. Exclude very frequent function words using `freq_rank`.
- New optional table in each pack, added in Phase 2 (this is a schema change: bump `schema_version` and regenerate the packs; do not add it during Phase 0):

```sql
CREATE TABLE related(
  lemma_id INTEGER NOT NULL,
  related_lemma_id INTEGER NOT NULL,
  kind TEXT NOT NULL,            -- 'synonym' | 'related' | 'cooccur'
  score REAL,                    -- ranking value, higher = stronger
  source TEXT,                   -- where the relation came from
  PRIMARY KEY(lemma_id, related_lemma_id, kind)
);
CREATE INDEX idx_related_lemma ON related(lemma_id, kind, score DESC);
```

- Pipeline: a new module (own file, wired into the CLI as `build-related <lang>`), plus a `validate` section reporting the share of core lemmas with at least 3 related words, per language. Report weak languages honestly: the number of Tatoeba sentences differs a lot between languages.
- UI: a "Related words" section at the bottom of the word detail screen, grouped by kind, at most about 8 entries, each tappable (opens that word's detail). In Core mode show only core lemmas where possible. **Hide the section when there is nothing to show.** Never pad it with invented entries.

### Possible later extensions (not part of Phase 2)

See Phase 5 in section 15 (next-word suggestions in the Translate tab).

## 11. UI and design rules

- Material 3, one seed color, proper light and dark `ColorScheme`s. No hardcoded colors in widgets.
- All user-visible strings come from ARB files. No hardcoded strings. Default `app_en.arb`.
- Respect the font scale everywhere. Test layouts at 1.6x with no overflow.
- Japanese text uses a CJK-capable font (bundle Noto Sans JP only when Japanese ships, and note the size impact).
- Lists must be lazy (`ListView.builder`). A 10k-row lemma list must scroll smoothly.
- Touch targets at least 48 dp. Every icon button has a tooltip/semantics label.
- Empty, loading and error states for every screen.
- The logo is a placeholder asset in `app/assets/logo/`. The user will replace it. Keep it behind one constant.

## 12. Architecture rules

- Layers: UI (widgets) -> Riverpod providers/notifiers -> repositories -> data sources (sqlite, drift, shared_preferences). Widgets never touch SQL.
- Repositories return plain immutable Dart models. No SQL strings outside `data/`.
- All DB access is asynchronous, and heavy queries run in an isolate if they exceed about 16 ms in profiling.
- Keep platform-specific code behind interfaces (`TtsService`, `TranslationService`, `SpeechRecognitionService`) so desktop builds do not break.
- Android first. Do not use `dart:io` APIs in a way that breaks Windows/Linux/macOS unless guarded.

## 13. Quality bar

- `flutter analyze` and `dart format` clean, and `pytest` green, before every commit.
- Unit tests for: normalization/unaccenting, sort keys, repositories (against a tiny fixture pack), settings persistence, TTS service (with a fake).
- Widget tests for Browse, Word detail and Settings.
- One small fixture pack set (about 50 lemmas per language) lives in `app/test/fixtures/` so tests never depend on real data.
- Small, focused commits with clear English messages. One feature per commit where possible.
- Every commit complies with the mandatory code rules in section 4a (modularization, startup-only entry points, English, comments).

## 14. Working agreement for Claude Code

1. Read this file and `PROMPTS.md` at the start of each session. Work only on the phase and task the prompt names.
2. Before large changes, state a short plan and wait for confirmation if it touches the schema or adds a dependency.
3. Do not invent data, license text, or package versions. Look them up, and say when you could not verify something.
4. After each task: run the checks, summarize what changed, list open questions, and update `docs/DECISIONS.md`.
5. If a requirement here seems wrong or infeasible, say so with evidence instead of working around it silently.
6. Never commit raw data downloads, generated `.db` files in `out/`, API keys, or keystores.
7. Follow section 4a without exception. If a task seems to require breaking a code rule, stop and ask.

## 15. Phases and acceptance criteria

**Phase 0: data prototype (en, de, es).** The commands `fetch`, `build-base`, `build-pack <lang>` and `validate`, all started through `python main.py`, produce a base DB and three packs. Acceptance: validation report exists; core 3000 per language selected; coverage numbers documented; sample lookups ("bank", "Hand", "casa") return sensible cross-language results.

**Phase 0C: quality pass (before Phase 1).** Fix the findings of the first Phase 0 run: inflected forms as lemmas, `is_core` per headword, concept links per row, example selection and `example_translation` (section 5.2, section 6 rules 6 to 10). Acceptance: zero inflected forms in core; "bank" and every other headword inside the top 3000 are core; the extended `validate` report exists, including the pair coverage matrix; the user has reviewed `out/review_<lang>.txt` for the languages they know and signed off.

**Phase 1: MVP app.** Splash, A-Z browse with letter strip, search, dictionary-language selector, target-language selector, word detail with cards, theme, font size, UI language en. Core 3000 for en, de, es, fr, nl, it. Acceptance: runs offline in airplane mode on the Android phone; search results appear in under 100 ms on core data; no analyzer warnings.

**Phase 2:** Categories, Full mode, example sentences, TTS (platform), favorites/history, Japanese pack and fonts, remaining UI-language ARBs, compare mode with similarity highlight and related words (section 10b).

**Phase 3:** Sentence translation (ML Kit, beta), language-pack manager, desktop builds (Windows first), optional Piper voice packs.

**Phase 5 (optional, decided after real use of the app): suggestions while writing.** Only start after the user asks for it.
- Step 1: next-word suggestions as chips under the Translate input, built from an n-gram model computed from our own sentence corpus, plus retrieval of real example sentences that begin similarly. Suggestions come from attested data.
- Step 2 (experimental, needs its own spike with a go/no-go): an optional downloadable on-device language model, labeled Beta and "may contain mistakes". Evaluate size, speed on the phone and quality per language before deciding. Never ship it as default.
- Rules for both: fully offline, every suggestion is clearly marked as a suggestion, and nothing suggested is presented as verified dictionary data.

**Phase 4: speech recognition (section 10a).** Spike and engine decision (4A), `SpeechRecognitionService` and model manager (4B), search and dictation microphones (4C), pronunciation check (4D). Acceptance: all three modes work in airplane mode for every language that passes the spike; languages that fail the spike are documented, not hidden; no audio is stored; the microphone permission flow handles denial; pronunciation scoring has unit tests.

## 16. Repository and licensing notes

- Start with a **private** GitHub repository. Switching to public later is easy, but the reverse is not, because a public repository is copied and indexed immediately.
- The generated `.db` packs and raw downloads are not committed (see `.gitignore`). The repository holds code, specs and docs, so anyone can rebuild the packs with the pipeline.
- Wiktionary data is CC BY-SA and Tatoeba sentences are CC BY. Packs derived from them carry attribution and share-alike obligations. Keep `docs/DATA_SOURCES.md` current. Before publishing packs (for example as GitHub Releases) or distributing the app to anyone else, decide the pack license deliberately and show the required attributions on the About page.
- Choose a license for our own code only when going public (MIT is typical). Until then the repository stays unlicensed and private.
- Rename the project once, early: the working title appears in the Flutter package id, the root widget class name and the app label. Do it before more code exists (Prompt R in `PROMPTS.md`).

## 17. Out of scope (for now)

Cloud AI services of any kind (recognition, translation and suggestions all stay on the device), accounts or cloud sync, ads or analytics, Play Store publishing (personal sideload APK first; revisit licensing and download size before any release), flashcard/quiz mode (candidate for later), iOS.
