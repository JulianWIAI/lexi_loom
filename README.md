# Lexi Loom

> A fully **offline** multilingual dictionary, vocabulary trainer, and sentence translator — built for language learners who want speed, depth, and privacy.

Seven languages. Zero cloud. Everything on your device.

---

## What it does

Lexi Loom is a personal language-learning companion for **English, German, Spanish, French, Dutch, Italian, and Japanese**. Look up any word and instantly see its translations across all your target languages at once — not through pairwise translation lists, but through shared meaning: tap *Wahrheit* and get *truth*, *真実*, *verdad*, *vérité*, *waarheid*, *verità* in one screen, with IPA, gender, article, example sentences, and audio for each.

Everything works in airplane mode. No account. No ads. No data leaves your device.

---

## Screenshots

| Explore & Discovery | Cross-Lingual Concept Detail | A–Z Index & Script Toggle |
| :---: | :---: | :---: |
| <img src="docs/screenshots/01-explore.jpg" width="260" alt="Explore Home"/> | <img src="docs/screenshots/02-word-detail.jpg" width="260" alt="Word Detail"/> | <img src="docs/screenshots/03-az-browse.jpg" width="260" alt="A-Z Browse"/> |
| Word of the Day, frequency bands (`1–500`, `501–1000`), categories, and quick recall | Multi-language concept cards with native script + Latin readings and per-card audio | Instant search, one-tap `Both (Latin below)` script toggle, and tappable kana index |

| Offline Translate | Guided & Free Learning Path | Flashcard & Mixed Practice |
| :---: | :---: | :---: |
| <img src="docs/screenshots/04-full-translator.jpg" width="260" alt="Offline Translate"/> | <img src="docs/screenshots/05-learning-path.jpg" width="260" alt="Learning Path"/> | <img src="docs/screenshots/06-practice.jpg" width="260" alt="Vocabulary Practice"/> |
| On-device translation with Cyrillic-to-Latin transliteration, TTS pace control, and history | Curved path progression, progressive lesson disclosure, and Guided / Free modes | Spaced vocabulary practice across Flashcard, Multiple Choice, Typing, Dictation, and Mixed modes |

---

## Features

### Dictionary
- **Cross-lingual concept linking** — words are linked through shared senses, not pairwise. One tap shows translations in every target language at once, each with its own article, gender, IPA, and audio.
- **Instant search** — prefix-based, accent-insensitive, debounced at ~150 ms. Works on the full pack of tens of thousands of headwords.
- **Core 3 000 / Full mode** — browse the 3 000 most frequent headwords for fast study, or switch to the complete dictionary.
- **Script toggle** — Japanese entries show kana, romaji, or both. One-tap toggle in the browse bar.
- **Example sentences** — real Tatoeba sentences with translations, TTS audio, and author attribution.
- **Categories** — ~30 curated topics (Food, Travel, Body, Emotions, …) with per-category word lists.
- **Related words** — synonyms and co-occurrence links surfaced from Wiktionary and Tatoeba.

### Learning
- **Guided learning path** — words grouped into 500-word frequency bands, presented as a curved visual path with progressive lesson disclosure.
- **Free mode** — jump straight to any lesson without following the path.
- **Spaced repetition (SRS)** — a lightweight scheduler promotes and demotes cards across five boxes based on your answers.
- **Five practice modes** — Flashcard, Multiple Choice, Typing, Dictation (listen and type), and Mixed. Per-session mode and direction selection.
- **Kana trainer** — hiragana / katakana chart, detail sheets, and a dedicated typing + multiple-choice trainer with weak-character tracking.
- **Custom vocabulary lists** — save any word to a named list; practice directly from the list.

### Translation
- **On-device sentence translation** — powered by Google ML Kit. Models download once (~30 MB each) and then work fully offline.
- **TTS on both sides** — speaker buttons and slow-mode toggle (0.3× rate) for the source and target text.
- **Add to vocabulary** — save any translated word or phrase directly to your vocab lists.
- **Script transliteration** — a phonetic Latin hint is shown below the translation output for Cyrillic and Arabic target languages.

### Design & Accessibility
- **Material 3** design system with per-language accent colours and geometric motif backgrounds.
- **Font scale** — slider from 0.8× to 1.6×; every layout tested at maximum scale.
- **Light / Dark / System** themes.
- **Touch targets** — minimum 48 dp; every icon button has a tooltip and semantics label.
- **Responsive shell** — bottom navigation bar on phones, navigation rail on tablets and desktop.

---

## Languages

| Code | Language | Script | Dictionary | TTS locale |
|------|----------|--------|------------|------------|
| `en` | English | Latin | ✓ | en-GB |
| `de` | German | Latin | ✓ | de-DE |
| `es` | Spanish | Latin | ✓ | es-ES |
| `fr` | French | Latin | ✓ | fr-FR |
| `nl` | Dutch | Latin | ✓ | nl-NL |
| `it` | Italian | Latin | ✓ | it-IT |
| `ja` | Japanese | Kana / Kanji | ✓ | ja-JP |

UI localisation: English default; German, Spanish, French, Dutch, Italian, Japanese, Korean, Russian, Vietnamese, Chinese via ARB files.

---

## Tech stack

| Layer | Technology |
|-------|-----------|
| App framework | Flutter (stable) · Dart 3 |
| State management | `flutter_riverpod` |
| Navigation | `go_router` |
| Dictionary DB (read-only) | `sqlite3` · `sqlite3_flutter_libs` · hand-written SQL with FTS5 |
| User DB (favorites, SRS, history) | `drift` |
| Settings | `shared_preferences` |
| Text-to-speech | `flutter_tts` |
| Sentence translation | `google_mlkit_translation` (on-device, Android) |
| Speech recognition | `speech_to_text` · Vosk via `sherpa_onnx` (spike) |
| Data pipeline | Python 3.11 · stdlib only (`sqlite3`, `json`, `csv`) |

---

## Data sources

| Source | Used for | License |
|--------|----------|---------|
| [Wiktionary](https://en.wiktionary.org) via [Kaikki.org](https://kaikki.org) | Lemmas, senses, translations, IPA, gender, relations | CC BY-SA 4.0 |
| [Tatoeba](https://tatoeba.org) | Example sentences and translations | CC BY 2.0 FR |
| [hermitdave/FrequencyWords](https://github.com/hermitdave/FrequencyWords) | Word frequency ranks (Core 3 000 selection) | CC BY-SA 4.0 |
| [Princeton WordNet 3.1](https://wordnet.princeton.edu) | Supplementary category assignment | WordNet License |

The generated `.db` packs are **not committed** to this repository. Run the data pipeline to build them locally (see below).

---

## Repository layout

```
/
├── app/                    Flutter application (Dart)
│   ├── lib/
│   │   ├── core/           Theme, constants, utilities
│   │   ├── data/           Pack manager, repositories, models
│   │   ├── features/       One folder per screen / feature area
│   │   ├── services/       TTS, translation, speech
│   │   └── l10n/           ARB localisation files
│   ├── assets/db/          Shipped base.db and language packs (gitignored)
│   └── test/               Unit, widget, and golden tests
├── data-pipeline/          Python pipeline that builds the SQLite packs
│   ├── pipeline/           One module per responsibility
│   ├── curation/           Hand-curated override files (homograph priors, …)
│   └── tests/
└── docs/                   Architecture decisions, schema history, licences
```

---

## Building

### App

```bash
cd app
flutter pub get
flutter run                  # debug on connected device
flutter build apk --release  # release APK
```

### Data pipeline

```bash
cd data-pipeline
pip install -r requirements.txt

python main.py fetch              # download raw sources to raw/ (cached)
python main.py build-base         # build base.db (concepts, categories)
python main.py build-pack en      # build pack_en.db
python main.py build-pack de
python main.py build-pack es
python main.py validate           # coverage and integrity report
```

Copy the generated `out/*.db` files to `app/assets/db/` before running the app.

---

## Attribution

Dictionary data from [Wiktionary](https://en.wiktionary.org) via [Kaikki.org](https://kaikki.org) — CC BY-SA 4.0.  
Example sentences from [Tatoeba](https://tatoeba.org) — CC BY 2.0 FR.  
Word frequency data from [hermitdave/FrequencyWords](https://github.com/hermitdave/FrequencyWords) — CC BY-SA 4.0.  
Portions of the data pipeline use WordNet 3.1, Copyright 2011 by Princeton University. All rights reserved. See [wordnet.princeton.edu](https://wordnet.princeton.edu).

Font licences: Plus Jakarta Sans (OFL-1.1), Fraunces (OFL-1.1), Zen Maru Gothic (OFL-1.1). Full notices in [`docs/LICENSES.md`](docs/LICENSES.md) and the app's About screen.
