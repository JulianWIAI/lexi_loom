# Lexi Loom

A personal offline multilingual dictionary and vocabulary app for Android (Windows desktop coming later), built with Flutter.

Look up words in English, German, Spanish, French, Dutch, Italian, and Japanese — entirely on-device. No account, no network, no ads.

## Features

- **Offline-first** — all dictionary data ships with the app; nothing is downloaded at runtime except optional TTS voices and ML Kit translation models
- **Cross-lingual concept linking** — tap any word and see its translations across all your target languages simultaneously, linked through shared senses rather than pairwise lists
- **Instant search** — prefix-based, accent-insensitive, debounced at ~150 ms
- **Learning path** — guided and free modes with spaced vocabulary practice (flashcard, multiple-choice, typing, dictation)
- **On-device translation** — sentence translation via ML Kit (Android), models download once and then work in airplane mode
- **Text-to-speech** — per-language voice picker with slow-mode and auto-play toggles
- **Core 3000 / Full mode** — browse the 3 000 most frequent headwords or the complete dictionary

## Screenshots

| Explore & Discovery | Cross-Lingual Concept Detail | A–Z Index & Script Toggle |
| :---: | :---: | :---: |
| <img src="docs/screenshots/01-explore.jpg" width="260" alt="Explore Home"/> | <img src="docs/screenshots/02-word-detail.jpg" width="260" alt="Word Detail"/> | <img src="docs/screenshots/03-az-browse.jpg" width="260" alt="A-Z Browse"/> |
| Word of the Day, frequency bands (`1–500`, `501–1000`), categories, and quick recall | Multi-language concept linking with Native + Latin readings and example audio | Instant search, one-tap `Both (Latin below)` toggle, and tappable script index |

| Offline Translate | Guided & Free Learning Path | Flashcard & Mixed Practice |
| :---: | :---: | :---: |
| <img src="docs/screenshots/04-full-translator.jpg" width="260" alt="Offline Translate"/> | <img src="docs/screenshots/05-learning-path.jpg" width="260" alt="Learning Path"/> | <img src="docs/screenshots/06-practice.jpg" width="260" alt="Vocabulary Practice"/> |
| On-device translation with Cyrillic-to-Latin transliteration, TTS pace control, and history | Curved path progression, progressive lesson disclosure, and Guided / Free modes | Spaced vocabulary practice across Flashcard, Multiple Choice, Typing, Dictation, and Mixed modes |

## Tech stack

- **Flutter** (stable) + Dart 3, `flutter_riverpod`, `go_router`
- **SQLite** (read-only dictionary packs via `sqlite3`, user data via `drift`)
- **ML Kit Translation** (`google_mlkit_translation`) — on-device, Android
- **TTS** (`flutter_tts`)
- **Data pipeline** — Python 3.11, sources: Wiktionary via Kaikki.org (CC BY-SA 4.0), Tatoeba (CC BY 2.0 FR), hermitdave/FrequencyWords (CC BY-SA 4.0)

## Repository layout

```
app/              Flutter app
data-pipeline/    Python pipeline that builds the SQLite dictionary packs
docs/             Architecture decisions, schema history, data-source attribution
```

See [`CLAUDE.md`](CLAUDE.md) for the full specification and development guide.

## Building

```bash
# App
cd app && flutter pub get && flutter run

# Data pipeline
cd data-pipeline && pip install -r requirements.txt
python main.py fetch
python main.py build-base
python main.py build-pack en
python main.py validate
```

## Attribution

Dictionary data from [Wiktionary](https://en.wiktionary.org) via [Kaikki.org](https://kaikki.org), CC BY-SA 4.0.
Example sentences from [Tatoeba](https://tatoeba.org), CC BY 2.0 FR.
Word frequency data from [hermitdave/FrequencyWords](https://github.com/hermitdave/FrequencyWords) via OpenSubtitles, CC BY-SA 4.0.
